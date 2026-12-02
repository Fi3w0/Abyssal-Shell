"""OpenCode usage split by upstream provider (DeepSeek, Kimi, Z.ai, ...).

OpenCode 1.x keeps one JSON row per message in `session_message` (newer) or
`message` (older). Each assistant row carries its upstream providerID, model,
real billed cost and token counts, so usage can be attributed to the provider
that actually served it instead of to OpenCode.
"""
import json
import re
import sqlite3

NAMES = {
    "deepseek": "DeepSeek",
    "alibaba-token-plan": "Alibaba Token Plan",
    "kimi-for-coding": "Kimi for Coding",
    "moonshot": "Kimi",
    "zai-coding-plan": "Z.ai Coding Plan",
    "zai": "Z.ai",
    "opencode": "OpenCode Zen",
    "openrouter": "OpenRouter",
    "anthropic": "Anthropic API",
    "openai": "OpenAI API",
    "google": "Google AI",
    "github-copilot": "GitHub Copilot",
}
ICONS = {"deepseek": "deepseek", "kimi-for-coding": "kimi", "moonshot": "kimi", "opencode": "opencode",
         "openrouter": "openrouter", "anthropic": "claude", "openai": "openai", "google": "gemini",
         "github-copilot": "copilot", "mistral": "mistral"}
SAFE = re.compile(r"[^a-z0-9_-]+")

QUERIES = (
    # OpenCode >= 1.2: model is nested, time is the row's creation time.
    ("SELECT time_created, data FROM session_message WHERE type = 'assistant' AND time_created >= ?", "v2"),
    # Older OpenCode: flat providerID/modelID in `message`.
    ("SELECT time_created, data FROM message WHERE time_created >= ?", "v1"),
)


def upstream_id(provider_id):
    return SAFE.sub("-", str(provider_id or "").lower()).strip("-")[:40] or "unknown"


def pretty_name(provider_id):
    pid = str(provider_id or "")
    return NAMES.get(pid) or " ".join(w.capitalize() for w in re.split(r"[-_]+", pid) if w) or "Unknown"


def _rows(db_path, since_ms):
    con = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True, timeout=1.0)
    try:
        for sql, shape in QUERIES:
            try:
                rows = con.execute(sql, (since_ms,)).fetchall()
            except sqlite3.OperationalError:
                continue  # table missing in this OpenCode version
            if rows:
                return rows, shape
        return [], ""
    finally:
        con.close()


def _parse(raw, shape):
    try:
        d = json.loads(raw)
    except (TypeError, ValueError):
        return None
    if not isinstance(d, dict) or not isinstance(d.get("tokens"), dict):
        return None
    if shape == "v1" and d.get("role") != "assistant":
        return None
    model = d.get("model") if isinstance(d.get("model"), dict) else {}
    provider = model.get("providerID") or d.get("providerID") or ""
    model_id = model.get("id") or d.get("modelID") or ""
    t = d["tokens"]
    cache = t.get("cache") if isinstance(t.get("cache"), dict) else {}

    def num(v):
        try:
            return max(0, int(v or 0))
        except (TypeError, ValueError):
            return 0

    try:
        cost = max(0.0, float(d.get("cost") or 0))
    except (TypeError, ValueError):
        cost = 0.0
    return {
        "provider": str(provider), "model": str(model_id), "cost": cost,
        "input": num(t.get("input")), "output": num(t.get("output")) + num(t.get("reasoning")),
        "cacheRead": num(cache.get("read")), "cacheWrite": num(cache.get("write")),
    }


def scan(db_path, now, window_seconds, estimate_cost, day_bucket_index):
    """Return {upstream_id: usage} for messages in the cost window and the last 7 days.

    usage = {providerID, name, icon, model, tokens{input,output,cache,total}, cost (billed in window),
             estCostUsd (API list-price equivalent in window), daily[7] (billed or estimated),
             fiveHourTokens, weekTokens, messages, updated}
    """
    cutoff = now - window_seconds
    week = now - 7 * 86400
    five_h = now - 5 * 3600
    rows, shape = _rows(db_path, int(min(cutoff, week) * 1000))
    out = {}
    for ts_ms, raw in rows:
        m = _parse(raw, shape)
        if not m or not m["provider"]:
            continue
        ts = ts_ms / 1000.0
        uid = upstream_id(m["provider"])
        u = out.get(uid)
        if u is None:
            u = out[uid] = {
                "providerID": m["provider"], "name": pretty_name(m["provider"]),
                "icon": ICONS.get(m["provider"], "sparkles"), "model": "", "lastTs": 0,
                "tokens": {"input": 0, "output": 0, "cache": 0, "total": 0},
                "cost": 0.0, "estCostUsd": 0.0, "daily": [0.0] * 7,
                "fiveHourTokens": 0, "weekTokens": 0, "messages": 0, "updated": 0,
            }
        est = estimate_cost(m["model"], m["input"], m["output"], m["cacheRead"], m["cacheWrite"])
        total = m["input"] + m["output"] + m["cacheRead"] + m["cacheWrite"]
        if ts >= u["lastTs"]:
            u["lastTs"], u["model"] = ts, m["model"]
        u["updated"] = max(u["updated"], int(ts))
        if ts >= cutoff:
            tk = u["tokens"]
            tk["input"] += m["input"]
            tk["output"] += m["output"]
            tk["cache"] += m["cacheRead"] + m["cacheWrite"]
            tk["total"] += total
            u["cost"] += m["cost"]
            u["estCostUsd"] += est
            u["messages"] += 1
        if ts >= five_h:
            u["fiveHourTokens"] += total
        if ts >= week:
            u["weekTokens"] += total
            b = day_bucket_index(ts)
            if b is not None:
                u["daily"][b] += m["cost"] if m["cost"] > 0 else est
    for u in out.values():
        u.pop("lastTs", None)
        u["cost"] = round(u["cost"], 4)
        u["estCostUsd"] = round(u["estCostUsd"], 4)
        u["daily"] = [round(x, 3) for x in u["daily"]] if any(u["daily"]) else []
    return out
