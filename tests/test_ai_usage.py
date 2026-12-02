import importlib.machinery
import importlib.util
import json
import os
from pathlib import Path
import sys
import tempfile
import time
import unittest
from unittest.mock import patch


loader = importlib.machinery.SourceFileLoader("ai_usage_backend", str(Path(__file__).resolve().parents[1] / "scripts/ai-usage"))
spec = importlib.util.spec_from_loader(loader.name, loader)
ai_usage = importlib.util.module_from_spec(spec)
loader.exec_module(ai_usage)


def ai_usage_opencode_scan(db):
    return ai_usage.ai_usage_opencode.scan(str(db), ai_usage.NOW, 7 * 86400, ai_usage.estimate_cost, ai_usage.day_bucket_index)


class AiUsageBackendTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.dir = Path(directory.name)
        for attr, val in (("CONFIG", str(self.dir / "ai-providers.json")),
                          ("STATE", str(self.dir / "state")),
                          ("STATUS_CACHE", str(self.dir / "state" / "ai-status.json")),
                          ("KIMI_HOME", str(self.dir / "kimi-code")),
                          ("OPENCODE_DB", str(self.dir / "no-opencode.db")),
                          ("DATA_HOME", str(self.dir / "data"))):
            p = patch.object(ai_usage, attr, val)
            p.start()
            self.addCleanup(p.stop)

    def test_extract_path_handles_dicts_and_lists(self):
        data = {"balance_infos": [{"currency": "USD", "total_balance": "14.80"}], "usage": {"pct": 42.5}}
        self.assertEqual(ai_usage.extract_path(data, "balance_infos.0.total_balance"), "14.80")
        self.assertEqual(ai_usage.extract_path(data, "usage.pct"), 42.5)
        self.assertIsNone(ai_usage.extract_path(data, "balance_infos.9.total_balance"))

    def test_window_pace_and_expired_reset(self):
        now = 1_800_000_000.0
        with patch.object(ai_usage, "NOW", now):
            # Halfway through a 300-minute (5h) window -> pace ~50%
            w = ai_usage.window("5 hours", 42.0, now + 9000, 300)
            self.assertEqual(w["used"], 42.0)
            self.assertAlmostEqual(w["pace"], 50.0, places=1)
            expired = ai_usage.window("5 hours", 88.0, now - 60, 300)
            self.assertEqual(expired["used"], 0.0)
            self.assertIsNone(expired["resets_at"])

    def test_save_toggle_and_delete_custom_provider(self):
        saved = ai_usage.cmd_save(json.dumps({
            "name": "My LiteLLM",
            "kind": "http_json",
            "url": "https://litellm.example.com/key/info",
            "authEnv": "LITELLM_KEY",
            "usedPath": "info.spend",
            "limitPath": "info.max_budget",
            "unit": "$",
        }))
        pid = saved["provider"]["id"]
        self.assertEqual(pid, "my-litellm")
        ai_usage.cmd_toggle("ollama", "true")
        cfg = ai_usage.load_config()
        self.assertTrue(cfg["enabled"]["ollama"])
        self.assertTrue(any(c["id"] == pid for c in cfg["custom"]))
        ai_usage.cmd_delete(pid)
        self.assertFalse(any(c["id"] == pid for c in ai_usage.load_config()["custom"]))

    def test_validation_rejects_bad_urls_and_env_names(self):
        for bad in (
            {"name": "", "kind": "status_only"},
            {"name": "Bad", "kind": "http_json", "url": "file:///etc/passwd"},
            {"name": "Bad", "kind": "http_json", "url": "https://a.test", "authEnv": "BAD ENV"},
            {"name": "Bad", "kind": "command", "command": ""},
            {"name": "Bad", "kind": "json_file", "filePath": ""},
        ):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                ai_usage.validate_provider_spec(bad)

    def test_probe_json_file_and_command_providers(self):
        data_file = self.dir / "custom.json"
        data_file.write_text(json.dumps({"quota": {"used": 30, "limit": 50}, "model": "custom-70b"}))
        spec = ai_usage.validate_provider_spec({
            "name": "File Quota", "kind": "json_file", "filePath": str(data_file),
            "usedPath": "quota.used", "limitPath": "quota.limit", "modelPath": "model", "unit": "$"
        })
        res = ai_usage.probe_provider(spec, {})
        self.assertTrue(res["available"])
        self.assertEqual(res["primaryUsed"], 60.0)
        self.assertEqual(res["credits"]["remaining"], 20.0)
        self.assertEqual(res["model"], "custom-70b")

        cmd_spec = ai_usage.validate_provider_spec({
            "name": "Script Quota", "kind": "command",
            "command": f'{sys.executable} -c \'import json; print(json.dumps({{"windows":[{{"name":"Daily","used":73}}],"model":"kimi-k2"}}))\''
        })
        cmd_res = ai_usage.probe_provider(cmd_spec, {})
        self.assertTrue(cmd_res["available"])
        self.assertEqual(cmd_res["primaryUsed"], 73.0)
        self.assertEqual(cmd_res["model"], "kimi-k2")

    def test_http_json_reports_missing_env_var_cleanly(self):
        spec = ai_usage.validate_provider_spec({
            "name": "Private API", "kind": "http_json",
            "url": "https://api.example.com/usage", "authEnv": "NONEXISTENT_TEST_TOKEN_999"
        })
        with patch.dict(os.environ, {}, clear=False):
            os.environ.pop("NONEXISTENT_TEST_TOKEN_999", None)
            res = ai_usage.probe_provider(spec, {})
        self.assertFalse(res["available"])
        self.assertIn("NONEXISTENT_TEST_TOKEN_999", res["error"])

    def _opencode_db(self):
        import sqlite3
        db = self.dir / "opencode.db"
        con = sqlite3.connect(str(db))
        con.execute("CREATE TABLE session_message (id TEXT, session_id TEXT, type TEXT, seq INTEGER, "
                    "time_created INTEGER, time_updated INTEGER, data TEXT)")
        now_ms = int(ai_usage.NOW * 1000)

        def msg(i, provider, model, cost, age_s, kind="assistant"):
            data = {"model": {"id": model, "providerID": provider}, "cost": cost,
                    "tokens": {"input": 1000, "output": 200, "reasoning": 50, "cache": {"read": 10000, "write": 0}}}
            con.execute("INSERT INTO session_message VALUES (?,?,?,?,?,?,?)",
                        (f"m{i}", "s", kind, i, now_ms - age_s * 1000, now_ms, json.dumps(data)))

        msg(1, "deepseek", "deepseek-flash", 0.5, 60)
        msg(2, "deepseek", "deepseek-flash", 0.25, 3 * 86400)
        msg(3, "alibaba-token-plan", "glm-5.3", 0.0, 120)
        msg(4, "deepseek", "deepseek-flash", 9.0, 40 * 86400)  # outside every window
        msg(5, "deepseek", "deepseek-flash", 9.0, 60, kind="user")  # not an assistant reply
        con.commit()
        con.close()
        return db

    def test_opencode_splits_usage_by_upstream(self):
        db = self._opencode_db()
        oc = ai_usage_opencode_scan(db)
        self.assertEqual(set(oc), {"deepseek", "alibaba-token-plan"})
        ds = oc["deepseek"]
        self.assertAlmostEqual(ds["cost"], 0.75)
        self.assertEqual(ds["messages"], 2)
        self.assertEqual(ds["tokens"]["output"], 500)  # output + reasoning
        self.assertEqual(ds["tokens"]["total"], 2 * 11250)
        self.assertEqual(ds["fiveHourTokens"], 11250)
        self.assertEqual(oc["alibaba-token-plan"]["name"], "Alibaba Token Plan")
        self.assertGreater(oc["alibaba-token-plan"]["estCostUsd"], 0)

    def test_billing_kinds_decide_bars_and_overrides_apply(self):
        db = self._opencode_db()
        with patch.object(ai_usage, "OPENCODE_DB", str(db)), \
             patch.object(ai_usage, "probe_claude", return_value={"windows": [ai_usage.window("5 hours", 40, ai_usage.NOW + 600, 300)]}), \
             patch.object(ai_usage, "resolve_api_key", return_value=("", "")), \
             patch.object(ai_usage, "fetch_status", return_value={"indicator": "none", "description": ""}):
            ai_usage.cmd_toggle("codex", "false")
            ai_usage.cmd_toggle("gemini", "false")
            out = ai_usage.collect_all()
            by = {p["id"]: p for p in out["providers"]}
            self.assertEqual(by["claude"]["billing"], "subscription")
            self.assertTrue(by["claude"]["showBars"])
            self.assertEqual(by["deepseek"]["billing"], "api")
            self.assertFalse(by["deepseek"]["showBars"])
            self.assertEqual(by["deepseek"]["spentUsd"], 0.75)
            self.assertEqual(by["deepseek"]["via"], "OpenCode")
            plan = by["oc-alibaba-token-plan"]
            self.assertEqual(plan["billing"], "plan")
            self.assertFalse(plan["showBars"])
            self.assertNotIn("opencode", by)

            ai_usage.cmd_override("claude", json.dumps({"showBars": False, "name": "Claude Max", "order": 5}))
            ai_usage.cmd_override("oc-alibaba-token-plan", json.dumps({"order": -1}))
            out = ai_usage.collect_all()
            by = {p["id"]: p for p in out["providers"]}
            self.assertFalse(by["claude"]["showBars"])
            self.assertEqual(by["claude"]["name"], "Claude Max")
            self.assertEqual(out["providers"][0]["id"], "oc-alibaba-token-plan")
            ai_usage.cmd_override("claude", json.dumps({"showBars": None, "name": None, "order": None}))
            self.assertEqual(ai_usage.resolved_overrides(ai_usage.load_config()), {"oc-alibaba-token-plan": {"order": -1}})
        with self.assertRaises(ValueError):
            ai_usage.cmd_override("claude", json.dumps({"billing": "free-lunch"}))

    def test_prefs_thresholds_widget_and_rate_overrides(self):
        res = ai_usage.cmd_prefs(json.dumps({"costWindow": "30d", "currency": "€", "showSparkline": False, "refreshMinutes": 5,
                                             "warnAt": 60, "critAt": 85, "widgetStyle": "percent", "widgetSource": "claude",
                                             "rates": [{"match": "GLM", "input": 1, "output": 2}, {"match": "", "input": 1}]}))
        prefs = res["prefs"]
        self.assertEqual((prefs["costWindow"], prefs["currency"], prefs["warnAt"], prefs["critAt"]), ("30d", "€", 60, 85))
        self.assertEqual(prefs["widgetStyle"], "percent")
        self.assertEqual(prefs["rates"], [{"match": "glm", "input": 1.0, "output": 2.0, "cacheRead": 0.0, "cacheWrite": 0.0}])
        # Only chosen keys are stored; untouched prefs keep following the defaults.
        self.assertNotIn("hideUnavailable", ai_usage.load_config()["prefs"])
        for bad in ({"costWindow": "forever"}, {"warnAt": 95}, {"widgetStyle": "pie"}, {"widgetSource": "../x"}):
            with self.assertRaises(ValueError):
                ai_usage.cmd_prefs(json.dumps(bad))
        with patch.object(ai_usage, "RATE_OVERRIDES", prefs["rates"]):
            self.assertAlmostEqual(ai_usage.estimate_cost("glm-5.3", inp=1_000_000, out=1_000_000), 3.0)

    def test_estimate_cost_and_openai_compat_validation(self):
        cost = ai_usage.estimate_cost("claude-sonnet-4", inp=1_000_000, out=1_000_000)
        self.assertAlmostEqual(cost, 18.0, places=2)
        # Versioned names must not fall through to older, pricier families.
        self.assertAlmostEqual(ai_usage.estimate_cost("claude-opus-5-5", inp=1_000_000, out=1_000_000), 24.0)
        self.assertAlmostEqual(ai_usage.estimate_cost("claude-sonnet-5-5", inp=1_000_000, out=1_000_000), 12.0)
        self.assertAlmostEqual(ai_usage.estimate_cost("claude-opus-4-1", inp=1_000_000, out=1_000_000), 90.0)
        spec = ai_usage.validate_provider_spec({
            "name": "Local vLLM", "kind": "openai_compat", "url": "http://127.0.0.1:8000/v1"
        })
        self.assertEqual(spec["kind"], "openai_compat")

    def test_claude_24h_never_falls_back_to_lifetime_stats_and_deduplicates_chunks(self):
        claude_dir = self.dir / "claude"
        proj = claude_dir / "projects" / "demo"
        proj.mkdir(parents=True)
        # Huge lifetime stats-cache.json that MUST NOT pollute 24h mode.
        (claude_dir / "stats-cache.json").write_text(json.dumps({
            "modelUsage": {"claude-opus-5": {"inputTokens": 999999999, "outputTokens": 99999999}}
        }))
        with patch.object(ai_usage, "CLAUDE_DIR", str(claude_dir)):
            tok, cost, _, _ = ai_usage.scan_claude_tokens("today")
        self.assertEqual(tok["total"], 0)
        self.assertEqual(cost, 0.0)

        # Streaming duplicate chunks for the same message.id should only count once.
        now_iso = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(ai_usage.NOW - 60))
        lines = [
            json.dumps({"timestamp": now_iso, "message": {"id": "msg_1", "model": "claude-sonnet-4", "usage": {"input_tokens": 1000, "output_tokens": 100}}}),
            json.dumps({"timestamp": now_iso, "message": {"id": "msg_1", "model": "claude-sonnet-4", "usage": {"input_tokens": 1000, "output_tokens": 500}}}),
        ]
        (proj / "sess.jsonl").write_text("\n".join(lines) + "\n")
        with patch.object(ai_usage, "CLAUDE_DIR", str(claude_dir)):
            tok2, cost2, _, roll2 = ai_usage.scan_claude_tokens("today")
        self.assertEqual(tok2["input"], 1000)
        self.assertEqual(tok2["output"], 500)
        self.assertEqual(roll2["fiveHourTokens"], 1500)
        self.assertLess(cost2, 0.05)

    def test_antigravity_cli_transcript_parsing_and_secret_key_storage(self):
        gem_dir = self.dir / "gemini"
        tpath = gem_dir / "antigravity-cli" / "brain" / "conv1" / ".system_generated" / "logs" / "transcript.jsonl"
        tpath.parent.mkdir(parents=True)
        now_iso = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(ai_usage.NOW - 120))
        tpath.write_text(json.dumps({
            "type": "PLANNER_RESPONSE", "model": "gemini-4-neon-high", "created_at": now_iso,
            "input_tokens": 20000, "output_tokens": 1000, "cache_read_tokens": 5000,
        }) + "\n")
        with patch.object(ai_usage, "GEMINI", str(gem_dir)):
            res = ai_usage.probe_gemini("today")
        self.assertIsNotNone(res)
        self.assertEqual(res["model"], "gemini-4-neon-high")
        self.assertEqual(res["tokens"]["total"], 21000)
        self.assertEqual(res["rolling"]["fiveHourTokens"], 21000)
        self.assertEqual(res["sourceLabel"], "antigravity-cli")

        sec_dir = self.dir / "secrets"
        with patch.object(ai_usage, "SECRETS_DIR", str(sec_dir)):
            saved = ai_usage.cmd_set_key("deepseek", "sk-test-12345")
            self.assertTrue(saved["hasKey"])
            key, src = ai_usage.resolve_api_key("deepseek", "NONEXISTENT_DS_ENV")
            self.assertEqual(key, "sk-test-12345")
            self.assertEqual(src, "saved key")
            cleared = ai_usage.cmd_set_key("deepseek", "")
            self.assertFalse(cleared["hasKey"])

    def test_codex_wham_oauth_and_cache_plus_session_fallback(self):
        codex_home = self.dir / "codex_home"
        sessions = codex_home / "sessions" / "2026" / "11" / "30"
        sessions.mkdir(parents=True)
        (codex_home / "auth.json").write_text(json.dumps({
            "tokens": {"access_token": "tok_secret_xyz", "account_id": "acct_123"}
        }))
        now = 1_800_000_000.0
        wham_payload = {
            "plan_type": "plus",
            "rate_limit": {
                "primary_window": {"used_percent": 24, "limit_window_seconds": 18000, "reset_at": int(now + 12000)},
                "secondary_window": {"used_percent": 41, "limit_window_seconds": 604800, "reset_at": int(now + 400000)},
            },
        }
        calls = []

        class FakeResp:
            def __enter__(self): return self
            def __exit__(self, *a): return False
            def read(self, n=-1): return json.dumps(wham_payload).encode()

        def fake_urlopen(req, timeout=5):
            calls.append((req.full_url, req.get_header("Chatgpt-account-id")))
            return FakeResp()

        cache = {}
        with patch.object(ai_usage, "NOW", now), \
             patch.object(ai_usage, "CODEX", str(codex_home / "sessions")), \
             patch.object(ai_usage.urllib.request, "urlopen", side_effect=fake_urlopen):
            res1 = ai_usage.probe_codex("7d", cache)
            res2 = ai_usage.probe_codex("7d", cache)
            ai_usage.save_oauth_cache(cache)

        self.assertEqual(len(calls), 1)
        self.assertEqual(calls[0][1], "acct_123")
        self.assertEqual(res1["model"], "ChatGPT Plus")
        self.assertEqual([(w["name"], w["used"]) for w in res1["windows"]], [("5 hours", 24.0), ("Week", 41.0)])
        self.assertEqual(res2["windows"][1]["used"], 41.0)
        # Ensure zero tokens leaked into the saved cache file.
        saved_raw = (self.dir / "state" / "ai-oauth-cache.json").read_text()
        self.assertNotIn("tok_secret_xyz", saved_raw)
        self.assertNotIn("acct_123", saved_raw)

        # Fallback when offline: skip premium null-window record and read codex bucket.
        sess_file = sessions / "rollout.jsonl"
        sess_file.write_text("\n".join([
            json.dumps({"timestamp": "2026-11-30T10:00:00Z", "payload": {"rate_limits": {
                "limit_id": "codex",
                "primary": {"used_percent": 55.0, "window_minutes": 300, "resets_at": int(now + 9000)},
                "secondary": {"used_percent": 62.0, "window_minutes": 10080, "resets_at": int(now + 300000)},
            }}}),
            json.dumps({"timestamp": "2026-11-30T10:01:00Z", "payload": {"rate_limits": {
                "limit_id": "premium", "primary": None, "secondary": None
            }}}),
        ]) + "\n")
        with patch.object(ai_usage, "NOW", now), \
             patch.object(ai_usage, "CODEX", str(codex_home / "sessions")), \
             patch.object(ai_usage.urllib.request, "urlopen", side_effect=OSError("offline")):
            fb = ai_usage.probe_codex("7d", {})
        self.assertEqual([(w["name"], w["used"]) for w in fb["windows"]], [("5 hours", 55.0), ("Week", 62.0)])

    def test_claude_oauth_live_usage_and_cache(self):
        claude_dir = self.dir / "claude_oauth"
        claude_dir.mkdir(parents=True)
        now = 1_800_000_000.0
        (claude_dir / ".credentials.json").write_text(json.dumps({
            "claudeAiOauth": {"accessToken": "sk-ant-oat-secret", "expiresAt": int((now + 3600) * 1000)}
        }))
        iso_5h = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(now + 7200))
        iso_7d = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(now + 500000))
        payload = {"five_hour": {"utilization": 33.0, "resets_at": iso_5h}, "seven_day": {"utilization": 12.0, "resets_at": iso_7d}}

        class FakeResp:
            def __enter__(self): return self
            def __exit__(self, *a): return False
            def read(self, n=-1): return json.dumps(payload).encode()

        cache = {}
        with patch.object(ai_usage, "NOW", now), \
             patch.object(ai_usage, "CLAUDE_DIR", str(claude_dir)), \
             patch.object(ai_usage.urllib.request, "urlopen", return_value=FakeResp()):
            res = ai_usage.probe_claude("7d", cache)
        self.assertIsNotNone(res)
        self.assertEqual([(w["name"], w["used"]) for w in res["windows"]], [("5 hours", 33.0), ("Week", 12.0)])
        self.assertIn("oauth/usage", res["sourceLabel"])
        self.assertFalse(res["stale"])

        # Ten minutes later the token is gone (re-login): the last good reading stays, marked stale.
        (claude_dir / ".credentials.json").unlink()
        with patch.object(ai_usage, "NOW", now + 600), \
             patch.object(ai_usage, "CLAUDE_DIR", str(claude_dir)):
            stale = ai_usage.probe_claude("7d", cache)
        self.assertTrue(stale["stale"])
        self.assertEqual([w["used"] for w in stale["windows"]], [33.0, 12.0])
        # After the 5h window resets, its last-known value reads as 0%.
        with patch.object(ai_usage, "NOW", now + 8000), \
             patch.object(ai_usage, "CLAUDE_DIR", str(claude_dir)):
            later = ai_usage.probe_claude("7d", cache)
        self.assertEqual([w["used"] for w in later["windows"]], [0.0, 12.0])

    def test_kimi_and_zai_quota_parsing(self):
        plans = ai_usage.ai_usage_plans
        now = 1_800_000_000
        wins, _ = plans.parse_kimi({
            "usage": {"limit": "200", "remaining": "50", "resetAt": "2027-01-15T08:00:00.123456Z"},
            "limits": [{"window": {"duration": 300, "timeUnit": "TIME_UNIT_MINUTE"},
                        "detail": {"limit": 40, "used": 10, "resetIn": 3600}}],
        }, now)
        self.assertEqual([(w["name"], round(w["used"])) for w in wins], [("5 hours", 25), ("Week", 75)])
        self.assertEqual(wins[0]["resets_at"], now + 3600)
        self.assertEqual(plans.parse_kimi({}, now), ([], {}))

        zwins, _ = plans.parse_zai({"success": True, "data": {"limits": [
            {"type": "TIME_LIMIT", "percentage": 4},
            {"type": "TOKENS_LIMIT", "percentage": 61, "nextResetTime": (now + 900) * 1000}]}}, now)
        self.assertEqual(zwins[0]["name"], "5 hours")
        self.assertEqual(zwins[0]["resets_at"], now + 900)
        with self.assertRaisesRegex(RuntimeError, "rejected"):
            plans.parse_zai({"code": 1000, "msg": "x", "success": False}, now)

    def test_kimi_expired_cli_login_is_a_note_not_a_refresh(self):
        creds = self.dir / "kimi-code" / "credentials"
        creds.mkdir(parents=True)
        (creds / "kimi-code.json").write_text(json.dumps({"access_token": "t", "expires_at": ai_usage.NOW - 60}))
        with patch.object(ai_usage.ai_usage_plans, "fetch_kimi") as fetch:
            res = ai_usage.probe_kimi({"authEnv": "NO_SUCH_KIMI_KEY_ENV"})
        fetch.assert_not_called()
        self.assertIn("run kimi once", res["limitsNote"])


if __name__ == "__main__":
    unittest.main()
