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
//    cheatsheet    toggle | close
//    dots          toggle | close
//    peek          on | off | state
//    brightness    refresh | up | down | set <0-100> | get
//    audio         volumeUp | volumeDown | mute | micMute | get
//    nightlight    toggle | get
//    caffeine      toggle | get
//    power         cycle | previous | get

import QtQml
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.config
import qs.services
import qs.modules.bar
import qs.modules.launcher
import qs.modules.lock
import qs.modules.notifications
import qs.modules.osd
import qs.modules.battery
import qs.modules.cheatsheet
import qs.modules.dots
import qs.modules.pickers
import qs.modules.screenshot
import qs.modules.session

ShellRoot {
    id: shell

    // mono-polkit-loader — only active when enabled by mono-session.
    LazyLoader {
        id: monoPolkitLoader
        source: Qt.resolvedUrl("modules/polkit/PolkitDialog.qml")
        active: Quickshell.env("MONO_NATIVE_POLKIT") === "1"
    }
    Binding {
        target: monoPolkitLoader.item
        property: "sessionLocked"
        value: session.locked
        when: monoPolkitLoader.active && monoPolkitLoader.item !== null
    }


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

    EmojiPicker {
        id: emoji
    }

    Cheatsheet {
        id: cheatsheet
    }

    DotsManager {
        id: dots
    }

    BatteryAlerts {}

    //  ---- peek --------------------------------------------------------
    //  Held-key preview of what is on each workspace. A GlobalShortcut
    //  rather than an exec bind: the shell is handed press and release
    //  over the Wayland protocol, so holding SUPER costs nothing. An exec
    //  bind would launch a process every time you touched the key.
    //
    //  Registered here, once. The bar exists per monitor and the protocol
    //  rejects duplicate appid+name pairs.
    GlobalShortcut {
        appid: "mono"
        name: "peek"
        description: "Preview workspace contents while held"

        //  Armed on press, fired only if the key is still down after the
        //  delay. A chord like SUPER+SHIFT+F23 puts Super down and takes
        //  it up again in a few milliseconds, so it never arms.
        onPressed: peekDelay.restart()
        onReleased: {
            peekDelay.stop();
            Peek.active = false;
        }
    }

    Timer {
        id: peekDelay

        interval: Config.workspacePeekDelayMs

        onTriggered: Peek.active = true
    }

    //  ---- one overlay at a time -----------------------------------------
    //  Every one of these takes exclusive keyboard focus. Two open at once
    //  means the top one is eating keys meant for the bottom one, and the
    //  bottom one can only be dismissed by guessing which it is - so a
    //  second one is refused until the first closes, by Escape, by Enter,
    //  or by picking something. Closing is never refused.
    //
    //  RegionSelect calls its flag `active`; the rest use `isOpen`.
    readonly property var overlays: [
        { "name": "launcher", "item": launcher, "prop": "isOpen" },
        { "name": "clipboard", "item": clipboard, "prop": "isOpen" },
        { "name": "emoji", "item": emoji, "prop": "isOpen" },
        { "name": "cheatsheet", "item": cheatsheet, "prop": "isOpen" },
        { "name": "dots", "item": dots, "prop": "isOpen" },
        { "name": "session", "item": sessionMenu, "prop": "isOpen" },
        { "name": "notifications", "item": notifCentre, "prop": "isOpen" },
        { "name": "screenshot", "item": screenshot, "prop": "active" }
    ]

    //  Name of whichever overlay currently holds the keyboard, or "".
    function overlayOwner(): string {
        for (let i = 0; i < shell.overlays.length; i++) {
            const o = shell.overlays[i];
            if (o.item && o.item[o.prop])
                return o.name;
        }
        return "";
    }

    //  Whether `name` may open or toggle right now. Its own name passes, so
    //  a toggle still closes what it opened.
    function overlayFree(name: string): bool {
        if (session.locked)
            return false;
        const owner = shell.overlayOwner();
        return owner === "" || owner === name;
    }

    //  ---- power profile follows the power source ------------------------
    //  On a real transition only. Logging in, reloading the shell, and the
    //  profile daemon answering late are none of them transitions, so the
    //  profile you picked by hand is left exactly as you left it until you
    //  actually plug in or unplug.
    property bool powerAutoArmed: false
    //  Deliberately not bound to Battery: this is the last state we acted
    //  on, which is a different thing from the state right now.
    property bool lastOnBattery: false

    function applyPowerProfile(): void {
        if (!Config.powerProfileAuto || !Profiles.available)
            return;
        Profiles.setNamed(shell.lastOnBattery ? Config.powerProfileOnBattery : Config.powerProfileOnAc);
    }

    //  UPower is probed asynchronously, so onBattery can read false and
    //  then correct itself a moment later. Those first seconds are startup
    //  noise, not you unplugging the laptop: watch, record, change nothing.
    Timer {
        interval: Config.powerProfileArmMs
        running: true
        onTriggered: {
            shell.lastOnBattery = Battery.onBattery;
            shell.powerAutoArmed = true;
        }
    }

    Connections {
        target: Battery

        function onOnBatteryChanged() {
            if (!shell.powerAutoArmed) {
                shell.lastOnBattery = Battery.onBattery;
                return;
            }
            if (Battery.onBattery === shell.lastOnBattery)
                return;
            shell.lastOnBattery = Battery.onBattery;
            shell.applyPowerProfile();
        }
    }


    //  Do Not Disturb also silences alert sounds, the way a desktop
    //  environment would. Declarative, so it is correct at startup and
    //  after a live reload, not only when dnd is toggled.
    Binding {
        target: Audio
        property: "suppressEventSounds"
        value: Config.dndMutesEventSounds && Notifs.dnd
    }

    IpcHandler {
        target: "nightlight"
        function toggle(): void { if (!session.locked) NightLight.toggle(); }
        function get(): bool { return NightLight.active; }
    }

    IpcHandler {
        target: "launcher"

        function toggle(): void {
            if (shell.overlayFree("launcher"))
                launcher.toggle();
        }

        function open(): void {
            if (shell.overlayFree("launcher"))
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
            if (shell.overlayFree("session"))
                sessionMenu.toggle();
        }

        function close(): void {
            sessionMenu.close();
        }
    }

    IpcHandler {
        target: "notifications"

        function toggle(): void {
            if (shell.overlayFree("notifications"))
                notifCentre.toggle();
        }

        function open(): void {
            if (shell.overlayFree("notifications"))
                notifCentre.open();
        }

        function clear(): void {
            Notifs.dismissAll();
            Notifs.clearHistory();
        }

        function dnd(): void {
            Notifs.toggleDnd();
        }

        //  dnd() toggles, which is useless for scripting and for checking
        //  what state you are actually in. These three are unambiguous.
        function dndState(): bool {
            return Notifs.dnd;
        }

        function dndOn(): void {
            Notifs.dnd = true;
        }

        function dndOff(): void {
            Notifs.dnd = false;
        }

        function count(): int {
            return Notifs.count;
        }
    }

    IpcHandler {
        target: "screenshot"

        function region(): void {
            if (shell.overlayFree("screenshot"))
                screenshot.start();
        }

        function screen(): void {
            screenshot.shootFullScreen();
        }
    }

    IpcHandler {
        target: "clipboard"

        function toggle(): void {
            if (shell.overlayFree("clipboard"))
                clipboard.toggle();
        }
    }

    IpcHandler {
        target: "emoji"

        function toggle(): void {
            if (shell.overlayFree("emoji"))
                emoji.toggle();
        }
    }

    IpcHandler {
        target: "cheatsheet"

        function toggle(): void {
            if (shell.overlayFree("cheatsheet"))
                cheatsheet.toggle();
        }
        function close(): void {
            cheatsheet.close();
        }
    }

    //  A fallback trigger for the peek preview, in case the `global`
    //  dispatcher is not available in your Hyprland's Lua API. The
    //  GlobalShortcut above is the cheap path; this one costs a process
    //  launch per keypress, so it is not the default.
    IpcHandler {
        target: "peek"

        function on(): void { Peek.active = true; }
        function off(): void { Peek.active = false; }
        function state(): bool { return Peek.active; }
    }

    IpcHandler {
        target: "dots"

        function toggle(): void {
            if (shell.overlayFree("dots"))
                dots.toggle();
        }
        function close(): void {
            dots.close();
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

        //  Diagnostics for Do Not Disturb muting: is suppression active at
        //  all, and how many alert streams can the shell currently see.
        function suppressing(): bool {
            return Audio.suppressEventSounds;
        }

        function eventStreams(): int {
            return Audio.eventNodes.length;
        }

        function mutedStreams(): int {
            return Audio.mutedNodes.length;
        }
    }

    Connections {
        target: session
        function onLockedChanged() {
            if (!session.locked)
                return;
            Caffeine.active = false;
            //  Nothing with exclusive keyboard focus may outlive the lock.
            cheatsheet.close();
            dots.close();
        }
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
}
