--  mono :: default applications + helper commands
--
--  install.sh fills `apps` in with whatever it found on your system.
--  Change them freely; binds.lua and rules.lua refer back to this table.

local M = {}

M.apps = require("settings")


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
    power_mode   = "qs -c mono ipc call power cycle",
    bri_up     = bin .. "mono-bri up",
    bri_down   = bin .. "mono-bri down",
    kbd_up     = bin .. "mono-bri kbd-up",
    kbd_down   = bin .. "mono-bri kbd-down",
    hz_toggle  = bin .. "mono-hz toggle",

    vol_up   = "wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+",
    vol_down = "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-",
    vol_mute = "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle",
    mic_mute = "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle",

    shot_region = bin .. "mono-shot region",
    shot_screen = bin .. "mono-shot screen",

    config_folder = "code ~/.config/hypr/"
}

return M
