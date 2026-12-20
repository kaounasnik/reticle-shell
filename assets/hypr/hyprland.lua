-- Reticle Shell — Canonical Minimal Hyprland 0.57.2+ Lua Entrypoint
-- Deployed ONLY when ~/.config/hypr/hyprland.lua does not already exist (mode: create_if_missing).
-- Safe for bare Arch / minimal CachyOS installations without a pre-existing Hyprland preset.

hl.monitor({
    name = "",
    mode = "preferred",
    position = "auto",
    scale = "auto",
})

hl.config({
    general = {
        gaps_in = 4,
        gaps_out = 8,
        border_size = 2,
        layout = "dwindle",
        resize_on_border = false,
    },
    decoration = {
        rounding = 12,
        active_opacity = 1.0,
        inactive_opacity = 1.0,
        shadow = {
            enabled = true,
            range = 16,
            render_power = 3,
            color = "rgba(00000088)",
        },
        blur = {
            enabled = true,
            size = 5,
            passes = 2,
            new_optimizations = true,
        },
    },
    animations = {
        enabled = true,
        bezier = {
            "reticleEase, 0.22, 1.0, 0.36, 1.0",
            "reticleFast, 0.25, 0.1, 0.25, 1.0",
        },
        animation = {
            "windows, 1, 4, reticleEase, popin 88%",
            "windowsOut, 1, 3, reticleFast, popin 90%",
            "fade, 1, 3, reticleFast",
            "workspaces, 1, 4, reticleEase, slide",
        },
    },
    dwindle = {
        pseudotile = true,
        preserve_split = true,
    },
    ecosystem = {
        no_update_news = true,
        no_donation_nag = true,
    },
    misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        force_default_wallpaper = 0,
        background_color = "rgb(000000)",
        middle_click_paste = false,
    },
    xwayland = {
        force_zero_scaling = true,
    },
})

-- Reticle Shell canonical layer & window rules
pcall(require, "reticle-layers")

-- Reticle Theme Engine dynamic borders & dark Qt/GTK/XDG session environment
pcall(require, "reticle-theme")

-- Reticle Settings managed display & VRR rules
pcall(require, "reticle-monitors")

-- Reticle Settings managed keyboard layouts
pcall(require, "reticle-keyboard")

-- Reticle Settings managed trackpad, pointer & keyboard
pcall(require, "reticle-input")

-- Reticle Settings accessibility & cursor settings
pcall(require, "reticle-a11y")

-- Reticle Shell managed keybinds
pcall(require, "reticle-binds")

-- Reticle Shell canonical session autostart (launches reticle-shell-launch)
pcall(require, "reticle-autostart")
