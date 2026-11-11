# CLAUDE.md

Flake-based NixOS configurations for personal machines, plus matching live installer ISOs.

## Machines

| Host | Hardware | Desktop | User |
|------|----------|---------|------|
| harry | Surface Pro 9 (Intel) | Hyprland | lakin |
| gratch | AMD laptop | Hyprland | lakin |
| trunkie | Threadripper desktop | Hyprland | lakin |
| roach | Asus TUF F16 (Intel + NVIDIA) | Hyprland | lakin |
| shrike | Dell XPS 16 9650 (Intel Panther Lake) | Hyprland | lakin |
| souris | Dell XPS 13 9370 (Kaby Lake R) | GNOME | anita |
| cornfield | ThinkPad T460 (Skylake) | XFCE | clown |

## Build & Install

See [docs/build.md](docs/build.md).

## Backup

`backup.sh` builds and drives trunkie's backup pool (2x4TB btrfs RAID1 over
LUKS) and wraps the restic repo that mirrors it to OVH object storage. See
[docs/backup.md](docs/backup.md).

## trunkie migration

trunkie is being rebuilt from Arch to NixOS. Disk layout, pre-install steps,
and what is backed up where: [docs/trunkie-plan.md](docs/trunkie-plan.md).

## Binary cache

Stage 1 live: `./cache.sh push <host>...` builds on trunkie and copies the
closure into a signed static cache on the backup pool (`/mnt/backup/nix-cache`),
served by nginx on 8080 over the LAN (`192.168.50.15`) and nebula
(`172.16.100.7`) (`nix-cache/server.nix`). The signing key lives in pass under
`lakin.ca/nix-cache/`. souris imports `nix-cache/client.nix` (LAN only); harry imports `nix-cache/nebula-client.nix`, which adds the nebula address. The pool
must be open. attic is
still the longer-term plan: [docs/binary-cache.md](docs/binary-cache.md).

## Architecture

`machines.nix` is the **machine registry** — a single attrset keyed by hostname declaring each machine's desktop, hardware modules, username, and any overrides. `flake.nix` imports it and generates all `nixosConfigurations` (N hosts x {iso, installed}) via `mkIso`/`mkInstalled` helpers. To add a machine: add an entry to `machines.nix` + create `hosts/<name>/default.nix`.

### Machine registry fields (`machines.nix`)

- `desktop` — `"hyprland"` | `"xfce"` | `"gnome"` (required)
- `username` — defaults to `"lakin"`
- `hardware` — list of `nixos-hardware` module name strings, defaults to `[]`
- `hyprHostConfig` / `hyprWallpaper` / `hyprgrass` / `hyprIdleTimeouts` / `hyprSuspendOnAc` / `hyprDynamicCursorsMode` — Hyprland-specific overrides
- There is **no** per-host Hyprland version field. Hyprland and xdg-desktop-portal-hyprland come from nixpkgs (prebuilt on cache.nixos.org). Three plugins are built locally against `pkgs.hyprland`: hyprgrass, from nixpkgs's recipe with `src` swapped to the `hyprgrass-src` input and `wf-touch` swapped for the one hyprgrass pins in its own `nix/wf-touch.nix` (nixpkgs's older wf-touch lacks the virtual `exceeds_tolerance` hyprgrass overrides; nixpkgs's own hyprgrass is not cached); hypr-dynamic-cursors, the same way from `hypr-dynamic-cursors-src` (nixpkgs's cached build is the 0.56.1 commit, which compiles against 0.56.2 but throws in its init and never loads); and the sandwichfarm hyprexpo fork from `hyprexpo-src` (not in nixpkgs). All three inputs are pinned to the commit/tag each plugin publishes for the Hyprland version nixpkgs ships — currently 0.56.2. When a nixpkgs update moves Hyprland, bump those three inputs to the matching pins (`hyprpm.toml` rows / fork tags). lan-mouse's InputCapture portal needs xdph ≥ 1.4.0.
- `programs.hyprland.withUWSM = true` is set only so the module's `genFinalPackage` override matches nixpkgs's defaults; with it `false` the derivation hash changes and Hyprland compiles locally instead of substituting. greetd still launches `start-hyprland-session`, not UWSM.
- `ghosttyOpacity` — ghostty `background-opacity`, 0.0–1.0, default `0.85`. Rendered with `builtins.toJSON`; `toString` would emit `0.950000`.
- `xfceWallpaper` / `xfceAvatar` — XFCE-specific overrides
- `ollamaAccel` — ollama acceleration: `"cpu"` (default), `"cuda"` (roach), `"rocm"` (trunkie)
- `devTools` — heavier dev modules (nvim, zellij, ollama, latex), defaults to `true`
- `diskoConfig` — path to custom disko layout, defaults to `./disko-config.nix`
- `extraModules` — list of extra NixOS modules

