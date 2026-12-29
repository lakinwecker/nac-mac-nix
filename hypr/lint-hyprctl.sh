#!/usr/bin/env bash
# Fails if anything still talks to Hyprland the hyprlang way; both banned forms
# fail silently at runtime. See hypr/scripts/hypr-lua.sh.
#
# bin/scripts/* and hypr/scripts/* are matched by path, not suffix: the ones in
# bin/scripts carry no extension (they are installed to /etc/user-bin under
# their bare name) and so went unchecked, which is how `hyprctl keyword`
# survived in rotate-screen and theme-toggle.
set -uo pipefail

root=${1:-.}
status=0

mapfile -t files < <(
  find "$root" \
    \( -name .git -o -name result -o -path '*/node_modules' \) -prune -o \
    -type f \( -name '*.nix' -o -name '*.sh' -o -name '*.lua' -o -name '*.conf' -o -name '*.py' \
               -o -path '*/scripts/*' \) \
    -print | sort
)

uncommented() { grep -n '' "$1" | grep -vP '^\d+:\s*(#|--)'; }

report() {
  status=1
  while IFS= read -r line; do printf '%s:%s\n    %s\n' "$1" "$line" "$2" >&2; done <<<"$3"
}

for f in "${files[@]}"; do
  [ "$(basename "$f")" = "lint-hyprctl.sh" ] && continue

  if hits=$(uncommented "$f" | grep -P 'hyprctl\s+keyword'); then
    report "$f" "hyprlang-only, exits 0 doing nothing — use hypr_config / hypr_monitor" "$hits"
  fi

  # dispatch must get a Lua expression: an hl. call, or a var holding one.
  if hits=$(uncommented "$f" | grep -P "hyprctl\s+dispatch\s+(?![\"']?(hl\.|\\\$|@))"); then
    report "$f" "argument is parsed as Lua — use an hl.dsp.* expression" "$hits"
  fi
done

[ "$status" -eq 0 ] && echo "hyprctl-lua: clean (${#files[@]} files)"
exit "$status"
