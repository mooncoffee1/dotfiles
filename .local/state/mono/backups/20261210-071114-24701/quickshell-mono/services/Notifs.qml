pragma Singleton

//  mono :: notifications
//
//  Freedesktop notification server, plus the history and Do Not Disturb
//  state the notification centre shows.
//
//  Live popups come from `list` (the server's tracked notifications).
//  Everything that arrives is also recorded in `history`, including while
//  DND is on - that is the point of DND: quiet now, readable later.

import Quickshell
import Quickshell.Services.Notifications
import qs.config

Singleton {
    id: root

    //  Notifications currently on screen.
    readonly property var list: server.trackedNotifications
    readonly property int count: root.list?.values?.length ?? 0

    //  Do Not Disturb. shell.qml also mutes event sounds while this is on.
    property bool dnd: false

    //  Newest first. Plain objects, so they survive the notification being
    //  closed: { appName, summary, body, urgency, time }
    property var history: []
    property int unread: 0

    readonly property bool hasHistory: root.history.length > 0

    function toggleDnd(): void {
        root.dnd = !root.dnd;
    }

    function markRead(): void {
        root.unread = 0;
    }

    function clearHistory(): void {
        root.history = [];
        root.unread = 0;
    }

    function dismissAll(): void {
        const items = root.list?.values ?? [];
        //  Copy first: dismissing mutates the model.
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
        root.history = next.slice(0, Config.notifHistoryMax);
        root.unread = root.unread + 1;
    }

    NotificationServer {
        id: server

        //  Drop notifications when the shell reloads, rather than
        //  resurrecting a screen full of stale popups.
        keepOnReload: false

        bodySupported: true
        bodyMarkupSupported: true
        actionsSupported: false
        actionIconsSupported: false
        imageSupported: true
        persistenceSupported: true

        onNotification: notification => {
            root.record(notification);
            Attention.notification(notification);

            //  Tracking is what keeps a notification alive long enough to
            //  be shown. While DND is on we record it and let it go.
            if (!root.dnd)
                notification.tracked = true;
        }
    }
}
