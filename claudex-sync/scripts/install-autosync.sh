#!/bin/bash
# Install a macOS launchd watcher that runs sync-skills.sh whenever
# ~/.claude/skills or ~/.codex/skills changes — so adding a skill in either
# agent mirrors it to the other automatically, within seconds.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SYNC_SCRIPT="$SCRIPT_DIR/sync-skills.sh"
PLIST="$HOME/Library/LaunchAgents/com.maikolabs.claudexsync.plist"

chmod +x "$SYNC_SCRIPT"

cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>com.maikolabs.claudexsync</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/bash</string>
    <string>$SYNC_SCRIPT</string>
  </array>
  <key>WatchPaths</key>
  <array>
    <string>$HOME/.claude/skills</string>
    <string>$HOME/.codex/skills</string>
  </array>
  <key>ThrottleInterval</key><integer>15</integer>
  <key>RunAtLoad</key><true/>
</dict>
</plist>
EOF

launchctl unload "$PLIST" 2>/dev/null || true
launchctl load "$PLIST"
echo "Auto-sync installed. Watching ~/.claude/skills and ~/.codex/skills."
echo "Log: ~/.local/state/skill-sync/sync.log"
