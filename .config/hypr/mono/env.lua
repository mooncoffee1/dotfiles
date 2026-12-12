--  mono :: environment variables
--
--  These only apply inside the Hyprland session, so your Plasma session
--  is unaffected by anything here.

--  Cursor
--  The shell only loads its polkit agent when this is set - see the
--  LazyLoader in shell.qml. mono-session set it, which meant the agent
--  existed at login and vanished on any hand-restarted shell, because a
--  terminal does not inherit what mono-session exported to itself.
--
--  Setting it here puts it in the session environment instead, so anything
--  Hyprland spawns gets it: mono-session, and the terminal you restart the
--  shell from.
hl.env("MONO_NATIVE_POLKIT", "1")

hl.env("XCURSOR_THEME", "Notwaita-White")
hl.env("XCURSOR_SIZE", "24")

--  Desktop identity. The `true` publishes the variable to the D-Bus
--  activation environment too, which xdg-desktop-portal needs.
hl.env("XDG_CURRENT_DESKTOP", "Hyprland", true)
hl.env("XDG_SESSION_TYPE", "wayland", true)
hl.env("XDG_SESSION_DESKTOP", "Hyprland", true)

--  Toolkits: prefer Wayland, fall back to X11 where a toolkit needs it
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("QT_AUTO_SCREEN_SCALE_FACTOR", "1")
hl.env("GDK_BACKEND", "wayland,x11")
hl.env("SDL_VIDEODRIVER", "wayland")
hl.env("CLUTTER_BACKEND", "wayland")
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
hl.env("_JAVA_AWT_WM_NONREPARENTING", "1")

--  Qt theming. Plasma is still installed, so its platform theme is available
--  and will reuse the Qt settings you already have. Comment this out if Qt
--  apps misbehave outside a full Plasma session.
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
