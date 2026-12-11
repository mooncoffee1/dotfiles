//@ pragma UseQApplication

//  mono :: shell root
//
//  Start with:   qs -c mono
//  Reload with:  save any file in this folder - the shell watches itself
//
//  IPC targets, callable as `qs -c mono ipc call <target> <function>`:
//    launcher      toggle | open | close
//    lock          lock | isLocked
//    session       menu | close
//    notifications toggle | clear | dnd | count
//    screenshot    region | screen
//    clipboard     toggle
//    emoji         toggle
//    brightness    refresh | up | down | set <0-100> | get
//    audio         volumeUp | volumeDown | mute | micMute | get
//    theme         current

import QtQml
import Quickshell
import Quickshell.Io
import qs.config
import qs.services
import qs.modules.bar
import qs.modules.launcher
import qs.modules.lock
import qs.modules.notifications
import qs.modules.osd
import qs.modules.pickers
import qs.modules.screenshot
import qs.modules.session

ShellRoot {
    id: shell

    Bars {
        centre: notifCentre
    }

    Notifications {}

    Osd { id: osd }

    NotificationCenter {
        id: notifCentre
    }

    Launcher {
        id: launcher
    }

    Lock {
        id: session
    }

    WindowSwitcher { id: windowSwitcher; allowed: !session.locked }

    SessionMenu {
        id: sessionMenu

        onLockRequested: session.activate()
    }

    RegionSelect {
        id: screenshot
    }

    ClipboardPicker {
        id: clipboard
    }

    ColorPicker { id: colorPicker; allowed: !session.locked }

    EmojiPicker {
        id: emoji
    }


    //  Do Not Disturb also silences alert sounds, the way a desktop
    //  environment would.
    Connections {
        target: Notifs

        function onDndChanged() {
            Audio.suppressEventSounds = Config.dndMutesEventSounds && Notifs.dnd;
        }
    }

    IpcHandler {
        target: "windowswitcher"
        function next(): void { windowSwitcher.cycle(false); }
        function previous(): void { windowSwitcher.cycle(true); }
        function accept(): void { windowSwitcher.accept(); }
        function cancel(): void { windowSwitcher.cancel(); }
    }

    IpcHandler {
        target: "nightlight"
        function toggle(): void { if (!session.locked) NightLight.toggle(); }
        function get(): bool { return NightLight.active; }
    }

    IpcHandler {
        target: "launcher"

        function toggle(): void {
            launcher.toggle();
        }

        function open(): void {
            launcher.openLauncher();
        }

        function close(): void {
            launcher.closeLauncher();
        }
    }

    IpcHandler {
        target: "lock"

        function lock(): void {
            session.activate();
        }

        function isLocked(): bool {
            return session.locked;
        }
    }

    IpcHandler {
        target: "session"

        function menu(): void {
            sessionMenu.toggle();
        }

        function close(): void {
            sessionMenu.close();
        }
    }

    IpcHandler {
        target: "notifications"

        function toggle(): void {
            notifCentre.toggle();
        }

        function open(): void {
            notifCentre.open();
        }

        function clear(): void {
            Notifs.dismissAll();
            Notifs.clearHistory();
        }

        function dnd(): void {
            Notifs.toggleDnd();
        }

        function count(): int {
            return Notifs.count;
        }
    }

    IpcHandler {
        target: "screenshot"

        function region(): void {
            screenshot.start();
        }

        function screen(): void {
            screenshot.shootFullScreen();
        }
    }

    IpcHandler {
        target: "clipboard"

        function toggle(): void {
            clipboard.toggle();
        }
    }

    IpcHandler {
        target: "colorpicker"
        function toggle(): void { if (!session.locked) colorPicker.toggle(); }
    }

    IpcHandler {
        target: "emoji"

        function toggle(): void {
            emoji.toggle();
        }
    }


    IpcHandler {
        target: "brightness"

        function refresh(): void {
            Brightness.refresh();
        }

        function up(): void {
            Brightness.add(5);
        }

        function down(): void {
            Brightness.add(-5);
        }

        function set(value: int): void {
            Brightness.set(value);
        }

        function get(): int {
            return Brightness.percent;
        }
    }

    IpcHandler {
        target: "keyboardBacklight"
        function display(percent: int): void {
            osd.popup("KEYBOARD BACKLIGHT", Math.max(0, Math.min(100, percent)) / 100, true);
        }
    }

    IpcHandler {
        target: "refreshRate"
        function display(hz: int): void {
            osd.popup(hz + " HZ", 0, false);
        }
    }

    IpcHandler {
        target: "audio"

        function volumeUp(): void {
            Audio.addVolume(0.05);
        }

        function volumeDown(): void {
            Audio.addVolume(-0.05);
        }

        function mute(): void {
            Audio.toggleMute();
        }

        function micMute(): void {
            Audio.toggleMicMute();
        }

        function get(): int {
            return Audio.percent;
        }
    }

    Connections {
        target: session
        function onLockedChanged() { if (session.locked) Caffeine.active = false; }
    }

    IpcHandler {
        target: "caffeine"
        function toggle(): void { Caffeine.toggle(); }
        function get(): bool { return Caffeine.active; }
    }

    IpcHandler {
        target: "power"
        function cycle(): void { Profiles.cycle(false); }
        function previous(): void { Profiles.cycle(true); }
        function get(): string { return Profiles.label; }
    }

    IpcHandler {
        target: "theme"

        function current(): string {
            return Theme.name;
        }
    }
}
