#!/bin/bash
# Godot Agent Kit bridge for Claude Code: on / off / status, for this machine only.
#   tools/agent_bridge.sh on       write game/override.cfg (git-ignored, never exported)
#   tools/agent_bridge.sh off      remove it
#   tools/agent_bridge.sh status   show whether it is on and whether the editor/game bridges answer
# project.godot is never touched: Godot layers override.cfg on top of it when run from the project folder.
# Restart the Godot editor after switching.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CFG="$ROOT/game/override.cfg"
case "${1:-status}" in
  on)
    [ -d "$ROOT/game/addons/agent_bridge" ] || { echo "game/addons/agent_bridge is missing"; exit 1; }
    plugins=$(grep -E '^enabled=' "$ROOT/game/project.godot" | sed -E 's/^enabled=PackedStringArray\((.*)\)$/\1/')
    [ -n "$plugins" ] && plugins="$plugins, "
    cat > "$CFG" <<CFG
; LOCAL DEVELOPMENT ONLY (git-ignored, never exported). Written by tools/agent_bridge.sh.
; Turns on the Godot Agent Kit bridge for Claude Code without touching project.godot:
;  - the editor plugin (editor bridge, 127.0.0.1:6550)
;  - the AgentRuntime autoload (game bridge, 127.0.0.1:6551; only listens when the game is
;    launched from the editor or with --agent-bridge, and never in release exports)
; Remove it with: tools/agent_bridge.sh off

[autoload]

AgentRuntime="*res://addons/agent_bridge/runtime.gd"

[editor_plugins]

enabled=PackedStringArray(${plugins}"res://addons/agent_bridge/plugin.cfg")
CFG
    echo "agent bridge ON ($CFG). Restart the Godot editor." ;;
  off)
    rm -f "$CFG"; echo "agent bridge OFF. Restart the Godot editor." ;;
  status)
    [ -f "$CFG" ] && echo "override.cfg: present (bridge on)" || echo "override.cfg: absent (bridge off)"
    for p in 6550 6551; do
      if nc -z 127.0.0.1 $p 2>/dev/null; then echo "port $p: listening"; else echo "port $p: closed"; fi
    done
    if grep -q agent_bridge "$ROOT/game/project.godot"; then echo "WARNING: project.godot references agent_bridge; remove it before exporting"; exit 1; fi ;;
  *) sed -n '2,6p' "$0"; exit 1 ;;
esac
