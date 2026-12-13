pragma Singleton

//  mono :: notifications
//
//  Freedesktop notification server, plus the history and Do Not Disturb
//  state the notification centre shows.
//
//  Live popups come from `list` (the server's tracked notifications).
//  Everything that arrives is also recorded in `history`, including while
//  DND is on - that is the point of DND: quiet now, readable later.

import QtQuick
import Quickshell
import "NotificationTiming.js" as Timing
import Quickshell.Services.Notifications
import qs.config

Singleton {
    id: root

    //  Notifications currently on screen.
    readonly property var list: server.trackedNotifications
    readonly property int count: root.popups?.length ?? 0

    //  Do Not Disturb. shell.qml also mutes event sounds while this is on.
    property bool dnd: false

    //  True while the notification centre is on screen. Popups stand down
    //  while it is open: the centre lists everything the moment it lands,
    //  so a card floating over it is the same text twice, sitting on top
    //  of the list you opened to read.
    property bool centreOpen: false

    //  The settings panel shares the right edge with the centre, so a
    //  popup lands on top of that too.
    property bool panelOpen: false

    //  Newest first. Plain objects, so they survive the notification being
    //  closed: { appName, summary, body, urgency, time }
    property var history: []
    property int unread: 0

    //  A key of its own for every history entry. The centre models the
    //  list by that key rather than by array position, so an arrival does
    //  not rebuild the rows you are reading.
    property int historySeq: 0

    readonly property bool hasHistory: root.history.length > 0

    //  Anything critical currently on screen. Critical notifications do not
    //  time out, so this stays true until one is dismissed.
    readonly property bool hasUrgent: {
        const items = root.list?.values ?? [];
        for (let i = 0; i < items.length; i++) {
            if ((items[i]?.urgency ?? NotificationUrgency.Normal)
                === NotificationUrgency.Critical)
                return true;
        }
        return false;
    }

    //  Notifications whose time on screen ran out but which are still
    //  open, because an action can only be invoked while the notification
    //  is open - closing it is exactly what throws the action away. The
    //  sending app still believes it is displayed, which is true: it is,
    //  in the centre.
    property var held: ({})

    //  What the popup stack draws: everything tracked, minus the ones
    //  retired into the centre.
    readonly property var popups: (root.list?.values ?? []).filter(n => !root.held[String(n.id)])

    //  Close one we were holding, and tell the sender.
    function release(id): void {
        const k = String(id);
        if (!root.held[k])
            return;
        const n = root.liveById(k);
        const next = Object.assign({}, root.held);
        delete next[k];
        root.held = next;
        if (n)
            n.dismiss();
    }

    //  Holding one open costs the sender nothing. Holding every one of a
    //  long session does, so past the history cap the oldest are closed
    //  for real and lose their action.
    function trim(): void {
        const live = (root.list?.values ?? []).filter(n => root.held[String(n.id)]);
        const excess = live.length - Config.notifHistoryMax;
        if (excess <= 0)
            return;
        const next = Object.assign({}, root.held);
        for (let i = 0; i < excess; i++) {
            delete next[String(live[i].id)];
            live[i].expire();
        }
        root.held = next;
    }

    // Independent deadlines, including notifications outside the visible cap.
    // Keep the original Mono six-second policy (critical notices persist).
    property var deadlines: ({})
    readonly property var tracked: root.list?.values ?? []
    onTrackedChanged: Qt.callLater(root.prune)

    function begin(n): void {
        const next = Object.assign({}, root.deadlines);
        const key = String(n.id);
        if (n.urgency === NotificationUrgency.Critical)
            delete next[key];
        else
            next[key] = Timing.start(Date.now(), Math.max(1, Config.notifTimeout));
        root.deadlines = next;
        root.schedule();
    }

    function setPaused(key: string, paused: bool): void {
        const old = root.deadlines[key];
        if (!old || old.paused === paused) return;
        const next = Object.assign({}, root.deadlines);
        next[key] = Timing.pause(old, Date.now(), paused);
        root.deadlines = next;
        root.schedule();
    }

    function prune(): void {
        const live = new Set(root.tracked.map(n => String(n.id)));
        const next = Object.assign({}, root.deadlines);
        let changed = false;
        for (const key of Object.keys(next)) {
            if (!live.has(key)) { delete next[key]; changed = true; }
        }
        if (changed) { root.deadlines = next; root.schedule(); }

        //  A held notification the app closed itself is simply gone.
        const stay = Object.assign({}, root.held);
        let dropped = false;
        for (const key of Object.keys(stay)) {
            if (!live.has(key)) { delete stay[key]; dropped = true; }
        }
        if (dropped)
            root.held = stay;
    }

    function schedule(): void {
        if (!expiry) return;
        expiry.stop();
        const delay = Timing.nextDelay(root.deadlines, Date.now());
        if (delay >= 0) { expiry.interval = delay; expiry.start(); }
    }

    Timer {
        id: expiry
        repeat: false
        onTriggered: {
            const keys = Timing.due(root.deadlines, Date.now());
            const next = Object.assign({}, root.deadlines);
            // Snapshot first: expire() mutates trackedNotifications immediately.
            const ids = new Set(keys);
            const expired = root.tracked.filter(n => ids.has(String(n.id)));
            for (const key of keys) delete next[key];
            root.deadlines = next;
            //  One with an action is retired into the centre instead of
            //  closed, so the action still works when you get to it. The
            //  rest go as before.
            const stay = Object.assign({}, root.held);
            for (const n of expired) {
                if ((n.actions?.length ?? 0) > 0)
                    stay[String(n.id)] = true;
                else
                    n.expire();
            }
            root.held = stay;
            root.trim();
            root.schedule();
        }
    }

    //  The action a click should run. Freedesktop calls that one
    //  "default"; an app offering exactly one action means that one. Any
    //  other set needs a menu to choose from, which a popup this size is
    //  the wrong place for, so those just close.
    function defaultAction(n) {
        const list = n?.actions ?? [];
        for (let i = 0; i < list.length; i++) {
            if (String(list[i].identifier) === "default")
                return list[i];
        }
        return list.length === 1 ? list[0] : null;
    }

    //  True if something was actually run.
    function activate(n): bool {
        const action = root.defaultAction(n);
        if (!action)
            return false;
        action.invoke();
        return true;
    }

    //  The same, by id - the centre keeps the number, not the object.
    function activateId(id): bool {
        const n = root.liveById(id);
        return n ? root.activate(n) : false;
    }

    function liveById(id) {
        const key = String(id);
        const items = root.list?.values ?? [];
        for (let i = 0; i < items.length; i++) {
            if (String(items[i].id) === key)
                return items[i];
        }
        return null;
    }

    //  Ids whose action still works, worked out once rather than once per
    //  row: the centre can hold sixty of them.
    readonly property var actionable: {
        const out = ({});
        const items = root.list?.values ?? [];
        for (let i = 0; i < items.length; i++) {
            if (root.defaultAction(items[i]))
                out[String(items[i].id)] = true;
        }
        return out;
    }

    function toggleDnd(): void {
        root.dnd = !root.dnd;
    }

    function markRead(): void {
        root.unread = 0;
    }

    //  Drop one row. If it was being held open for its action, that is
    //  also the moment to let the sender know it is gone.
    function forget(key): void {
        const next = [];
        for (const e of root.history) {
            if (e.key === key)
                root.release(e.id);
            else
                next.push(e);
        }
        root.history = next;
    }

    function clearHistory(): void {
        for (const e of root.history)
            root.release(e.id);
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
        root.historySeq = root.historySeq + 1;
        const entry = {
            "key": root.historySeq,
            "id": n.id,
            "appName": String(n.appName ?? ""),
            "summary": String(n.summary ?? ""),
            "body": String(n.body ?? ""),
            "urgency": n.urgency,
            "time": Date.now()
        };
        const next = root.history.slice();
        next.unshift(entry);
        root.history = next.slice(0, Config.notifHistoryMax);
        //  Nothing is unread while you are looking at the list.
        root.unread = root.centreOpen ? 0 : root.unread + 1;
    }

    NotificationServer {
        id: server

        //  Drop notifications when the shell reloads, rather than
        //  resurrecting a screen full of stale popups.
        keepOnReload: false

        bodySupported: true
        bodyMarkupSupported: true
        actionsSupported: true
        actionIconsSupported: false
        imageSupported: true
        persistenceSupported: true

        onNotification: notification => {
            root.record(notification);
            Attention.notification(notification);

            //  Tracking is what keeps a notification alive long enough to
            //  be shown. While DND is on we record it and let it go.
            if (!root.dnd) {
                root.begin(notification);
                notification.tracked = true;
            }
        }
    }
}
