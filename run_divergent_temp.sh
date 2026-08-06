#!/bin/bash
cd /Users/lycorisj/Documents/Project/March7thAssistant
export MARCH7TH_GUI_STARTED=true
export PYTHONUNBUFFERED=1
export PATH="/Users/lycorisj/Documents/Project/March7thAssistant/.venv/bin:/opt/homebrew/bin:$PATH"
exec >> logs/wars_universe_run.log 2>&1
echo "===== DIVERGENT TEMP START $(date) ====="
uv run python run_divergent_temp.py
code=$?
echo "===== DIVERGENT TEMP END $(date) exit=$code ====="
exit $code