### Directory layout

```
machines.nix         Machine registry (one entry per host)
common/              Shared config (networking, desktop, audio, bluetooth, packages, user)
hosts/<name>/        Hardware-specific config per machine
hypr/                Hyprland desktop module
xfce/                XFCE desktop module
gnome/               GNOME desktop module
ghostty/ nvim/ git/  Program modules (imported by common/default.nix)
starship/ bin/ zellij/ ai/ pi/
```

### Module composition

- `commonModules = [ ./common ]` — imports themed sub-modules + program directories (not desktop environment).
- Desktop environment (`./hypr`, `./xfce`, or `./gnome`) is selected by the `desktop` field in `machines.nix`.
- Hardware modules are resolved from string names via `nixos-hardware.nixosModules.${name}`.
- `specialArgs` are computed per machine from the registry entry by `mkSpecialArgs`.
- Shared settings go in `common/*.nix`. Hardware-specific settings go in `hosts/<name>/default.nix`.

## harry (Surface Pro 9) specifics

- Type Cover at LUKS prompt needs `pinctrl_tigerlake`, `intel_lpss*`, `surface_aggregator*`, `surface_hid*`, `hid_multitouch`, `ithc` in `boot.initrd.kernelModules`. Don't remove without testing.
- Firmware only supports s2idle. `mem_sleep_default=s2idle`, `i915.enable_psr=0` and `pci=hpiosize=0` are load-bearing — see [docs/suspend-harry.md](docs/suspend-harry.md) for why the last one matters and which plausible-looking fixes don't work.
- `surface_gpe` never binds on this hardware (firmware writes `sys_vendor` with a leading space; the driver uses `DMI_EXACT_MATCH`). Blacklisting it changes nothing either way.
- Hibernate is not configured. Lid is plain `suspend`.
- ithc/iptsd/iio-hyprland are reloaded after resume via `powerManagement.resumeCommands`. This was formerly a `surface-touchscreen-resume` systemd unit bound to `post-resume.target` — **that target does not exist in nixpkgs**, so the unit never ran on any boot. Don't reintroduce `post-resume.target`; `powerManagement.resumeCommands` (merged `types.lines`, runs in `sleep-actions.service` preStop) is the wired-up option.

## Hyprland Lua config

`hypr/hyprland.lua` — hyprlang was deprecated in 0.55 and is dropped in 0.57,
so the compositor config is Lua. `hyprlock.conf` and `hypridle.conf` still take
hyprlang and are unaffected. Per-host `hyprHostConfig` strings in `machines.nix`
and `hypr/hyprgrass.lua` are Lua too, since they are concatenated onto the same
file. https://hypr.land/news/26_lua/

Reference material is local, not on the wiki (which renders via JS and loses the
code blocks): the Hyprland package ships `share/hypr/hyprland.lua` (a worked
example) and `share/hypr/stubs/hl.meta.lua` (the whole `hl` API). Dispatcher
argument shapes live in the source at
`src/config/lua/bindings/LuaBindingsDispatchers.cpp`.

Verify any change with `Hyprland --verify-config -c <file>` before switching —
it catches bad keys, dispatcher shapes and Lua syntax without touching the
running session. Two caveats: it does not dlopen plugins, so `unknown config key
'plugin.*'` notices are first-pass artifacts rather than errors; and for the
same reason a plugin's own Lua namespace (`hl.plugin.hyprgrass`) is nil on that
first pass, so guard uses of it with `if hg then ... end`.

