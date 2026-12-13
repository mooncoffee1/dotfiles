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

hl.window_rule({
    name  = "float-dialogs",
    match = { title = "^(Open|Open File|Save|Save As|Rename|File|Folder|As|Select File|Select Folder).*$" },

    float  = true,
    center = true,
   -- size   = "900 600",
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
--  Add classes here; `hyprctl clients` prints the class of a running window.
hl.window_rule({
    name  = "float-utils",
    match = { class = "^(systemsettings|org.kde.kcalc|pavucontrol|nm-connection-editor|blueman-manager|Bluetooth-sendto|nwg-look|qt6ct|qt5ct|org.kde.kdeconnect.app)$" },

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

hl.layer_rule({
    name  = "bar-no-anim",
    match = { namespace = "^mono-bar$" },

    no_anim = true,

})

hl.layer_rule({
    name  = "launcher",
    match = { namespace = "^mono-launcher$" },

    dim_around = true,

    animation  = "slide bottom",

})

hl.layer_rule({
    name  = "pickers",

    match = { namespace = "^mono-(picker|emoji|session)$" },

    dim_around = true,

    animation = "slide bottom",
})

hl.layer_rule({
    name  = "polkit",
    match = { namespace = "^mono-polkit$" },
 
    dim_around = true,

    animation = "slide bottom",
})

hl.layer_rule({
    name  = "screenshot-overlay",

    --  The selector must appear instantly and never animate, or the
    --  animation ends up in the screenshot.
    match = { namespace = "^mono-screenshot$" },

    no_anim         = true,
    no_screen_share = false,
})

--  `still` holds the screen still while you pick a region:
--      https://github.com/faergeek/still
hl.layer_rule({
    name  = "still-freeze",

    --  A fullscreen snapshot of the desktop. `layers` slides, so without
    --  this the frozen copy travels in across the live one underneath,
    --  and the selector - which maps on top of it - is waiting on a
    --  surface that is still halfway in from an edge.
    match = { namespace = "^still$" },

    no_anim = true,
})

hl.layer_rule({
    name  = "settings",
    match = { namespace = "^mono-settings$" },

    above_lock = 0,

    --  Same as the notification centre: one surface, created when you
    --  open it and destroyed when you close it, anchored to the right
    --  edge - so the compositor can slide the whole panel in.
    animation  = "slide right",
})

hl.layer_rule({
    name  = "notification-centre",
    match = { namespace = "^mono-notification-centre$" },

    above_lock = 0,

    dim_around = true,

    animation  = "slide right",
})

hl.layer_rule({
    name  = "notifications",
    match = { namespace = "^mono-notifications$" },

    above_lock = 0,

    animation  = "slide right",
})

--------------------------------------------------------------- smart gaps --

hl.workspace_rule({
    workspace = "w[tv1]s[false]",
    gaps_out = 0,
    gaps_in = 0,
})

hl.workspace_rule({
    workspace = "f[1]s[false]",
    gaps_out = 0,
    gaps_in = 0,
})

hl.window_rule({
    name = "smart-gaps-single",
    match = {
        float = false,
        workspace = "w[tv1]s[false]",
    },

    border_size = 0,
    rounding = 0,
    no_shadow = true,
})

hl.window_rule({
    name = "smart-gaps-fullscreen",
    match = {
        float = false,
        workspace = "f[1]s[false]",
    },

    border_size = 0,
    rounding = 0,
    no_shadow = true,
})