--  mono :: Hyprland config
--  Hyprland 0.57+ (Lua config API). Entry point: ~/.config/hypr/hyprland.lua
--
--  Everything is split into ~/.config/hypr/mono/*.lua and pulled in below.
--  Edit settings.lua for everyday changes; mono/binds.lua for keybindings.
--  Reload with: hyprctl reload

require("mono.apps")      -- which terminal / browser / file manager to use
require("mono.env")       -- environment variables
require("mono.look")      -- colours, borders, gaps, animations
require("mono.input")     -- keyboard, touchpad, gestures
require("mono.rules")     -- window + layer rules
require("mono.binds")     -- keybindings
require("mono.autostart") -- what starts with the session
