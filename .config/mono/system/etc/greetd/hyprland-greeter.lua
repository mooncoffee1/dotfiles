--  mono :: Hyprland config for the greetd greeter
--
--  Minimal compositor for the login screen. When the greeter quits (after
--  it has told greetd which session to start), Hyprland exits too, which is
--  what lets greetd move on and start your session.

hl.config({
    general = {
        gaps_in     = 0,
        gaps_out    = 0,
        border_size = 0,
    },

    decoration = {
        rounding = 0,
        blur   = { enabled = false },
        shadow = { enabled = false },
    },

    animations = {
        enabled = false,
    },

    misc = {
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
        force_default_wallpaper  = 0,
        background_color         = "rgb(000000)",
    },

    input = {
        kb_layout          = "us",
        numlock_by_default = true,
    },

    cursor = {
        --  No pointer on the login screen at all. The greeter is driven
        --  entirely from the keyboard, so there is nothing to aim at.
        invisible = true,
    },

    ecosystem = {
        no_update_news  = true,
        no_donation_nag = true,
    },
})

hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})

--  Run the greeter, then exit the compositor when it is done.
hl.on("hyprland.start", function()
    hl.exec_cmd([[sh -c 'qs -p /etc/greetd/mono-greeter; hyprctl dispatch "hl.dsp.exit()"']])
end)

--  Escape hatch if the greeter ever wedges: drops back to greetd, which
--  starts a fresh greeter.
hl.bind("CTRL + ALT + Delete", hl.dsp.exit())
