#!/usr/bin/env bash
set -uo pipefail

# A script, not inline in hypridle.conf: the Lua dispatch expression's quotes
# do not survive the `sh -c` hypridle wraps every command in.

. /etc/hypr/scripts/hypr-lua.sh

# A notification popup created while outputs are off can leave wayle and
# Hyprland ping-ponging a core at 100% until DPMS on; DND stops popups then.
DND_MARK="${XDG_RUNTIME_DIR:-/tmp}/idle-dpms-dnd"
dnd_enabled() { [[ $(wayle notify status) == *"Do Not Disturb: enabled"* ]]; }
# Only one caller can unlink the mark, so concurrent restores can't double-toggle.
restore_dnd() {
  if rm "$DND_MARK" 2>/dev/null; then
    dnd_enabled && wayle notify dnd >/dev/null
  fi
}

# hl.dsp.dpms takes { action = ... }; a bare string is silently a toggle.
case "${1:-}" in
  off)
    if ! dnd_enabled; then wayle notify dnd >/dev/null && touch "$DND_MARK"; fi
    hypr_dispatch 'hl.dsp.dpms({ action = "off" })'
    # Not left to `on`: hypridle skips on-resume when an inhibitor re-arms its
    # timers, and Hyprland wakes the screen on input by itself.
    setsid "$0" watch-wake </dev/null >/dev/null 2>&1 &
    ;;
  on)
    hypr_dispatch 'hl.dsp.dpms({ action = "on" })'
    restore_dnd
    ;;
  watch-wake)
    sleep 2
    while hyprctl monitors | grep -q 'dpmsStatus: 0'; do sleep 2; done
    restore_dnd
    ;;
  *)
    echo "usage: $0 on|off" >&2
    exit 1
    ;;
esac
