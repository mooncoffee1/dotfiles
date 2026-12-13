pragma Singleton

// mono :: notification audio
// A single short-lived PipeWire player; no idle process, no polling.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "NotificationSoundPolicy.js" as Policy
import qs.config

Singleton {
    id: root

    // Session controls; Config.qml sets the defaults for a new shell.
    property bool enabled: Config.notifSoundsEnabled
    property int volume: Config.notifSoundVolume
    property bool inhibited: false
    readonly property bool playing: player.running
    property double lastPlayed: 0

    onInhibitedChanged: if (root.inhibited) root.stop()
    onEnabledChanged: if (!root.enabled) root.stop()
    onVolumeChanged: if (root.volume <= 0) root.stop()

    function setVolume(value: int): void {
        root.volume = Math.max(0, Math.min(100, value));
    }

    function stop(): void {
        if (player.running) player.running = false;
    }

    function play(path: string, preview: bool): bool {
        if (root.inhibited || !root.enabled || root.volume <= 0 || player.running)
            return false;
        // A path from the user's config only. No shell or string eval.
        if (!path.startsWith("/")) return false;
        const now = Date.now();
        if (!preview && now - root.lastPlayed < Math.max(0, Config.notifSoundCooldown))
            return false;
        root.lastPlayed = now;
        player.command = ["pw-play", "--volume=" + (Math.min(100, root.volume) / 100).toFixed(2),
            "--properties={\"node.name\":\"mono-notification\",\"media.role\":\"Notification\",\"application.name\":\"MONO Notifications\"}",
            path];
        player.running = true;
        return true;
    }

    function preview(critical: bool): bool {
        return root.play(critical ? Config.notifCriticalSound : Config.notifSound, true);
    }

    function notification(n): void {
        const path = Policy.soundFor(n, {
            apps: Config.notifSoundApps,
            silentApps: Config.notifSilentApps,
            overrideSuppressApps: Config.notifOverrideSuppressApps,
            appSounds: Config.notifAppSounds,
            critical: n.urgency === NotificationUrgency.Critical,
            normalSound: Config.notifSound,
            criticalSound: Config.notifCriticalSound
        });
        if (Config.notifSoundDebug)
            console.log("[mono/sound] app=" + n.appName + " desktop=" + n.desktopEntry
                + " suppress=" + String((n.hints ?? {})["suppress-sound"])
                + " selected=" + (path || "silent"));
        if (path !== "") root.play(path, false);
    }

    Process {
        id: player
        environment: ({ "LC_NUMERIC": "C" })
        onExited: (code, status) => {
            if (code !== 0 && !root.inhibited && root.enabled && root.volume > 0)
                console.warn("[mono/sound] pw-play exited: " + code);
        }
    }
}
