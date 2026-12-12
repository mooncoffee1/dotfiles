--  mono :: keybindings
--
--  SUPER is the main modifier throughout.
--  `hyprctl binds` lists everything that is currently active.

local M     = require("mono.apps")
local apps  = M.apps
local cmd   = M.cmd

local mod   = apps.modifier
local shift = mod .. " + SHIFT"
local ctrl  = mod .. " + CTRL"
local alt   = mod .. " + ALT"

----------------------------------------------------------------------- apps --

hl.bind(mod .. " + Return", hl.dsp.exec_cmd(apps.terminal),     { description = "Terminal" })
hl.bind(mod .. " + F",      hl.dsp.exec_cmd(apps.browser),      { description = "Browser" })
hl.bind(mod .. " + D",      hl.dsp.exec_cmd(apps.file_manager), { description = "Files" })
hl.bind(mod .. " + E",      hl.dsp.exec_cmd(cmd.launcher),      { description = "Launcher" })

--------------------------------------------------------------------- window --

hl.bind(mod .. " + Q", hl.dsp.window.close(),                     { description = "Close window" })
hl.bind(mod .. " + Z", hl.dsp.window.float({ action = "toggle" }), { description = "Toggle floating" })
hl.bind(mod .. " + X", hl.dsp.window.fullscreen(),                { description = "Fullscreen" })
hl.bind(mod .. " + M", hl.dsp.window.fullscreen({ mode = "maximized" }), { description = "Maximize" })
hl.bind(mod .. " + P", hl.dsp.window.pseudo(),                    { description = "Pseudotile" })
hl.bind(mod .. " + O", hl.dsp.layout("togglesplit"),              { description = "Toggle split" })
hl.bind(mod .. " + Tab", hl.dsp.window.cycle_next(),              { description = "Cycle windows" })


--  Alt+Tab: plain Hyprland behaviour, no popup.
--  "last focused window" is the classic two-window flip-flop.
hl.bind("ALT + Tab", hl.dsp.focus({ last = true }), { description = "Last focused window" })

--  If you would rather walk through every window instead of flipping
--  between the last two, swap the line above for these two:
--    hl.bind("ALT + Tab", hl.dsp.window.cycle_next(), { description = "Next window" })
--    hl.bind("ALT + Tab", hl.dsp.window.alter_zorder({ mode = "top" }))
--  SUPER + Tab already cycles, so you have both either way.

hl.bind("XF86Launch1", hl.dsp.exec_cmd("qs -c mono ipc call power cycle"), { description = "Cycle power profile" })

hl.bind(mod .. " + T", hl.dsp.window.pin(),                       { description = "Pin window" })

--  Focus
hl.bind(mod .. " + H",     hl.dsp.focus({ direction = "left" }),  { description = "Focus left (or arrows)" })
--hl.bind(mod .. " + L",     hl.dsp.focus({ direction = "right" }))
hl.bind(mod .. " + K",     hl.dsp.focus({ direction = "up" }),    { description = "Focus up" })
hl.bind(mod .. " + J",     hl.dsp.focus({ direction = "down" }),  { description = "Focus down" })
hl.bind(mod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mod .. " + right", hl.dsp.focus({ direction = "right" }), { description = "Focus right (SUPER+L is unbound)" })
hl.bind(mod .. " + up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mod .. " + down",  hl.dsp.focus({ direction = "down" }))

--  Move window inside the layout
hl.bind(shift .. " + H",     hl.dsp.window.move({ direction = "left" }),  { description = "Move window left (or arrows)" })
hl.bind(shift .. " + L",     hl.dsp.window.move({ direction = "right" }), { description = "Move window right" })
hl.bind(shift .. " + K",     hl.dsp.window.move({ direction = "up" }),    { description = "Move window up" })
hl.bind(shift .. " + J",     hl.dsp.window.move({ direction = "down" }),  { description = "Move window down" })
hl.bind(shift .. " + left",  hl.dsp.window.move({ direction = "left" }))
hl.bind(shift .. " + right", hl.dsp.window.move({ direction = "right" }))
hl.bind(shift .. " + up",    hl.dsp.window.move({ direction = "up" }))
hl.bind(shift .. " + down",  hl.dsp.window.move({ direction = "down" }))

--  Resize
local step = 40
hl.bind(ctrl .. " + H",     hl.dsp.window.resize({ x = -step, y = 0,     relative = true }), { repeating = true, description = "Shrink width (or arrows)" })
hl.bind(ctrl .. " + L",     hl.dsp.window.resize({ x = step,  y = 0,     relative = true }), { repeating = true, description = "Grow width" })
hl.bind(ctrl .. " + K",     hl.dsp.window.resize({ x = 0,     y = -step, relative = true }), { repeating = true, description = "Shrink height" })
hl.bind(ctrl .. " + J",     hl.dsp.window.resize({ x = 0,     y = step,  relative = true }), { repeating = true, description = "Grow height" })
hl.bind(ctrl .. " + left",  hl.dsp.window.resize({ x = -step, y = 0,     relative = true }), { repeating = true })
hl.bind(ctrl .. " + right", hl.dsp.window.resize({ x = step,  y = 0,     relative = true }), { repeating = true })
hl.bind(ctrl .. " + up",    hl.dsp.window.resize({ x = 0,     y = -step, relative = true }), { repeating = true })
hl.bind(ctrl .. " + down",  hl.dsp.window.resize({ x = 0,     y = step,  relative = true }), { repeating = true })

--  Mouse: drag to move, right-drag to resize
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true, description = "Drag window" })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true, description = "Resize window by dragging" })
hl.bind(shift .. " + mouse:272", hl.dsp.window.resize(), { mouse = true, description = "Resize window by dragging" })

