--  mono :: input
--
--  Add a second keyboard layout like this:
--    kb_layout = "us,ro", kb_options = "grp:alt_shift_toggle"
--  The bar shows the active layout when more than one is configured.

local settings = require("settings")

hl.config({
    input = {
        kb_layout  = settings.keyboard_layout,
        kb_variant = "",
        kb_model   = "",
        kb_rules   = "",
        kb_options = (settings.keyboard_options or "") ~= ""
    and settings.keyboard_options .. ",fkeys:basic_13-24"
    or "fkeys:basic_13-24",

        follow_mouse = 1,
        sensitivity  = 0,

        accel_profile      = "flat",
        numlock_by_default = true,

        repeat_rate  = 40,
        repeat_delay = 300,

        touchpad = {
            natural_scroll       = settings.natural_scroll,
            disable_while_typing = true,
            clickfinger_behavior = true,
            tap_to_click         = true,
            tap_and_drag         = true,
            scroll_factor        = settings.touchpad_scroll,
        },
    },

    binds = {
        workspace_back_and_forth = true,
        allow_workspace_cycles   = true,
        movefocus_cycles_fullscreen = false,
    },
})

------------------------------------------------------------------- gestures --

--  Three fingers sideways switches workspace.
hl.gesture({
    fingers   = 3,
    direction = "horizontal",
    action    = "workspace",
})

--  Four fingers up toggles the scratchpad.
hl.gesture({
    fingers        = 4,
    direction      = "up",
    action         = "special",
    workspace_name = "scratch",
})