Gotchas found during the migration:
- `movetoworkspacesilent` is `hl.dsp.window.move({ workspace = N, follow = false })`.
- `hl.gesture`'s `action` takes a string, a table of start/update/finish
  callbacks, or a plain Lua function — a bare dispatcher errors, so wrap it.
- Plugin option keys are **renamed** for Lua: `luaConfigValueName` rewrites `:`
  to `.` and `-` to `_`, so `plugin:dynamic-cursors:shake:threshold` is
  `plugin.dynamic_cursors.shake.threshold`. `hyprctl getoption` still reports
  the legacy colon/hyphen name, which makes this easy to get backwards — check
  it live with `hyprctl eval` plus `getoption` rather than assuming.
- hyprgrass renamed its whole namespace for Lua: `plugin:touch_gestures:*`
  became `plugin.hyprgrass.*`, and only `sensitivity`, `long_press_delay`,
  `edge_margin`, `resize_on_border_long_press` and `debug.send_cancel` survive.
  `workspace_swipe`, `workspace_swipe_fingers`, `workspace_swipe_edge` and
  `emulate_touchpad_swipe` are gone — use `hl.plugin.hyprgrass.gesture()`
  (same action names as `hl.gesture`) instead. `workspace_swipe_cancel_ratio`
  moves to hyprland's own `gestures` section, since hyprgrass's `"workspace"`
  action *is* hyprland's `CWorkspaceSwipeGesture`. The plugin source ships the
  details in `docs/lua_migration.md` and `docs/configuration.md`.
- hyprexpo (the sandwichfarm fork, both the v0.55.4 and v0.56.0 pins) renamed
  upstream's single `gap_size` to `gaps_in` (spacing between tiles) + `gaps_out`
  (outer margin, default 0). No compat alias.
- Plugins load *after* the first config pass, so their keys are unknown then;
  `handlePluginLoads()` calls `reload()` and the values apply on the second
  pass. That means `--verify-config` cannot validate plugin keys at all: it
  never dlopens the plugins, so it reports *every* `plugin.*` key as unknown
  and a genuinely wrong one is indistinguishable from a correct one.
- To actually check plugin keys, use the running session, which has them
  loaded: `hyprctl configerrors` lists only the keys that are still wrong on
  the second pass, and `hyprctl getoption plugin:<name>:<key>` (legacy
  colon form) prints `no such option` for a bad key versus the value plus
  `set: true/false` for a real one. A wrong key is *not* silently dropped —
  `configerrors` keeps reporting it, which is the "unknown config key" banner
  that shows up at session start.

## Conventions

- The power menu (`hypr/scripts/power-menu.sh`, bound to `XF86PowerOff`) uses **wlogout, not rofi** — rofi has no touch support, which makes the menu undismissable on a Surface with the Type Cover detached. Keep the `Cancel` entry: wlogout closes on Esc, and Esc needs a keyboard. `hypr/wlogout.css` is a template; `@icons@` is substituted at build time in `hypr/default.nix`.

- ISO builds use `gzip -Xcompression-level 1` for faster (larger) images during dev.
- `iso-packages.nix` is shared between installer and installed configs.
- lan-mouse listens on TCP/UDP **4343** (4242 is taken by nebula).

## Verifying changes — do NOT run full builds

Do not run `nix build .#nixosConfigurations.<host>.config.system.build.toplevel` or `nixos-rebuild build` to verify edits. These pull in kernels, hyprland, mesa, etc. and can pin all CPUs for tens of minutes when the cache misses. The user runs the real rebuild themselves.

For syntax/eval checks, use one of:
- `nix eval .#nixosConfigurations.<host>.config.system.build.toplevel.drvPath` — evaluates the module tree without building anything.
- `nix flake check --no-build` — evaluates all outputs.
- `nix-instantiate --parse <file.nix>` — pure parse check for a single file.

If a real build is genuinely required, ask first.
