-- Reticle Shell — Canonical Hyprland 0.57.2+ Lua Layer & Window Rules
-- Managed by scripts/reticle-sync-configs (mode: managed)
-- Loaded from ~/.config/hypr/hyprland.lua via pcall(require, "reticle-layers")
--
-- Disables compositor animations on QML-animated Reticle layer surfaces so Hyprland
-- never fights QML GPU transforms, and applies hardware compositor blur strictly to
-- obsidian glass overlays.

local reticleGlassLayers = {
    { name = "reticle-layer-control-center",     ns = "^reticle-control-center$",     ignore_alpha = 0.2 },
    { name = "reticle-layer-launcher",           ns = "^reticle-launcher$",           ignore_alpha = 0.2 },
    { name = "reticle-layer-wallpaper-carousel", ns = "^reticle-wallpaper-carousel$", ignore_alpha = 0.2 },
    { name = "reticle-layer-clipboard",          ns = "^reticle-clipboard$",          ignore_alpha = 0.2 },
    { name = "reticle-layer-screenshot-hud",     ns = "^reticle-screenshot-hud$",     ignore_alpha = 0.2 },
    { name = "reticle-layer-screenshot-preview", ns = "^reticle-screenshot-preview$", ignore_alpha = 0.2 },
    { name = "reticle-layer-emoji",              ns = "^reticle-emoji$",              ignore_alpha = 0.2 },
    { name = "reticle-layer-stylus-menu",        ns = "^reticle-stylus-menu$",        ignore_alpha = 0.2 },
    { name = "reticle-layer-touch-osk",          ns = "^reticle-touch-osk$",          ignore_alpha = 0.2 },
    { name = "reticle-layer-polkit-blur",        ns = "^reticle-polkit-blur$",        ignore_alpha = 0.0 },
    { name = "reticle-layer-polkit-blur2",       ns = "^reticle-polkit-blur2$",       ignore_alpha = 0.0 },
    { name = "reticle-layer-polkit-scrim",       ns = "^reticle-polkit-scrim$",       ignore_alpha = 0.0 },
    { name = "reticle-layer-polkit-prompt",      ns = "^reticle-polkit-prompt$",      ignore_alpha = 0.0 },
    { name = "reticle-layer-power-overlay",      ns = "^reticle-power-overlay$",      ignore_alpha = 0.0 },
}

for _, rule in ipairs(reticleGlassLayers) do
    hl.layer_rule({
        name = rule.name,
        match = { namespace = rule.ns },
        blur = true,
        ignore_alpha = rule.ignore_alpha,
        no_anim = true,
    })
end

local reticleOpaqueLayers = {
    { name = "reticle-layer-island",                ns = "^reticle-island$" },
    { name = "reticle-layer-detached-islands",      ns = "^reticle-detached-islands$" },
    { name = "reticle-layer-brightness-overlay",    ns = "^reticle-brightness-overlay$" },
    { name = "reticle-layer-screensaver",           ns = "^reticle-screensaver$" },
    { name = "reticle-layer-wallpaper",             ns = "^reticle-wallpaper$" },
    { name = "reticle-layer-interactive-wallpaper", ns = "^reticle-interactive-wallpaper$" },
    { name = "reticle-layer-home-pill",             ns = "^reticle-home-pill$" },
}

for _, rule in ipairs(reticleOpaqueLayers) do
    hl.layer_rule({
        name = rule.name,
        match = { namespace = rule.ns },
        blur = false,
        no_anim = true,
    })
end

-- Floating chrome rules for Reticle Settings, Reticle Shell Center, and detached island windows
hl.window_rule({
    name = "reticle-managed-detached-islands",
    match = { title = "^reticle-island:.*" },
    float = true,
    border_size = 0,
    no_shadow = true,
    no_blur = true,
    rounding = 0,
    pin = false,
})

hl.window_rule({
    name = "reticle-managed-settings-window",
    match = { title = "^(Reticle Settings)$" },
    float = true,
    center = true,
    border_size = 0,
    rounding = 16,
})

hl.window_rule({
    name = "reticle-managed-center-window",
    match = { title = "^(Reticle Shell Center)$" },
    float = true,
    center = true,
    border_size = 0,
    rounding = 16,
})
