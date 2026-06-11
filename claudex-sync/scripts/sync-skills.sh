#!/bin/bash
# Two-way mirror of NEW skills between Claude Code and Codex.
# Only skills added AFTER the baseline snapshot are copied, so installing
# this never floods either agent with the other's historical library.
# Copies are verbatim; run the sync-skills-to-codex adaptation pass if a
# synced skill misbehaves in the other agent.
set -euo pipefail

CLAUDE="$HOME/.claude/skills"
CODEX="$HOME/.codex/skills"
STATE_DIR="$HOME/.local/state/skill-sync"
STATE="$STATE_DIR/known-skills.txt"
LOG="$STATE_DIR/sync.log"
# Skills that depend on agent-specific infrastructure and must not auto-copy.
DENYLIST="skill-creator"

mkdir -p "$STATE_DIR" "$CLAUDE" "$CODEX"

list() { ls -1 "$1" 2>/dev/null | grep -v '^\.' || true; }
denied() { echo "$DENYLIST" | tr ' ' '\n' | grep -qx "$1"; }
stamp() { date "+%Y-%m-%d %H:%M:%S"; }

# First run: snapshot what exists today as the baseline. Nothing is copied.
if [ ! -f "$STATE" ]; then
  { list "$CLAUDE"; list "$CODEX"; } | sort -u > "$STATE"
  echo "$(stamp) baseline created ($(wc -l < "$STATE" | tr -d ' ') skills known)" >> "$LOG"
  exit 0
fi

synced=0
for s in $(list "$CLAUDE"); do
  denied "$s" && continue
  if [ ! -d "$CODEX/$s" ] && ! grep -qx "$s" "$STATE"; then
    cp -R "$CLAUDE/$s" "$CODEX/$s"
    echo "$(stamp) claude -> codex: $s" >> "$LOG"
    synced=$((synced+1))
  fi
done
for s in $(list "$CODEX"); do
  denied "$s" && continue
  if [ ! -d "$CLAUDE/$s" ] && ! grep -qx "$s" "$STATE"; then
    cp -R "$CODEX/$s" "$CLAUDE/$s"
    echo "$(stamp) codex -> claude: $s" >> "$LOG"
    synced=$((synced+1))
  fi
done

{ list "$CLAUDE"; list "$CODEX"; } | sort -u > "$STATE"
[ "$synced" -gt 0 ] && echo "$(stamp) synced $synced skill(s)" >> "$LOG"
exit 0
