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

# Fail fast when Cloud Environment has no logged-in miHoYo session (UserProfile is gitignored).
preflight_login() {
  uv run python - <<'PY'
import sqlite3
import sys
from pathlib import Path

profile = Path("3rdparty/WebBrowser/UserProfile/Integrated")
cookies_db = profile / "Default" / "Network" / "Cookies"
if not cookies_db.is_file():
    cookies_db = profile / "Default" / "Cookies"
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
}
if not cookies_db.is_file():
    print(
        "PREFLIGHT FAIL: missing logged-in Chrome profile "
        f"(no Cookies DB under {profile}). "
        "Restore 3rdparty/WebBrowser/UserProfile/Integrated into the Cloud Environment snapshot, then re-run.",
        file=sys.stderr,
    )
    raise SystemExit(3)
try:
    con = sqlite3.connect(f"file:{cookies_db}?mode=ro", uri=True)
    rows = con.execute("SELECT name, host_key FROM cookies").fetchall()
    con.close()
except Exception as e:
    print(f"PREFLIGHT FAIL: cannot read Cookies DB ({e})", file=sys.stderr)
    raise SystemExit(3)
hit = [
    (name, host)
    for name, host in rows
    if name in session_names and ("mihoyo" in (host or "") or "hoyoverse" in (host or ""))
]
if not hit:
    print(
        "PREFLIGHT FAIL: Chrome profile has no miHoYo/HoYoverse session cookie "
        f"(checked {cookies_db}). Device fingerprint cookies alone are not enough. "
        "Log in once (non-headless or restore snapshot), then re-run.",
        file=sys.stderr,
    )
    raise SystemExit(3)
print(f"PREFLIGHT OK: found {len(hit)} session cookie(s) in {cookies_db}")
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

if ! preflight_login; then
  echo "cloud_agent_run aborted mode=${mode} stamp=${stamp} exit=3 (login preflight)"
  exit 3
fi

ec=0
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
