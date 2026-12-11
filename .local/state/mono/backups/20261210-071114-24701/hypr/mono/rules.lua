--  mono :: window and layer rules
--
--  match fields:  class, title, initial_class, initial_title, float, tag,
--                 xwayland, fullscreen, pin, focus, group, modal, workspace,
--                 content, xdg_tag
--  Rules are applied top to bottom; later matches win.

--  Apps that ask to be maximized on open are usually wrong about it.
hl.window_rule({
    name  = "suppress-maximize",
    match = { class = ".*" },

    suppress_event = "maximize",
})

--  Known XWayland drag-and-drop fix (from the upstream example).
hl.window_rule({
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },

    no_focus = true,
})

--  Floating dialogs, centred.
hl.window_rule({
    name  = "float-dialogs",
    match = { title = "^(Open File|Open Files|Save File|Save As|Select a File|Choose Files|Open Folder)" },

    float  = true,
    center = true,
    size   = "900 600",
})

--  Polkit / authentication prompts stay on top and keep focus.
hl.window_rule({
    name  = "float-auth",
    match = { class = "^(polkit-|hyprpolkitagent|org.kde.polkit-kde-authentication-agent-1)" },

    float       = true,
    center      = true,
    stay_focused = true,
})

--  Picture-in-picture: small, floating, pinned to the corner.
hl.window_rule({
    name  = "pip",
    match = { title = "^([Pp]icture[-\\s]?[Ii]n[-\\s]?[Pp]icture)" },

    float             = true,
    pin               = true,
    size              = "25% 25%",
    move              = "monitor_w-25%-20 monitor_h-25%-20",
    keep_aspect_ratio = true,
})

--  Plasma / Qt settings tools and anything else you want floating by class.
hl.window_rule({
    name  = "float-utils",
    match = { class = "^(systemsettings|org.kde.kcalc|pavucontrol|nm-connection-editor|blueman-manager|Bluetooth-sendto)$" },

    float  = true,
    center = true,
})

--  No animation for the scratchpad, it should feel instant.
hl.window_rule({
    name  = "scratch-instant",
    match = { workspace = "special:scratch" },

    no_anim = true,
})

--------------------------------------------------------------- layer rules --

-- No compositor fade on repeated OSD events.
hl.layer_rule({ name = "osd-instant", match = { namespace = "^mono-osd$" }, no_anim = true })
--  Namespaces come from the Quickshell side (WlrLayershell.namespace).

hl.layer_rule({
    name  = "bar-no-anim",
    match = { namespace = "^mono-bar$" },

    no_anim = true,
})

hl.layer_rule({
    name  = "launcher",
    match = { namespace = "^mono-launcher$" },

    --  Darken what is behind the launcher without blurring it.
    dim_around = true,
})

hl.layer_rule({
    name  = "pickers",

    --  Clipboard and emoji pickers dim what is behind them,
    --  same as the launcher.
    match = { namespace = "^mono-(picker|emoji|session)$" },

    dim_around = true,
})

hl.layer_rule({
    name  = "screenshot-overlay",

    --  The selector must appear instantly and never animate, or the
    --  animation ends up in the screenshot.
    match = { namespace = "^mono-screenshot$" },

    no_anim         = true,
    no_screen_share = false,
})

hl.layer_rule({
    name  = "notification-centre",
    match = { namespace = "^mono-notification-centre$" },

    above_lock = 0,
})

hl.layer_rule({
    name  = "notifications-above-lock",
    match = { namespace = "^mono-notifications$" },

    --  0 = below the lockscreen. Notifications must not leak while locked.
    above_lock = 0,
    no_anim    = false,
})
