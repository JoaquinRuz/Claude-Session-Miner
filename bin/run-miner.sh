#!/bin/bash
# run-miner.sh — one autonomous mining pass.
# Mines this machine's Claude Code session transcripts and appends durable insights
# (NDJSON) to a local inbox. Designed to be driven by cron/launchd/systemd on a schedule.
#
# Config resolution (first wins): environment > config.env next to this repo > defaults.
# Keep this wrapper + PROMPT.md on LOCAL disk (not a synced cloud folder) so a scheduler
# can always read them; only the OUTPUT inbox needs to be wherever you want the insights.
set -uo pipefail

SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SELF_DIR/.." && pwd)"

# Load optional config file (config.env) from the repo root if present.
if [ -f "$REPO_DIR/config.env" ]; then
  # shellcheck disable=SC1091
  set -a; . "$REPO_DIR/config.env"; set +a
fi

# --- Defaults (override via env or config.env) ------------------------------------------
: "${MINER_TRANSCRIPTS_GLOB:=$HOME/.claude/projects/*/*.jsonl}"
: "${MINER_INBOX:=$HOME/claude-session-insights}"
: "${MINER_MAX_FILES:=20}"
: "${MINER_MODEL:=claude-opus-4-8}"   # cost-sensitive alternative: claude-sonnet-5
: "${MINER_HOST:=$(hostname -s 2>/dev/null | tr '[:upper:]' '[:lower:]' | tr -c 'a-z0-9-' '-' | sed 's/-*$//')}"
: "${MINER_CLAUDE_BIN:=}"
: "${MINER_ALLOWED_TOOLS:=Bash Read Write Edit Glob Grep}"

export MINER_TRANSCRIPTS_GLOB MINER_INBOX MINER_MAX_FILES MINER_HOST

# Ensure a sane PATH under bare cron/launchd environments.
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"

CLAUDE="${MINER_CLAUDE_BIN:-$(command -v claude || true)}"
if [ -z "$CLAUDE" ] || [ ! -x "$CLAUDE" ]; then
  echo "ERROR: 'claude' CLI not found on PATH. Set MINER_CLAUDE_BIN to its absolute path." >&2
  exit 127
fi

mkdir -p "$MINER_INBOX"

LOGDIR="${MINER_LOG_DIR:-$MINER_INBOX/logs}"
mkdir -p "$LOGDIR"
STAMP="$(date +%Y-%m-%d_%H%M%S)"
RUNLOG="$LOGDIR/run_${STAMP}.log"

{
  echo "=== claude-session-miner start: $(date) ==="
  echo "host=$MINER_HOST  model=$MINER_MODEL  inbox=$MINER_INBOX  max=$MINER_MAX_FILES"
  echo "repo=$REPO_DIR  claude=$CLAUDE"

  # The prompt tells the agent to prefer the repo's digest.py; expose the repo path to it.
  PROMPT="$(cat "$SELF_DIR/PROMPT.md")
\n[runtime] Repo path (contains digest.py): $REPO_DIR"

  "$CLAUDE" -p "$PROMPT" \
    --model "$MINER_MODEL" \
    --allowedTools "$MINER_ALLOWED_TOOLS" \
    --permission-mode default
  rc=$?
  echo "=== claude-session-miner end (rc=$rc): $(date) ==="
  exit $rc
} >> "$RUNLOG" 2>&1
