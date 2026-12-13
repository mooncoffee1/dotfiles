--  mono :: default applications + helper commands
--
--  install.sh fills `apps` in with whatever it found on your system.
--  Change them freely; binds.lua and rules.lua refer back to this table.

local M = {}

M.apps = require("settings")

--  Commands used by keybinds. `qs` is Quickshell; `-c mono` selects this
--  shell. Keybinds run through /bin/sh, so the mono-* scripts are called by
--  full path: a session started from a TTY may not have ~/.local/bin on
--  PATH yet. Change `bin` if you keep them somewhere else.
local bin = '"$HOME"/.local/bin/'

M.cmd = {
    launcher     = "qs -c mono ipc call launcher toggle",
    lock         = "qs -c mono ipc call lock lock",
    session_menu = "qs -c mono ipc call session menu",
    clipboard    = "qs -c mono ipc call clipboard toggle",
    emoji        = "qs -c mono ipc call emoji toggle",
    notif_centre = "qs -c mono ipc call notifications toggle",
    cheatsheet   = "qs -c mono ipc call cheatsheet toggle",
    dots         = "qs -c mono ipc call dots toggle",
    dnd          = "qs -c mono ipc call notifications dnd",
    animations   = "qs -c mono ipc call animations toggle",
    night_light  = "qs -c mono ipc call nightlight toggle",
    bri_up     = bin .. "mono-bri up",
    bri_down   = bin .. "mono-bri down",
    kbd_up     = bin .. "mono-bri kbd-up",
    kbd_down   = bin .. "mono-bri kbd-down",

    vol_up   = "wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+",
    vol_down = "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-",
    vol_mute = "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle",
    mic_mute = "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle",

    --  Through the shell, so Config decides the freeze and the action in
    --  one place rather than the keybind carrying its own copy.
    shot_region = "qs -c mono ipc call screenshot region",
    shot_screen = "qs -c mono ipc call screenshot screen",
}

return M