----------------------------------------------------------------- workspaces --

for i = 1, 10 do
    local key = i % 10 -- workspace 10 sits on the 0 key
    --  Only the first of each pair is described: ten near-identical rows
    --  would bury the rest of the sheet, and the cheat sheet hides what
    --  carries no description.
    hl.bind(mod .. " + " .. key,   hl.dsp.focus({ workspace = i }),
        { description = i == 1 and "Switch to workspace 1-9, 0" or nil })
    hl.bind(shift .. " + " .. key, hl.dsp.window.move({ workspace = i }),
        { description = i == 1 and "Move window to workspace 1-9, 0" or nil })
end

hl.bind(mod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }), { description = "Next workspace (scroll on the bar too)" })
hl.bind(mod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }), { description = "Previous workspace" })

-------------------------------------------------------------------- session --

hl.bind(mod .. " + Escape",  hl.dsp.exec_cmd(cmd.session_menu), { description = "Session menu" })
hl.bind(mod ..  " + L",      hl.dsp.exec_cmd(cmd.lock),         { description = "Lock now" })
hl.bind(shift .. " + E",     hl.dsp.exit(),                    { description = "Exit Hyprland" })
hl.bind(shift .. " + R",     hl.dsp.reload_config(),           { description = "Reload config" })

----------------------------------------------------------------- shell UI --

hl.bind(mod .. " + C",       hl.dsp.exec_cmd(cmd.clipboard),    { description = "Clipboard history" })
hl.bind(mod .. " + B",       hl.dsp.exec_cmd(cmd.emoji),        { description = "Emoji picker" })
hl.bind(mod .. " + N",       hl.dsp.exec_cmd(cmd.notif_centre), { description = "Notification centre" })

--  Every bind in this file, listed from the compositor itself.
hl.bind(mod .. " + Space",          hl.dsp.exec_cmd(cmd.cheatsheet),   { description = "Keybind cheat sheet" })
hl.bind(shift .. " + D",     hl.dsp.exec_cmd(cmd.dots),         { description = "Dotfiles manager" })

hl.bind(shift .. " + F23", hl.dsp.exec_cmd(cmd.launcher),  { description = "Launcher (AI key)" })

hl.bind(shift .. " + N",     hl.dsp.exec_cmd(cmd.dnd),          { description = "Do not disturb" })
hl.bind(shift .. " + A",     hl.dsp.exec_cmd(cmd.animations),   { description = "Animations on/off" })

---------------------------------------------------------------- screenshots --

hl.bind(mod .. "+ Print",   hl.dsp.exec_cmd(cmd.shot_screen), { description = "Screenshot: screen" })
hl.bind("Print",            hl.dsp.exec_cmd(cmd.shot_region), { description = "Screenshot: region" })
hl.bind(shift .. " + S",    hl.dsp.exec_cmd(cmd.shot_region), { description = "Screenshot: region" })

--------------------------------------------------------------- laptop keys --
--  `locked = true` keeps these working while the lockscreen is up.

hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd(cmd.vol_up),   { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd(cmd.vol_down), { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd(cmd.vol_mute), { locked = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd(cmd.mic_mute), { locked = true })

hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd(cmd.bri_up),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd(cmd.bri_down), { locked = true, repeating = true })

--  Keyboard backlight (ASUS Fn keys)
hl.bind("XF86KbdBrightnessUp",   hl.dsp.exec_cmd(cmd.kbd_up),   { locked = true, repeating = true })
hl.bind("XF86KbdBrightnessDown", hl.dsp.exec_cmd(cmd.kbd_down), { locked = true, repeating = true })

--  Media
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })

-- MONO V4: internal display refresh rate
hl.bind("F11", hl.dsp.exec_cmd('"$HOME"/.local/bin/mono-hz toggle'), { description = "Toggle 60/120 Hz" })

--  Night light had no key at all until now - only a click on the bar.
--  BRI turns orange while it is on, so this needs no OSD of its own.
hl.bind("F7",  hl.dsp.exec_cmd(cmd.night_light), { description = "Night light on/off" })

--  The power button, once logind has been told to let go of it. Without
--  the drop-in in .config/mono/system/etc/systemd/logind.conf.d/ this
--  bind never fires: logind grabs the key before the compositor sees it.
hl.bind("XF86PowerOff", hl.dsp.exec_cmd(cmd.session_menu), { description = "Session menu (power button)" })

-- MONO: keyboard colour picker
