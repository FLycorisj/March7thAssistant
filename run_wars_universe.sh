#!/bin/bash
cd /Users/lycorisj/Documents/Project/March7thAssistant
export MARCH7TH_GUI_STARTED=true
export PYTHONUNBUFFERED=1
export PATH="/Users/lycorisj/Documents/Project/March7thAssistant/.venv/bin:/opt/homebrew/bin:$PATH"
exec >> logs/wars_universe_run.log 2>&1
echo "===== START $(date) ====="
wars_exit=0
div_exit=0
echo "===== CURRENCY WARS ====="
uv run python main.py currencywars || wars_exit=$?
echo "===== DIVERGENT UNIVERSE ====="
uv run python main.py divergent || div_exit=$?
echo "===== END $(date) wars_exit=$wars_exit divergent_exit=$div_exit ====="
exit $(( wars_exit != 0 || div_exit != 0 ? 1 : 0 ))
