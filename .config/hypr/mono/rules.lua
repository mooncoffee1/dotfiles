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

    --  Pinned to fade while `layers` slides.
    --
    --  This surface is anchored to all four edges - it IS the dim. Slide
    --  it and the darkening travels off the screen with it, which is the
    --  behaviour you already rejected once on polkit. Delete this line
    --  to see it.
    animation = "fade",
})

hl.layer_rule({
    name  = "pickers",

    --  Clipboard and emoji pickers dim what is behind them,
    --  same as the launcher.
    match = { namespace = "^mono-(picker|emoji|session)$" },

    dim_around = true,

    --  Pinned to fade while `layers` slides.
    --
    --  This surface is anchored to all four edges - it IS the dim. Slide
    --  it and the darkening travels off the screen with it, which is the
    --  behaviour you already rejected once on polkit. Delete this line
    --  to see it.
    animation = "fade",
})

hl.layer_rule({
    name  = "polkit",
    match = { namespace = "^mono-polkit$" },

    --  Dimmed by the compositor rather than by a rectangle inside the
    --  surface, so the darkening stays put when the dialog moves.
    dim_around = true,

    --  Pinned to fade while `layers` slides.
    --
    --  This surface is anchored to all four edges - it IS the dim. Slide
    --  it and the darkening travels off the screen with it, which is the
    --  behaviour you already rejected once on polkit. Delete this line
    --  to see it.
    animation = "fade",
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

    --  Unlike the popups, the centre is one surface that is created when
    --  you open it and destroyed when you close it - so the compositor
    --  animates the whole panel, which is exactly what is wanted here.
    animation  = "slide right",
})

hl.layer_rule({
    name  = "notifications",
    match = { namespace = "^mono-notifications$" },

    --  0 = below the lockscreen. Notifications must not leak while locked.
    above_lock = 0,
    no_anim    = false,

    --  Slide rather than the global fade for layers. Direction is taken
    --  from the edge the surface is anchored to, which is bottom right,
    --  so it enters from the corner rather than appearing in place.
    --
    --  One rule per namespace on purpose: a second hl.layer_rule matching
    --  the same namespace raises the question of which wins, and the
    --  answer is not worth depending on.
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

--  (The second copy of float-utils lived here and has been merged into the
--  single rule further up, and the loose float-file-operations title rule
--  has been folded into float-dialogs. Two rules sharing one name meant the
--  first was silently dead, and the loose title match floated real windows.)