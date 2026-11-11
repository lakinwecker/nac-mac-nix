-- Touchscreen gestures. Appended to hyprland.lua by hypr/default.nix.

hl.plugin.load("/etc/hypr/plugins/hyprgrass.so")

-- The plugin namespace under Lua is `hyprgrass`, NOT the hyprlang-era
-- `touch_gestures` — see docs/lua_migration.md in the hyprgrass source. Under
-- Lua only these five keys exist: sensitivity, long_press_delay, edge_margin,
-- resize_on_border_long_press and debug.send_cancel. workspace_swipe,
-- workspace_swipe_fingers, workspace_swipe_edge, workspace_swipe_cancel_ratio
-- and emulate_touchpad_swipe are all gone; the first three are replaced by
-- hg.gesture() below and cancel_ratio by hyprland's own gestures section.
hl.config({
    plugin = {
        hyprgrass = {
            sensitivity      = 4.0,
            long_press_delay = 400,
            edge_margin      = 100,
        },
    },

    -- Was plugin:touch_gestures:workspace_swipe_cancel_ratio. hyprgrass's
    -- "workspace" action is hyprland's own CWorkspaceSwipeGesture, so it reads
    -- the global knob. Surface-only override of the 0.3 set in hyprland.lua —
    -- a finger on glass needs a shorter commit distance than a trackpad.
    gestures = {
        workspace_swipe_cancel_ratio = 0.15,
    },
})

-- hl.plugin.hyprgrass is nil until the plugin loads after the first config
-- pass; without this guard that pass dies indexing a nil value.
local hg = hl.plugin.hyprgrass
if hg then

-- hg.gesture() is the touch counterpart of hl.gesture(): same action names,
-- driven by the touchscreen instead of the trackpad. It replaces two removed
-- config options:
--
--   * workspace_swipe/workspace_swipe_fingers = 3 -> the "workspace" gesture.
--   * emulate_touchpad_swipe = true -> the rest. That option used to forward
--     touch swipes into hyprland's trackpad gesture handling, which is what
--     made the hl.gesture() set in hyprland.lua fire on touch. There is no
--     global switch any more, so mirror that set explicitly.
--
-- workspace_swipe_edge = "r" has no replacement here on purpose: the
-- edge:r:l / edge:l:r binds below already switch workspaces from the right
-- edge, and registering a continuous right-edge workspace drag would compete
-- with them for the same gesture.
hg.gesture({ pattern = { kind = "swipe", fingers = 3, direction = "horizontal" }, action = "workspace" })
hg.gesture({ pattern = { kind = "swipe", fingers = 4, direction = "horizontal" }, action = "move" })
hg.gesture({ pattern = { kind = "swipe", fingers = 4, direction = "vertical" },   action = "resize" })
hg.gesture({ pattern = { kind = "swipe", fingers = 3, direction = "down" },       action = "fullscreen" })

hg.bind({ pattern = "swipe:2:l", action = hl.dsp.window.move({ direction = "left" }) })
hg.bind({ pattern = "swipe:2:r", action = hl.dsp.window.move({ direction = "right" }) })
hg.bind({ pattern = "swipe:2:u", action = hl.dsp.window.move({ direction = "up" }) })
hg.bind({ pattern = "swipe:2:d", action = hl.dsp.window.move({ direction = "down" }) })

hg.bind({ pattern = "edge:u:d", action = hl.dsp.exec_cmd("wtype -M logo -m logo") })
hg.bind({ pattern = "edge:d:u", action = hl.dsp.exec_cmd("/etc/user-bin/toggle-keeb show") })
hg.bind({ pattern = "edge:d:d", action = hl.dsp.exec_cmd("/etc/user-bin/toggle-keeb hide") })
hg.bind({ pattern = "edge:3:u:d", action = hl.dsp.window.close() })

hg.bind({ pattern = "edge:r:l", action = hl.dsp.focus({ workspace = "+1" }) })
hg.bind({ pattern = "edge:l:r", action = hl.dsp.focus({ workspace = "-1" }) })

hg.bind({ pattern = "tap:3", action = hl.dsp.exec_cmd("/etc/user-bin/toggle-keeb toggle") })

hg.bind({ pattern = "edge:l:d", action = hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 4%-") })
hg.bind({ pattern = "edge:l:u", action = hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 4%+") })

-- mouse = true: hold the gesture to drag/resize.
hg.bind({ pattern = "longpress:2", action = hl.dsp.window.drag(),   mouse = true })
hg.bind({ pattern = "longpress:3", action = hl.dsp.window.resize(), mouse = true })

hg.bind({ pattern = "pinch:4:o", action = hl.dsp.window.fullscreen({ mode = "maximized" }) })
hg.bind({ pattern = "pinch:4:i", action = hl.dsp.window.fullscreen({ mode = "fullscreen" }) })

-- ── Unlocking without a Type Cover ──────────────────────────────────────
--
-- hyprlock takes exclusive input through ext-session-lock-v1, so an ordinary
-- layer-shell keyboard cannot be seen or touched over it: with the Type Cover
-- detached there is no way to type a password. Two pieces fix that.
--
-- 1. The `above_lock` layer rule. Hyprland renders layer surfaces carrying it
--    in the lockscreen pass instead of the normal one, and value 2 (rather
--    than 1) also enters it into hit-testing, so touches land on the keyboard
--    rather than falling through to the lock surface. 1 would draw a keyboard
--    that cannot be tapped.
-- 2. A locked-only gesture to summon it. hyprgrass compares a bind's `locked`
--    against the session lock state for *equality*, so `locked = true` binds
--    fire only while locked and every bind above fires only while unlocked --
--    these are additional binds, not flags on the existing ones.
--
-- wvkbd injects through the virtual-keyboard protocol; hyprlock keeps
-- keyboard focus and receives the keystrokes.
--
-- Deliberately only the keyboard is reachable while locked. Giving the other
-- gestures `locked = true` would let anyone holding the machine close windows
-- and switch workspaces on a locked session.
hl.layer_rule({ match = { namespace = "wvkbd" }, above_lock = 2 })

hg.bind({ pattern = "edge:d:u", action = hl.dsp.exec_cmd("/etc/user-bin/toggle-keeb show"),   locked = true })
hg.bind({ pattern = "edge:d:d", action = hl.dsp.exec_cmd("/etc/user-bin/toggle-keeb hide"),   locked = true })
hg.bind({ pattern = "tap:3",    action = hl.dsp.exec_cmd("/etc/user-bin/toggle-keeb toggle"), locked = true })

end
