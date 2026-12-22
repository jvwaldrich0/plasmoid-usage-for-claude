#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Joao V. Waldrich
# SPDX-License-Identifier: GPL-3.0-or-later
"""Collects the usage of every Claude Code account on this machine. Prints JSON.

Only Claude Code talks to Anthropic: this runs `claude -p /usage` (no tokens
spent) and then reads the numbers it saved in its own .claude.json. The
sign-in, kept in .credentials.json, is never opened here.
"""
import argparse
import fcntl
import glob
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime

HOME = os.path.expanduser("~")
CACHE_DIR = os.path.join(
    os.environ.get("XDG_CACHE_HOME") or os.path.join(HOME, ".cache"), "usage-for-claude")
MIN_INTERVAL = 55        # seconds between checks of the same account
FORCE_INTERVAL = 10      # same, for the refresh button
STALE = 180              # Claude Code keeps a reading for about a minute; older means it got no answer
HISTORY_STEP = 600       # seconds between stored readings
HISTORY_KEEP = 7 * 86400
HISTORY_POINTS = 80      # most points sent to the widget per limit
PLANS = {"pro": "Pro", "max": "Max", "team": "Team", "enterprise": "Enterprise", "free": "Free"}


def read_json(path):
    try:
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def candidate_dirs(extra=()):
    """(folder, origin), in order of preference."""
    found = [(os.path.join(HOME, ".claude"), "Claude Code")]
    for path in sorted(glob.glob(os.path.join(HOME, ".claude-*"))):
        found.append((path, "Claude Code (%s)" % os.path.basename(path)))
    for path in sorted(glob.glob(os.path.join(HOME, ".config", "orca", "claude-profiles", "*", "home"))):
        found.append((path, "Orca"))
    for path in extra:
        path = os.path.abspath(os.path.expanduser(path.strip()))
        found.append((path, os.path.basename(path)))
    seen, out = set(), []
    for item in found:
        real = os.path.realpath(item[0])
        if real not in seen:
            seen.add(real)
            out.append(item)
    return out


def is_default(path):
    return os.path.realpath(path) == os.path.realpath(os.path.join(HOME, ".claude"))


def load_config(path):
    """Claude Code's own state file. It holds the profile and the last usage, not the sign-in."""
    return read_json(os.path.join(HOME if is_default(path) else path, ".claude.json"))


def discover(extra=()):
    """One entry per account + organization, with every folder it appears in."""
    accounts = {}
    for path, origin in candidate_dirs(extra):
        profile = load_config(path).get("oauthAccount")
        if not isinstance(profile, dict) or not profile.get("accountUuid"):
            continue
        key = "%s:%s" % (profile["accountUuid"], profile.get("organizationUuid"))
        plan = str(profile.get("organizationType") or "").replace("claude_", "")
        acc = accounts.setdefault(key, {"id": key, "sources": [], "profile": profile,
                                        "plan": PLANS.get(plan, plan.replace("_", " ").capitalize())})
        acc["sources"].append({"path": path, "origin": origin})
    return list(accounts.values())


def describe(acc):
    profile = acc["profile"]
    email = profile.get("emailAddress") or ""
    person = profile.get("displayName") or email.split("@")[0]
    org = profile.get("organizationName") or ""
    shared = acc["plan"] in ("Team", "Enterprise")
    return {
        "id": acc["id"],
        "name": (org if shared and org else person) or acc["sources"][0]["origin"],
        "email": email,
        "plan": acc["plan"],
        "origins": list(dict.fromkeys(s["origin"] for s in acc["sources"])),
    }


def find_claude():
    path = shutil.which("claude")
    candidates = [path, HOME + "/.local/bin/claude", "/usr/local/bin/claude", "/usr/bin/claude"]
    return next((c for c in candidates if c and os.access(c, os.X_OK)), None)


def ask(claude, path):
    """Has Claude Code refresh its reading. False when the folder has no working sign-in."""
    env = {k: v for k, v in os.environ.items() if not re.match(r"(CLAUDE|ANTHROPIC)", k)}
    if not is_default(path):
        env["CLAUDE_CONFIG_DIR"] = path
    # Empty --setting-sources: none of the user's hooks or plugins run.
    done = subprocess.run(
        [claude, "-p", "/usage", "--no-session-persistence", "--setting-sources", "", "--strict-mcp-config"],
        env=env, cwd=CACHE_DIR, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL, timeout=40)
    return b"subscription" in done.stdout or b"% used" in done.stdout


def saved_reading(path, account_uuid):
    """(time, limits) of the last usage Claude Code saved for this account, or (0, [])."""
    saved = load_config(path).get("cachedUsageUtilization")
    if not isinstance(saved, dict) or saved.get("accountUuid", account_uuid) != account_uuid:
        return 0, []
    data, when = saved.get("utilization"), saved.get("fetchedAtMs")
    if not isinstance(data, dict) or not isinstance(when, (int, float)):
        return 0, []
    return when / 1000, parse_limits(data)


def timestamp(value):
    try:
        return int(datetime.fromisoformat(value.replace("Z", "+00:00")).timestamp())
    except (AttributeError, ValueError):
        return None


