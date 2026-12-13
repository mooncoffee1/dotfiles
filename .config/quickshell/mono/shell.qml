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
//    brightness    refresh | up | down | set <0-100> | get
//    audio         volumeUp | volumeDown | mute | micMute | get
//    nightlight    toggle | get
//    caffeine      toggle | get
//    animations    toggle | on | off | get
//    power         cycle | previous | get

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
import qs.modules.battery
import qs.modules.cheatsheet
import qs.modules.dots
import qs.modules.pickers
import qs.modules.screenshot
import qs.modules.session
import qs.modules.settings

ShellRoot {
    id: shell

    //  mono-polkit-loader
    //
    //  Opt-out, not opt-in. This used to require MONO_NATIVE_POLKIT=1,
    //  which only mono-session set - and set for itself, not for the
    //  session - so the agent existed at login and silently vanished from
    //  every shell restarted by hand. An authentication agent that is
    //  missing until you notice is worse than one you have to turn off.
    //
    //  Set MONO_NATIVE_POLKIT=0 to use a different agent instead.
    LazyLoader {
        id: monoPolkitLoader
        source: Qt.resolvedUrl("modules/polkit/PolkitDialog.qml")
        active: Quickshell.env("MONO_NATIVE_POLKIT") !== "0"
    }
    Binding {
        target: monoPolkitLoader.item
        property: "sessionLocked"
        value: session.locked
        when: monoPolkitLoader.active && monoPolkitLoader.item !== null
    }


    Bars {
        centre: notifCentre
        settings: settingsPanel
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

    RegionSelect {
        id: screenshot
    }

    SessionMenu {
        id: sessionMenu

        onLockRequested: session.activate()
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

    SettingsWindow {
        id: settingsPanel
    }

    BatteryAlerts {}

    //  The recorder has no picker of its own, and should not grow one:
    //  reusing the screenshot selector means one set of keys, one look,
    //  and one place where that behaviour lives.
    Connections {
        target: Recorder

        function onRegionRequested() {
            if (shell.overlayFree("screenshot"))
                screenshot.startRecording();
        }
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
        { "name": "settings", "item": settingsPanel, "prop": "isOpen" },
        { "name": "screenshot", "item": screenshot, "prop": "active" }
    ]

    //  The two right-edge panels. They occupy the same place, so asking
    //  for one while the other is up swaps them rather than being
    //  refused - which is what the registry does for everything else,
    //  and is right for everything else, because nothing else is a
    //  drop-in replacement for the thing already on screen.
    function showPanel(name: string): void {
        if (name === "settings") {
            notifCentre.close();
            if (shell.overlayFree("settings"))
                settingsPanel.open();
        } else {
            settingsPanel.close();
            if (shell.overlayFree("notifications"))
                notifCentre.open();
        }
    }

    Connections {
        target: Panel

        function onRequested(page) {
            if (page !== "" && settingsPanel.has(page))
                settingsPanel.page = page;
            shell.showPanel("settings");
        }

        function onNotificationsRequested() {
            if (notifCentre.isOpen)
                notifCentre.close();
            else
                shell.showPanel("notifications");
        }
    }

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
    //
    //  Refusals are logged. This gate guards all eight overlays, so one
    //  flag left set anywhere refuses every one of them - and when it did
    //  that silently, the only symptom was keybinds that "stopped working"
    //  with nothing in the log and no way back but restarting the shell.
    function overlayFree(name: string): bool {
        //  `secure`, not `locked`: a lock request the compositor refused
        //  protects nothing, so refusing the launcher for it only strands
        //  the session. A real lock sets secure and still blocks these.
        if (session.secure) {
            console.warn("overlay refused:", name, "- the session is locked");
            return false;
        }
        const owner = shell.overlayOwner();
        if (owner !== "" && owner !== name) {
            //  Close it and carry on rather than refuse. Refusing meant
            //  one flag left set anywhere locked out every overlay in
            //  the shell, with nothing on screen saying so and no way
            //  back but a restart - which happened.
            console.log("overlay replaced:", owner, "->", name);
            shell.closeOverlay(owner);
        }
        return true;
    }

    //  Closes whichever one is holding the slot, by whatever means it
    //  offers. RegionSelect calls its exit `cancel`; the rest `close`.
    function closeOverlay(name: string): void {
        for (let i = 0; i < shell.overlays.length; i++) {
            const o = shell.overlays[i];
            if (o.name !== name || !o.item)
                continue;
            if (typeof o.item.close === "function")
                o.item.close();
            else if (typeof o.item.cancel === "function")
                o.item.cancel();
            else
                o.item[o.prop] = false;
            return;
        }
    }

    //  ---- escape hatch --------------------------------------------------
    //  `qs -c mono ipc call overlays owner` says who holds the slot, and
    //  `free` releases it, so a stuck flag is a question and a command
    //  rather than a restart.
    IpcHandler {
        target: "overlays"

        function owner(): string {
            if (session.secure)
                return "locked";
            if (session.locked)
                return "ghost-lock (requested but never confirmed)";
            const o = shell.overlayOwner();
            return o === "" ? "none" : o;
        }

        //  Deliberately cannot touch the session lock. A real lock must
        //  never be clearable by anything able to reach this socket.
        function free(): string {
            for (let i = 0; i < shell.overlays.length; i++) {
                const o = shell.overlays[i];
                if (!o.item || !o.item[o.prop])
                    continue;
                if (typeof o.item.close === "function")
                    o.item.close();
                else if (typeof o.item.cancel === "function")
                    o.item.cancel();
                else
                    o.item[o.prop] = false;
            }
            if (session.secure)
                return "the session is locked; that is not cleared from here";
            const left = shell.overlayOwner();
            return left === "" ? "cleared" : "still held by " + left;
        }
    }

    //  ---- the plug sound ------------------------------------------------
    //  The profile does NOT follow the power source: it is whatever you set
    //  it to, until you set it to something else. All that is left here is
    //  working out whether a change in power source is real, so the sound
    //  fires on a transition and not at login.
    property bool powerAutoArmed: false
    //  Deliberately not bound to Battery: this is the last state we acted
    //  on, which is a different thing from the state right now.
    property bool lastOnBattery: false

    //  Reached only from the transition handler, which is itself gated on
    //  powerAutoArmed - so plugging in makes a sound and logging in does
    //  not. Muted under Do Not Disturb, like every other event sound.
    function playPowerSound(): void {
        const path = Battery.onBattery ? Config.acUnplugSound : Config.acPlugSound;
        if (path === "")
            return;
        if (Config.dndMutesEventSounds && Notifs.dnd)
            return;
        Quickshell.execDetached(["paplay", path]);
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
            shell.playPowerSound();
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
            if (notifCentre.isOpen)
                notifCentre.close();
            else
                shell.showPanel("notifications");
        }

        function open(): void {
            shell.showPanel("notifications");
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

        //  mono-freeze calls this once every output is held.
        function armed(): void {
            if (shell.overlayFree("screenshot"))
                screenshot.armed();
        }
    }

    IpcHandler {
        target: "settings"

        function open(): void {
            shell.showPanel("settings");
        }

        function close(): void {
            settingsPanel.close();
        }

        function toggle(): void {
            if (settingsPanel.isOpen)
                settingsPanel.close();
            else
                shell.showPanel("settings");
        }

        //  Opens on whatever page you were last on.
        function show(): void {
            settingsPanel.open();
        }

        //  `qs -c mono ipc call settings page audio` jumps straight in.
        function page(name: string): string {
            if (!settingsPanel.has(name))
                return "no such page: " + name;
            settingsPanel.page = name;
            shell.showPanel("settings");
            return name;
        }
    }

    IpcHandler {
        target: "recording"

        function toggle(): void {
            Recorder.toggle();
        }

        function region(): void {
            Recorder.startRegion();
        }

        function stop(): void {
            Recorder.stop();
        }

        function state(): string {
            return Recorder.recording ? Recorder.elapsed : "idle";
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
            Brightness.add(Config.brightnessStep);
        }

        function down(): void {
            Brightness.add(-Config.brightnessStep);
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
            osd.popup("keyboard backlight", Math.max(0, Math.min(100, percent)) / 100, true);
        }
    }

    IpcHandler {
        target: "refreshRate"
        function display(hz: int): void {
            osd.popup(hz + " hz", 0, false);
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
        target: "animations"
        function toggle(): void { Animations.toggle(); }
        function on(): void { Animations.apply(true); }
        function off(): void { Animations.apply(false); }
        function get(): bool { return Animations.enabled; }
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
