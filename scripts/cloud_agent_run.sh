#!/usr/bin/env bash
# Cloud Agent entry: run daily / weekly / auto for March7thAssistant (cloud game).
set -uo pipefail
cd "$(dirname "$0")/.."

export MARCH7TH_GUI_STARTED=true
export PYTHONUNBUFFERED=1
export MARCH7TH_AFTER_FINISH=Exit
export TZ="${TZ:-Asia/Shanghai}"
export PATH="${PWD}/.venv/bin:${HOME}/.local/bin:/opt/homebrew/bin:${PATH}"

mode="${1:-auto}"  # auto | daily | weekly | currencywars | divergent
mkdir -p logs
stamp="$(date '+%Y-%m-%d_%H%M%S')"

# Fail fast when Chrome profile has no real miHoYo session (QR login is not viable on headless Cloud Agents).
require_logged_in_user_profile() {
  uv run python - <<'PY'
import os
import sqlite3
import sys
from pathlib import Path

candidates = [
    Path("3rdparty/WebBrowser/UserProfile/Integrated/Default/Network/Cookies"),
    Path("3rdparty/WebBrowser/UserProfile/Integrated/Default/Cookies"),
]
# Session-bearing cookie names seen after a successful 米哈游账号登录.
session_names = {
    "cookie_token",
    "cookie_token_v2",
    "account_id",
    "account_id_v2",
    "ltoken",
    "ltoken_v2",
    "ltuid",
    "ltuid_v2",
    "login_ticket",
    "stoken",
    "stuid",
}

cookie_db = next((p for p in candidates if p.is_file()), None)
if cookie_db is None:
    print(
        "ERROR: missing Chrome UserProfile cookies under "
        "3rdparty/WebBrowser/UserProfile/Integrated/Default/. "
        "Restore a logged-in profile into the Cloud Environment snapshot "
        "(do not commit it to git), then re-run.",
        file=sys.stderr,
    )
    raise SystemExit(3)

try:
    con = sqlite3.connect(f"file:{cookie_db}?mode=ro", uri=True)
    rows = con.execute(
        "SELECT name FROM cookies WHERE host_key LIKE '%mihoyo%' OR host_key LIKE '%hoyoverse%'"
    ).fetchall()
except Exception as exc:
    print(f"ERROR: cannot read UserProfile cookies ({cookie_db}): {exc}", file=sys.stderr)
    raise SystemExit(3)

names = {r[0] for r in rows}
if not (names & session_names):
    print(
        "ERROR: UserProfile has no miHoYo login session cookies "
        f"(found only: {sorted(names) or 'none'}). "
        "Cloud Agent cannot complete QR login unattended. "
        "Copy a logged-in 3rdparty/WebBrowser/UserProfile/Integrated into the "
        "environment snapshot / mount, then re-run.",
        file=sys.stderr,
    )
    raise SystemExit(3)

print(f"UserProfile login OK ({cookie_db})")
PY
}

cleanup_browser() {
  pkill -f 'chromedriver|Google Chrome for Testing|main.py' 2>/dev/null || true
  rm -f 3rdparty/WebBrowser/UserProfile/Integrated/Singleton{Lock,Cookie,Socket} 2>/dev/null || true
  sleep 1
}

run_task() {
  local task="$1"
  local log="$2"
  echo "===== START ${task} $(date) =====" | tee -a "$log"
  cleanup_browser
  uv run python main.py "$task" >>"$log" 2>&1
  local ec=$?
  echo "===== END ${task} $(date) exit=${ec} =====" | tee -a "$log"
  return "$ec"
}

need_weekly() {
  # Heuristic: if either weekly timestamp looks stale vs Monday 4:00 Asia/Shanghai, run weekly.
  # Agent should still verify 18000 scores in logs/config; this only picks the command set.
  uv run python - <<'PY'
import time
from datetime import datetime, timedelta, timezone
try:
    import yaml
except ImportError:
    # without pyyaml, always suggest weekly on Monday-Wednesday mornings
    print("yes" if datetime.now().weekday() <= 2 else "no")
    raise SystemExit
from pathlib import Path
cfg = yaml.safe_load(Path("config.yaml").read_text(encoding="utf-8")) or {}
tz = timezone(timedelta(hours=8))
now = datetime.now(tz)
# last Monday 4:00
days_since_mon = now.weekday()
monday = (now - timedelta(days=days_since_mon)).replace(hour=4, minute=0, second=0, microsecond=0)
if now < monday:
    monday -= timedelta(days=7)
def stale(key):
    ts = float(cfg.get(key) or 0)
    return ts < monday.timestamp()
if stale("currencywars_timestamp") or stale("weekly_divergent_timestamp"):
    print("yes")
else:
    print("no")
PY
}

ec=0
case "$mode" in
  daily|currencywars|divergent|weekly|auto)
    if ! require_logged_in_user_profile; then
      echo "cloud_agent_run aborted: logged-in UserProfile required (mode=${mode})" | tee -a logs/routine_run.log
      exit 3
    fi
    ;;
esac

case "$mode" in
  daily)
    run_task routine "logs/routine_run.log" || ec=$?
    ;;
  currencywars)
    run_task currencywars "logs/wars_universe_run.log" || ec=$?
    ;;
  divergent)
    run_task divergent "logs/wars_universe_run.log" || ec=$?
    ;;
  weekly)
    run_task currencywars "logs/wars_universe_run.log" || ec=$?
    run_task divergent "logs/wars_universe_run.log" || ec=$?
    ;;
  auto)
    run_task routine "logs/routine_run.log" || ec=$?
    if [[ "$(need_weekly)" == "yes" ]]; then
      run_task currencywars "logs/wars_universe_run.log" || ec=$?
      run_task divergent "logs/wars_universe_run.log" || ec=$?
    fi
    ;;
  *)
    echo "usage: $0 {auto|daily|weekly|currencywars|divergent}" >&2
    exit 2
    ;;
esac

cleanup_browser
echo "cloud_agent_run done mode=${mode} stamp=${stamp} exit=${ec}"
exit "$ec"
