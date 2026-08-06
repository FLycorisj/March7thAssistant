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
