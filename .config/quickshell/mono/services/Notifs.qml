
pragma Singleton

//  mono :: notifications
//
//  Central notification service.
//  Manages notification history, popup lifetime,
//  attention effects, sounds and Do Not Disturb.
//
//  DND:
//    - suppress notification popups
//    - suppress shell notification sounds
//    - stop currently playing shell notification sounds
//    - preserve notification history
//    - leave normal application audio untouched

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "NotificationTiming.js" as Timing
import qs.config

Singleton {
    id: root

    // ── Notifications ──────────────────────────────────

    readonly property var list: server.trackedNotifications
    readonly property int count: root.list?.values?.length ?? 0

    property bool dnd: false

    property var history: []
    property int unread: 0

    readonly property bool hasHistory: root.history.length > 0

    // ── Sound configuration ────────────────────────────

    property bool soundsEnabled: true

    property string defaultSound: "message-new-instant"

    // Prevent notification sound spam.
    property int soundCooldown: 500

    property double lastSoundTime: 0

    // Applications whose internal message sounds have
    // been disabled, allowing MONO to play a replacement.
    property var managedSoundApps: [
        "discord",
        "vesktop",
        "whatsapp"
    ]

    // Enable temporarily when debugging notification hints.
    property bool debugSounds: false

    // ── DND state ──────────────────────────────────────

    onDndChanged: {
        if (root.dnd) {
            root.stopSound();
            root.dismissAll();

            root.deadlines = ({});
            expiry.stop();
        }
    }

    onSoundsEnabledChanged: {
        if (!root.soundsEnabled)
            root.stopSound();
    }

    function toggleDnd(): void {
        root.dnd = !root.dnd;
    }

    function setDnd(enabled: bool): void {
        root.dnd = enabled;
    }

    // ── Notification sound player ──────────────────────

    Process {
        id: soundPlayer
        running: false
    }

    function stopSound(): void {
        if (soundPlayer.running)
            soundPlayer.running = false;
    }

    function isManagedApp(n): bool {
        const identity = (
            String(n.appName ?? "") + " " +
            String(n.desktopEntry ?? "")
        ).toLowerCase();

        return root.managedSoundApps.some(
            app => identity.includes(app.toLowerCase())
        );
    }

    function playNotificationSound(n): void {
        if (root.dnd || !root.soundsEnabled)
            return;

        if (n.lastGeneration)
            return;

        const hints = n.hints ?? ({});

        const suppressed =
        hints["suppress-sound"] === true ||
        hints["suppress-sound"] === 1;

        const soundFile = String(hints["sound-file"] ?? "");
        const soundName = String(hints["sound-name"] ?? "");

        if (root.debugSounds) {
            console.log(
                "[mono/notifs]",
                "app=" + n.appName,
                "desktop=" + n.desktopEntry,
                "suppressed=" + suppressed,
                "sound-file=" + soundFile,
                "sound-name=" + soundName
            );
        }

        // Respect applications explicitly requesting silence.
        if (suppressed)
            return;

        let command = [];

        // Application-provided local sound file.
        if (soundFile.startsWith("/")) {
            command = [
                "paplay",
                "--property=media.role=event",
                "--",
                soundFile
            ];
        }

        // Application-provided sound theme event.
        else if (soundName.length > 0) {
            command = [
                "canberra-gtk-play",
                "--id=" + soundName
            ];
        }

        // MONO-managed application notification sound.
        else if (root.isManagedApp(n)) {
            command = [
                "canberra-gtk-play",
                "--id=" + root.defaultSound
            ];
        }

        // Do not introduce duplicate sounds for applications
        // that already manage their own notification audio.
        if (command.length === 0)
            return;

        const now = Date.now();

        if (now - root.lastSoundTime < root.soundCooldown)
            return;

        if (soundPlayer.running)
            return;

        root.lastSoundTime = now;

        soundPlayer.command = command;
        soundPlayer.running = true;
    }

    // ── Critical notifications ─────────────────────────

    readonly property bool hasUrgent: {
        const items = root.list?.values ?? [];

        for (let i = 0; i < items.length; i++) {
            if ((items[i]?.urgency ?? NotificationUrgency.Normal)
                === NotificationUrgency.Critical)
                return true;
        }

        return false;
    }

    // ── Notification expiration ────────────────────────

    property var deadlines: ({})

    readonly property var tracked: root.list?.values ?? []

    onTrackedChanged: Qt.callLater(root.prune)

    function begin(n): void {
        const next = Object.assign({}, root.deadlines);
        const key = String(n.id);

        if (n.urgency === NotificationUrgency.Critical)
            delete next[key];
        else
            next[key] = Timing.start(
                Date.now(),
                                     Math.max(1, Config.notifTimeout)
            );

        root.deadlines = next;
        root.schedule();
    }

    function setPaused(key: string, paused: bool): void {
        const old = root.deadlines[key];

        if (!old || old.paused === paused)
            return;

        const next = Object.assign({}, root.deadlines);

        next[key] = Timing.pause(
            old,
            Date.now(),
                                 paused
        );

        root.deadlines = next;
        root.schedule();
    }

    function prune(): void {
        const live = new Set(
            root.tracked.map(n => String(n.id))
        );

        const next = Object.assign({}, root.deadlines);

        let changed = false;

        for (const key of Object.keys(next)) {
            if (!live.has(key)) {
                delete next[key];
                changed = true;
            }
        }

        if (changed) {
            root.deadlines = next;
            root.schedule();
        }
    }

    function schedule(): void {
        if (!expiry)
            return;

        expiry.stop();

        const delay = Timing.nextDelay(
            root.deadlines,
            Date.now()
        );

        if (delay >= 0) {
            expiry.interval = delay;
            expiry.start();
        }
    }

    Timer {
        id: expiry

        repeat: false

        onTriggered: {
            const keys = Timing.due(
                root.deadlines,
                Date.now()
            );

            const next = Object.assign(
                {},
                root.deadlines
            );

            const ids = new Set(keys);

            const expired = root.tracked.filter(
                n => ids.has(String(n.id))
            );

            for (const key of keys)
                delete next[key];

            root.deadlines = next;

            for (const n of expired)
                n.expire();

            root.schedule();
        }
    }

    // ── Notification history ───────────────────────────

    function markRead(): void {
        root.unread = 0;
    }

    function clearHistory(): void {
        root.history = [];
        root.unread = 0;
    }

    function dismissAll(): void {
        const items = root.list?.values ?? [];
        const copy = items.slice();

        for (let i = 0; i < copy.length; i++)
            copy[i].dismiss();
    }

    function record(n): void {
        const entry = {
            "appName": String(n.appName ?? ""),
            "summary": String(n.summary ?? ""),
            "body": String(n.body ?? ""),
            "urgency": n.urgency,
            "time": Date.now()
        };

        const next = root.history.slice();

        next.unshift(entry);

        root.history = next.slice(
            0,
            Config.notifHistoryMax
        );

        root.unread = root.unread + 1;
    }

    // ── Freedesktop notification server ────────────────

    NotificationServer {
        id: server

        keepOnReload: false

        bodySupported: true
        bodyMarkupSupported: true

        actionsSupported: false
        actionIconsSupported: false

        imageSupported: true
        persistenceSupported: true

        // Advertise actual notification sound support.
        extraHints: ["sound"]

        onNotification: notification => {

            // Always preserve incoming notifications.
            root.record(notification);

            // Hard DND gate.
            // Nothing below runs while DND is enabled.
            if (root.dnd)
                return;

            // Normal notification behaviour.
            Attention.notification(notification);

            root.begin(notification);

            notification.tracked = true;

            root.playNotificationSound(notification);
        }
    }
}
