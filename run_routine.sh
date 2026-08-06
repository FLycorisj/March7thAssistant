#!/bin/bash
set -e
cd /Users/lycorisj/Documents/Project/March7thAssistant
export MARCH7TH_GUI_STARTED=true
export PATH="/Users/lycorisj/Documents/Project/March7thAssistant/.venv/bin:/opt/homebrew/bin:$PATH"
exec >> logs/routine_run.log 2>&1
echo "===== START $(date) ====="
# clear stale locks only
PROFILE="3rdparty/WebBrowser/UserProfile/Integrated"
for f in SingletonLock SingletonCookie SingletonSocket; do
  if [ -L "$PROFILE/$f" ] || [ -f "$PROFILE/$f" ]; then
    # only remove if no chrome using profile - skip if chrome alive
    :
  fi
done
uv run python main.py routine
echo "===== END $(date) exit=$? ====="
