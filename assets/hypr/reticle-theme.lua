-- Managed by Reticle Theme Engine
-- Canonical Reticle dark-theme session environment (persists across greetd / non-UWSM logins)
local function _reticle_path_exists(path)
    if type(io) ~= "table" or type(io.open) ~= "function" then
        return false
    end
    local ok, fh = pcall(io.open, path, "r")
    if ok and fh then
        fh:close()
        return true
    end
    return false
end

local _qtPlatformTheme = _reticle_path_exists("/usr/lib/qt6/plugins/platformthemes/libKDEPlasmaPlatformTheme6.so")
    and "kde"
    or (_reticle_path_exists("/usr/lib/qt6/plugins/platformthemes/libqt6ct.so") and "qt6ct" or "qt6ct")

hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_QPA_PLATFORMTHEME", _qtPlatformTheme)
hl.env("QS_NO_RELOAD_POPUP", "1")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")

hl.config({
    general = {
        resize_on_border = false,
        col = {
            active_border = {
                colors = { "rgba(99bff5ff)", "rgba(96bff8ff)" },
                angle = 45,
            },
            inactive_border = "rgba(4b4e5866)",
        },
    },
    decoration = {
        blur = {
            enabled = true,
            size = 5,
            passes = 2,
            new_optimizations = true,
        },
    },
    misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        force_default_wallpaper = 0,
        background_color = "rgb(000000)",
    },
})

-- Reticle Shell layer & window rules are canonically managed in reticle-layers.lua.

-- Source live wallpaper/mode border accent snippet written by theme_apply.py
pcall(require, "reticle-theme-colors")
