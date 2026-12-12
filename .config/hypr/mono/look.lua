--  mono :: look and feel
--
--  Flat and sharp on purpose: no rounding, no blur, no shadows.
--  Colours come from mono/colors.lua, which `mono-theme` rewrites.

local colors = require("mono.colors")
local settings = require("settings")

------------------------------------------------------------------- monitors --

--  "preferred" mode, automatic position and scale works for the built-in
--  display and anything you plug in. For a fixed setup, be explicit, e.g.
--    hl.monitor({ output = "eDP-1", mode = "2880x1800@120", position = "0x0", scale = 2 })
hl.monitor({
    output   = "",
    mode     = settings.monitor_mode,
    position = "auto",
    scale    = settings.monitor_scale,
})

------------------------------------------------------------------ main look --

hl.config({
    general = {
        gaps_in  = settings.gaps_in,
        gaps_out = settings.gaps_out,

        border_size = settings.border_size,

        col = {
            active_border   = colors.border_active,
            inactive_border = colors.border_inactive,
        },

        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",

        snap = {
            enabled = true,
        },
    },

    decoration = {
        rounding         = 0,
        active_opacity   = 1.0,
        inactive_opacity = 1.0,
        dim_inactive     = false,

        blur = {
            enabled = false,
        },

        shadow = {
            enabled = false,
        },
    },

    dwindle = {
        preserve_split = true,
        smart_split    = false,
        smart_resizing = true,
    },

    misc = {
        disable_hyprland_logo    = true,
        disable_splash_rendering = false,
        force_default_wallpaper  = 0,


        --  Solid colour behind everything. No wallpaper daemon needed.
        background_color = colors.bg,

        focus_on_activate      = settings.focus_on_activate,
        animate_manual_resizes = false,
        enable_swallow         = false,
        new_float_force_onscreen = true,
    },

    cursor = {
        inactive_timeout = 10,
        hide_on_touch    = true,
    },

    ecosystem = {
        no_update_news  = true,
        no_donation_nag = true,
    },

    xwayland = {
        force_zero_scaling = true,
    },

    layers = {
        --  Lets the launcher and notifications draw over a fullscreen window.
        allow_new_top_layers_over_existing_fullscreen = true,
    },

    animations = {
        enabled = settings.animations,
    },
})

----------------------------------------------------------------- animations --

--  One curve, short durations. Movement should read as instant.
hl.curve("mono",      { type = "bezier", points = { { 0.2, 0 },  { 0, 1 } } })
hl.curve("monoLinear", { type = "bezier", points = { { 0, 0 },   { 1, 1 } } })

hl.animation({ leaf = "global",     enabled = true, speed = 4,  bezier = "mono" })
hl.animation({ leaf = "windows",    enabled = true, speed = 3,  bezier = "mono", style = "popin 96%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2,  bezier = "monoLinear", style = "popin 96%" })
hl.animation({ leaf = "border",     enabled = true, speed = 8,  bezier = "monoLinear" })
hl.animation({ leaf = "fade",       enabled = true, speed = 3,  bezier = "mono" })
hl.animation({ leaf = "layers",     enabled = true, speed = 3,  bezier = "mono", style = "fade" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 3, bezier = "mono", style = "slidefade 15%" })