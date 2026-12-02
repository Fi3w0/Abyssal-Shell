"""Quota readers for coding plans with a usage endpoint: Kimi Code and Z.ai.

Each fetch returns (raw_windows, extra) or raises RuntimeError with a short
message for the card. raw_windows are dicts {name, used (0-100), resets_at,
minutes} for ai-usage's window(). Response shapes follow the vendors' own
clients (Kimi Code CLI's managed-usage parser; Z.ai's monitor API) and are
parsed defensively, since neither is a documented public API.
"""
import json
from datetime import datetime, timezone
import urllib.error
import urllib.request

KIMI_USAGE_URL = "https://api.kimi.com/coding/v1/usages"
ZAI_QUOTA_URLS = ("https://api.z.ai/api/monitor/usage/quota/limit",
                  "https://open.bigmodel.cn/api/monitor/usage/quota/limit")
UNIT_MINUTES = {"MINUTE": 1, "HOUR": 60, "DAY": 1440, "WEEK": 10080, "MONTH": 43200}


def _get(url, auth, timeout=8):
    req = urllib.request.Request(url, headers={"Authorization": auth, "Accept": "application/json",
                                               "User-Agent": "abyssal-shell/ai-usage"})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return json.loads(r.read(256 * 1024))
    except urllib.error.HTTPError as e:
        raise RuntimeError("sign-in rejected (HTTP 401)" if e.code == 401 else f"usage endpoint HTTP {e.code}")
    except (urllib.error.URLError, OSError, ValueError) as e:
        raise RuntimeError(f"usage endpoint unreachable: {e}")


def _num(v):
    try:
        n = float(v)
    except (TypeError, ValueError):
        return None
    return n if n == n and abs(n) != float("inf") else None


def _ts(v):
    """ISO-8601 string, unix seconds or unix milliseconds -> unix seconds."""
    n = _num(v)
    if n is not None:
        return int(n / 1000) if n > 1e11 else int(n)
    if isinstance(v, str) and v:
        try:
            d = datetime.fromisoformat(v.strip().replace("Z", "+00:00"))
        except ValueError:
            return None
        return int((d if d.tzinfo else d.replace(tzinfo=timezone.utc)).timestamp())
    return None


# ── Kimi Code ───────────────────────────────────────────────────────────
def _kimi_minutes(item, detail):
    win = item.get("window") if isinstance(item.get("window"), dict) else {}
    dur = _num(win.get("duration", item.get("duration", detail.get("duration"))))
    unit = str(win.get("timeUnit", item.get("timeUnit", detail.get("timeUnit", ""))))
    if dur is None:
        return None
    for key, mins in UNIT_MINUTES.items():
        if key in unit:
            return int(dur * mins)
    return int(dur / 60)  # seconds


def _kimi_row(raw, name, minutes, now):
    if not isinstance(raw, dict):
        return None
    limit = _num(raw.get("limit"))
    used = _num(raw.get("used"))
    if used is None and limit is not None and _num(raw.get("remaining")) is not None:
        used = limit - _num(raw.get("remaining"))
    if not limit or used is None:
        return None
    resets = None
    for k in ("reset_at", "resetAt", "reset_time", "resetTime"):
        resets = _ts(raw.get(k))
        if resets:
            break
    if not resets:
        for k in ("reset_in", "resetIn", "ttl"):
            secs = _num(raw.get(k))
            if secs and secs > 0:
                resets = int(now + secs)
                break
    label = raw.get("name") or raw.get("title") or name
    return {"name": label, "used": max(0.0, min(100.0, used / limit * 100.0)), "resets_at": resets, "minutes": minutes}


def parse_kimi(payload, now):
    """Kimi /usages -> (windows, extra). Short limits first, weekly summary last."""
    if not isinstance(payload, dict):
        return [], {}
    wins = []
    for i, item in enumerate(payload.get("limits") or []):
        if not isinstance(item, dict):
            continue
        detail = item.get("detail") if isinstance(item.get("detail"), dict) else item
        minutes = _kimi_minutes(item, detail)
        name = "5 hours" if minutes == 300 else (f"{minutes // 60} hours" if minutes and minutes % 60 == 0 and minutes < 1440 else f"Limit {i + 1}")
        row = _kimi_row(detail, name, minutes, now)
        if row:
            if minutes == 300:
                row["name"] = "5 hours"
            wins.append(row)
    week = _kimi_row(payload.get("usage"), "Week", 10080, now)
    if week:
        week["name"] = "Week"
        wins.append(week)
    extra = {}
    wallet = payload.get("boosterWallet")
    bal = wallet.get("balance") if isinstance(wallet, dict) else None
    if isinstance(bal, dict) and _num(bal.get("amountLeft")) is not None:
        extra["boosterCents"] = _num(bal.get("amountLeft"))
    return wins, extra


def fetch_kimi(token, now):
    return parse_kimi(_get(KIMI_USAGE_URL, "Bearer " + token), now)


# ── Z.ai coding plan ────────────────────────────────────────────────────
def parse_zai(payload, now):
    if not isinstance(payload, dict):
        raise RuntimeError("unexpected Z.ai response")
    if payload.get("success") is False:
        if payload.get("code") in (401, 1000, 1001, 1002):  # Z.ai's authentication failure codes
            raise RuntimeError("Z.ai rejected the API key (expired plan or wrong key)")
        raise RuntimeError("Z.ai: " + str(payload.get("msg") or "request failed")[:80])
    data = payload.get("data") if isinstance(payload.get("data"), dict) else payload
    wins = []
    for item in data.get("limits") or []:
        if not isinstance(item, dict):
            continue
        pct = _num(item.get("percentage"))
        if pct is None and _num(item.get("usage")) and _num(item.get("currentValue")) is not None:
            pct = _num(item["currentValue"]) / _num(item["usage"]) * 100.0
        if pct is None:
            continue
        kind = str(item.get("type") or "")
        unit = _num(item.get("unit"))
        number = _num(item.get("number"))
        minutes = None
        if unit is not None and number:
            minutes = int(number * {1: 1440, 3: 60, 5: 1}.get(int(unit), 60))  # Z.ai unit codes: 1 day, 3 hour, 5 minute
        name = "5 hours" if kind == "TOKENS_LIMIT" else ("Tool calls" if kind == "TIME_LIMIT" else kind.title() or "Limit")
        wins.append({"name": name, "used": max(0.0, min(100.0, pct)), "resets_at": _ts(item.get("nextResetTime")),
                     "minutes": minutes or (300 if kind == "TOKENS_LIMIT" else None)})
    wins.sort(key=lambda w: 0 if w["name"] == "5 hours" else 1)
    return wins, {"plan": str(data.get("planName") or data.get("level") or "")}


def fetch_zai(key, now):
    last = None
    for url in ZAI_QUOTA_URLS:
        try:
            return parse_zai(_get(url, "Bearer " + key), now)
        except RuntimeError as e:
            last = e
    raise last

