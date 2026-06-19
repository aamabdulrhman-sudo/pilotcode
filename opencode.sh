#!/bin/bash
# Opencode launcher for openpilot
# Usage: ./pilotcode/opencode.sh [args...]

DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$DIR" || exit 1

# Set up environment
export PATH="$DIR/pilotcode/bin:$PATH"
export OPENCODE_CONFIG="$DIR/pilotcode/.opencode.json"

# Load saved API key if present
[ -f "$HOME/.pilotcode_env" ] && source "$HOME/.pilotcode_env"

# Check for required environment variables
if [ -z "$ANTHROPIC_API_KEY" ] && [ -z "$OPENAI_API_KEY" ]; then
  echo "Warning: No API key set. Set ANTHROPIC_API_KEY or OPENAI_API_KEY."
  echo "  export ANTHROPIC_API_KEY=sk-ant-..."
  echo ""
fi

# Run opencode with openpilot config
exec "$DIR/pilotcode/bin/opencode" -c "$DIR" "$@"
