"""Approximate API prices for the AI usage estimate.

Rates are USD per 1M tokens: (input, output, cache_read, cache_write).
The first entry whose `match` text appears in the model name wins, so more
specific names come first. User overrides from prefs["rates"] are checked
before these defaults. Cache write is 1.25x input where the vendor bills it.
"""

DEFAULT_RATES = [
    # Anthropic (first-party list prices, cached 2026-10)
    ("fable", (10.0, 50.0, 0.25, 12.5)),
    ("mythos", (10.0, 50.0, 0.25, 12.5)),
    ("opus-5-5", (4.0, 20.0, 0.20, 5.0)),
    ("opus-5", (5.0, 25.0, 0.50, 6.25)),
    ("opus-4-8", (5.0, 25.0, 0.50, 6.25)),
    ("opus-4-7", (5.0, 25.0, 0.50, 6.25)),
    ("opus-4-6", (5.0, 25.0, 0.50, 6.25)),
    ("opus-4-5", (5.0, 25.0, 0.50, 6.25)),
    ("opus", (15.0, 75.0, 1.50, 18.75)),
    ("sonnet-5", (2.0, 10.0, 0.20, 2.5)),
    ("sonnet", (3.0, 15.0, 0.30, 3.75)),
    ("haiku-5", (0.10, 0.50, 0.01, 0.125)),
    ("haiku-4", (1.0, 5.0, 0.10, 1.25)),
    ("haiku", (0.8, 4.0, 0.08, 1.0)),
    # Others: rough public list prices; override in AI usage settings.
    ("codex", (2.5, 10.0, 0.25, 0.0)),
    ("gpt-5", (2.5, 10.0, 0.25, 0.0)),
    ("gpt-4o", (2.5, 10.0, 0.25, 0.0)),
    ("o3", (2.0, 8.0, 0.50, 0.0)),
    ("o4", (1.1, 4.4, 0.28, 0.0)),
    ("gemini", (1.25, 10.0, 0.31, 0.0)),
    ("deepseek", (0.27, 1.10, 0.07, 0.0)),
    ("glm", (0.60, 2.20, 0.11, 0.0)),
    ("qwen", (0.40, 1.20, 0.08, 0.0)),
    ("kimi", (0.60, 2.50, 0.15, 0.0)),
    ("mistral", (2.0, 6.0, 0.20, 0.0)),
]

FALLBACK = (3.0, 12.0, 0.30, 0.0)


def normalize_overrides(raw):
    """Validate user rate overrides: [{match, input, output, cacheRead, cacheWrite}]."""
    out = []
    if not isinstance(raw, list):
        return out
    for item in raw[:64]:
        if not isinstance(item, dict):
            continue
        match = str(item.get("match") or "").strip().lower()[:64]
        if not match:
            continue
        try:
            vals = [float(item.get(k) or 0) for k in ("input", "output", "cacheRead", "cacheWrite")]
        except (TypeError, ValueError):
            continue
        if any(v < 0 or v > 10000 for v in vals):
            continue
        out.append({"match": match, "input": vals[0], "output": vals[1], "cacheRead": vals[2], "cacheWrite": vals[3]})
    return out


def rate_for_model(model_name, overrides=(), fallback=FALLBACK):
    low = str(model_name or "").lower()
    for o in overrides or ():
        if o["match"] in low:
            return (o["input"], o["output"], o["cacheRead"], o["cacheWrite"])
    for needle, rates in DEFAULT_RATES:
        if needle in low:
            return rates
    return fallback


def estimate_cost(model_name, inp=0, out=0, cache_read=0, cache_write=0, fallback=FALLBACK, overrides=()):
    ri, ro, rcr, rcw = rate_for_model(model_name, overrides, fallback)
    usd = (max(0, inp) * ri + max(0, out) * ro + max(0, cache_read) * rcr + max(0, cache_write) * rcw) / 1_000_000.0
    return round(usd, 4)
