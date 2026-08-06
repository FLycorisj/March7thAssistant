#!/usr/bin/env bash
# Idempotent install for Cursor Cloud Agent Builds.
set -euo pipefail
cd "$(dirname "$0")/.."

export TZ="${TZ:-Asia/Shanghai}"

if ! command -v uv >/dev/null 2>&1; then
  curl -LsSf https://astral.sh/uv/install.sh | sh
  export PATH="$HOME/.local/bin:$PATH"
fi

uv sync

# Ensure config exists (tracked in this private fork; fallback to example if missing)
if [[ ! -f config.yaml ]]; then
  if [[ -f assets/config/config.example.yaml ]]; then
    cp assets/config/config.example.yaml config.yaml
  elif [[ -f config.example.yaml ]]; then
    cp config.example.yaml config.yaml
  else
    echo "WARNING: config.yaml missing; Cloud Agent needs user config." >&2
  fi
fi

mkdir -p logs 3rdparty/WebBrowser/UserProfile

echo "install OK: $(uv run python -c 'import sys; print(sys.version)')"