def parse_limits(data):
    """Normalized limits; the widget translates their display names."""
    limits = []

    def add(key, short, percent, resets_at, model=None):
        if isinstance(percent, (int, float)) and key not in {limit["key"] for limit in limits}:
            limits.append({"key": key, "short": short, "model": model, "percent": percent,
                           "resetsAt": timestamp(resets_at)})

    for item in data.get("limits") or []:
        if not isinstance(item, dict):
            continue
        kind = item.get("kind") or "other"
        model = ((item.get("scope") or {}).get("model") or {}).get("display_name")
        key, short = {"session": ("session", "5h"), "weekly_all": ("weekly", "7d")}.get(
            kind, (kind + ":" + model, model) if model else (kind, kind))
        add(key, short, item.get("percent"), item.get("resets_at"), model)
    for field, key, short in (("five_hour", "session", "5h"), ("seven_day", "weekly", "7d")):
        window = data.get(field) or {}
        add(key, short, window.get("utilization"), window.get("resets_at"))
    spend = data.get("spend") or {}
    if spend.get("enabled") and spend.get("limit"):
        add("extra", "extra", spend.get("percent"), None)
    order = {"session": 0, "weekly": 1, "extra": 9}
    return sorted(limits, key=lambda limit: order.get(limit["key"], 5))


def update(acc, cached, now, force=False):
    """New cached state of the account. On errors, keeps the last limits read."""
    state = dict(cached or {})
    if now - state.get("checkedAt", 0) < (FORCE_INTERVAL if force else MIN_INTERVAL):
        return state
    state["checkedAt"] = now
    claude = find_claude()
    if not claude:
        state.update(status="error", problem="failed", detail="claude not found")
        return state
    signed_in, when, limits = False, 0, []
    for source in acc["sources"]:
        try:
            signed_in = ask(claude, source["path"]) or signed_in
        except (OSError, subprocess.TimeoutExpired):
            signed_in = True    # no answer says nothing about the sign-in
        when, limits = max((when, limits), saved_reading(source["path"], acc["profile"]["accountUuid"]),
                           key=lambda reading: reading[0])
        if now - when < STALE:
            break
    if limits and when > state.get("updatedAt", 0):
        state["history"] = record(state.get("history"), limits, when)
        state.update(limits=limits, updatedAt=when)
    if now - when < STALE:
        state.update(status="ok", problem="", detail="")
    elif signed_in:
        state.update(status="error", problem="offline", detail="")
    else:
        state.update(status="expired", problem="expired", detail="")
    return state


def record(history, limits, now):
    """Past readings per limit, one every HISTORY_STEP, for HISTORY_KEEP seconds."""
    out = {}
    for limit in limits:
        points = [p for p in (history or {}).get(limit["key"], []) if p[0] > now - HISTORY_KEEP]
        if not points or now - points[-1][0] >= HISTORY_STEP:
            points.append([int(now), limit["percent"]])
        out[limit["key"]] = points
    return out


def recent(points, key, now):
    points = [p for p in points if p[0] > now - (86400 if key == "session" else HISTORY_KEEP)]
    step = -(-len(points) // HISTORY_POINTS) or 1
    # Counted from the end, so the latest reading always stays.
    return points[::-1][::step][::-1]


def save_cache(path, data):
    fd, tmp = tempfile.mkstemp(dir=CACHE_DIR)
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        json.dump(data, f)
    os.replace(tmp, path)


def public(acc, state, now):
    limits = []
    for limit in state.get("limits") or []:
        # The window has reset since the last reading: the old number is void.
        over = limit["resetsAt"] is not None and limit["resetsAt"] <= now
        points = recent((state.get("history") or {}).get(limit["key"], []), limit["key"], now)
        limits.append(dict(limit, history=points, **({"percent": None, "resetsAt": None} if over else {})))
    return dict(describe(acc), status=state.get("status", "pending"),
                problem=state.get("problem", ""), detail=state.get("detail", ""), limits=limits,
                updatedAt=int(state.get("updatedAt", 0)))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--extra", action="append", default=[], help="another config folder")
    parser.add_argument("--hidden", action="append", default=[], help="account id to skip")
    parser.add_argument("--list", action="store_true", help="only list the accounts, no network")
    parser.add_argument("--force", action="store_true")
    args = parser.parse_args()

    accounts = discover(args.extra)
    if args.list:
        print(json.dumps({"accounts": [describe(a) for a in accounts]}))
        return
    accounts = [a for a in accounts if a["id"] not in args.hidden]
    os.makedirs(CACHE_DIR, mode=0o700, exist_ok=True)
    cache_path = os.path.join(CACHE_DIR, "usage.json")
    # One collector at a time: two widgets never ask twice.
    with open(os.path.join(CACHE_DIR, "lock"), "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        cache, now = read_json(cache_path), time.time()
        if accounts:
            with ThreadPoolExecutor(max_workers=8) as pool:
                states = list(pool.map(
                    lambda a: update(a, cache.get(a["id"]), now, args.force),
                    accounts))
            cache.update({a["id"]: s for a, s in zip(accounts, states)})
            save_cache(cache_path, cache)
    print(json.dumps({"accounts": [public(a, cache[a["id"]], now) for a in accounts],
                      "now": int(now)}))


if __name__ == "__main__":
    sys.exit(main())
