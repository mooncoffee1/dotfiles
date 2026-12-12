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

--  Short durations. Movement should read as instant.
--
--  speed is a duration, not a rate: a bigger number is a slower
--  animation. Decimals are allowed.
--
--  Curves are asymmetric on purpose. Things that arrive decelerate into
--  place; things that leave accelerate away, so a window you have already
--  decided to close is visually gone before the animation finishes. No
--  overshoot anywhere - a flat, sharp UI that bounces reads as a toy.
hl.curve("mono",       { type = "bezier", points = { { 0.2, 0 },  { 0, 1 } } })
hl.curve("monoOut",    { type = "bezier", points = { { 0.5, 0 },  { 0.9, 0.3 } } })
hl.curve("monoLinear", { type = "bezier", points = { { 0, 0 },    { 1, 1 } } })

hl.animation({ leaf = "global",      enabled = true, speed = 3,   bezier = "mono" })

--  windowsIn inherits this one.
--
--  80%, not 96%. A window growing the last 4% of its size is animated
--  only in the sense that a number changed - there is nothing to see.
--  80% is visible without being theatrical.
hl.animation({ leaf = "windows",     enabled = true, speed = 2.5, bezier = "mono",      style = "popin 80%" })
hl.animation({ leaf = "windowsOut",  enabled = true, speed = 1.8, bezier = "monoOut",   style = "popin 85%" })

--  The one that does the work in a tiler, and the one that was missing:
--  windowsMove is every neighbour resizing when you open, close, move or
--  swap something. Unset, it inherited "popin 80%" from windows, which
--  means nothing for a window that is being resized rather than created.
--  This is what makes the layout look like it settles instead of
--  teleporting - slightly slower than the open for exactly that reason.
hl.animation({ leaf = "windowsMove", enabled = true, speed = 3,   bezier = "mono" })

--  800ms was long enough to still be running when you focused the next
--  window, so the border never quite caught up with where you were.
hl.animation({ leaf = "border",      enabled = true, speed = 3,   bezier = "monoLinear" })

--  Nothing here uses gradient borders, and with style = "loop" this
--  renders new frames at the refresh rate forever. Off.
hl.animation({ leaf = "borderangle", enabled = false })

hl.animation({ leaf = "fade",        enabled = true, speed = 2,   bezier = "mono" })

--  Layer rules override this per namespace (see rules.lua); fade is what
--  everything without a rule falls back to.
hl.animation({ leaf = "layers",      enabled = true, speed = 3,   bezier = "mono", style = "fade" })
hl.animation({ leaf = "workspaces",  enabled = true, speed = 3,   bezier = "mono", style = "fade" })
