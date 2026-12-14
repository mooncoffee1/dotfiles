--  mono :: autostart
--
--  The heavy lifting lives in ~/.config/hypr/bin/mono-session so that it can do
--  proper fallbacks (polkit agent, portal environment, optional helpers).
--  Edit that script to add or remove things that start with the session.

--  Called by full path: Hyprland runs this through /bin/sh, and a session
--  started from a TTY may not have ~/.local/bin on PATH yet.
local settings = require("settings")

hl.on("hyprland.start", function()
    hl.exec_cmd('"$HOME"/.config/hypr/bin/mono-session')
    if settings.start_hypridle then
        hl.exec_cmd("pgrep -u $(id -u) -x hypridle >/dev/null || hypridle")
    end
    hl.exec_cmd("Telegram -startintray")
    hl.exec_cmd("hyprctl setcursor Notwaita-White 24")
    hl.exec_cmd("wl-clip-persist --clipboard regular")
end)

--  Workspace 1 is always there, so the bar has something to show at login.
hl.workspace_rule({
    workspace  = "1",
    persistent = true,
})
