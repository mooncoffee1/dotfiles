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

--  Sliding, not fading.
--
--  Everything that can move, moves: windows, layers and workspaces all
--  enter and leave by travelling from an edge. popin is gone entirely -
--  a box growing in place is a different language from a box arriving.
--  fade is still here but demoted to a short cross-dissolve underneath
--  the movement rather than the thing you notice.
--
--  speed is a duration, not a rate: a bigger number is slower. Decimals
--  are allowed.
--
--  Curves are asymmetric on purpose. Things that arrive decelerate into
--  place; things that leave accelerate away, so a window you have
--  already decided to close is visually gone before the animation
--  finishes. No overshoot anywhere - a flat, sharp UI that bounces reads
--  as a toy.
hl.curve("mono",       { type = "bezier", points = { { 0.2, 0 },  { 0, 1 } } })
hl.curve("monoOut",    { type = "bezier", points = { { 0.5, 0 },  { 0.9, 0.3 } } })
hl.curve("monoLinear", { type = "bezier", points = { { 0, 0 },    { 1, 1 } } })

hl.animation({ leaf = "global",      enabled = true, speed = 3,   bezier = "mono" })

--  windowsIn inherits this one. Direction is taken from where the window
--  lands, so a tile opening on the right enters from the right.
hl.animation({ leaf = "windows",     enabled = true, speed = 2.5, bezier = "mono",      style = "slide" })
hl.animation({ leaf = "windowsOut",  enabled = true, speed = 1.8, bezier = "monoOut",   style = "slide" })

--  The one that does the work in a tiler, and the one that was missing.
--  windowsMove is every neighbour resizing when you open, close, move or
--  swap something. It takes no style - it is pure geometry, which is
--  already movement. Unset it inherited "slide" from windows, which
--  means nothing for a window being resized rather than created.
hl.animation({ leaf = "windowsMove", enabled = true, speed = 3,   bezier = "mono" })

--  Panels travel in from the edge they are anchored to. Four surfaces
--  are pinned back to fade in rules.lua - see the note there.
hl.animation({ leaf = "layers",      enabled = true, speed = 2.5, bezier = "mono",      style = "slide" })
hl.animation({ leaf = "layersOut",   enabled = true, speed = 2,   bezier = "monoOut",   style = "slide" })

--  The whole workspace moves sideways rather than cross-fading, which
--  reads as position rather than replacement. slidevert for up/down,
--  slidefade if you want opacity mixed back in.
hl.animation({ leaf = "workspaces",  enabled = true, speed = 3,   bezier = "mono",      style = "slide" })

--  800ms was long enough to still be running when you focused the next
--  window, so the border never quite caught up with where you were.
hl.animation({ leaf = "border",      enabled = true, speed = 3,   bezier = "monoLinear" })

--  Nothing here uses gradient borders, and with style = "loop" this
--  renders new frames at the refresh rate forever. Off.
hl.animation({ leaf = "borderangle", enabled = false })

--  Short, and linear so it does not draw attention to itself. This also
--  covers fadeDim, which is the dim_around darkening behind the
--  launcher and the polkit dialog.
hl.animation({ leaf = "fade",        enabled = true, speed = 1.5, bezier = "monoLinear" })
