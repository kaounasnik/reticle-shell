-- Managed by Reticle Settings — Input & Pointer
-- Hardware-agnostic Hyprland 0.57.2+ Lua default template; auto-populated with
-- detected touchpad and stylus devices on first login by input_manager.py.

hl.config({
    input = {
        kb_layout = "us",
        kb_options = "grp:alt_shift_toggle",
        repeat_rate = 25,
        repeat_delay = 600,
        numlock_by_default = false,
        sensitivity = 0.0,
        accel_profile = "flat",
        left_handed = false,
        touchpad = {
            natural_scroll = true,
            tap_to_click = true,
            disable_while_typing = true,
            scroll_factor = 1.0,
        },
    },
    misc = {
        middle_click_paste = false,
    },
})

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
hl.gesture({ fingers = 3, direction = "up", action = "fullscreen" })
hl.gesture({ fingers = 3, direction = "down", action = "float" })
hl.gesture({ fingers = 4, direction = "left", action = { finish = function() hl.dispatch(hl.dsp.window.move({ workspace = "r+1" })) end } })
hl.gesture({ fingers = 4, direction = "right", action = { finish = function() hl.dispatch(hl.dsp.window.move({ workspace = "r-1" })) end } })
hl.gesture({ fingers = 4, direction = "up", action = "special", workspace_name = "magic" })
hl.gesture({ fingers = 4, direction = "down", action = "close" })
