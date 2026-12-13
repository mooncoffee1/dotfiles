pragma Singleton

//  mono :: preferences
//
//  The part of the configuration a panel is allowed to change, kept in
//  ~/.config/mono/prefs.json.
//
//  Config.qml stays what it is: hand-written, commented, read-only, and
//  the source of every default. A property that wants to be adjustable
//  asks for it by name here and names its own default:
//
//      readonly property int notifTimeout: Prefs.int("notifTimeout", 6000)
//
//  So a prefs file that is missing, empty, truncated or hand-edited into
//  nonsense costs you your adjustments and nothing else - every value
//  falls back to the one written in Config. Nothing here can make the
//  shell fail to start.
//
//  Deliberately not a mirror of Config: only what a panel actually
//  exposes ends up in the file, so reading it tells you what you have
//  changed rather than what exists.
//
//  Lives beside Config rather than in services/ on purpose. Config would
//  otherwise have to import qs.services, which already imports qs.config
//  - two QML modules importing each other, for one file.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string path: (Quickshell.env("XDG_CONFIG_HOME")
        || (Quickshell.env("HOME") + "/.config"))
        + "/mono/prefs.json"

    property var values: ({})

    //  Typed readers. A panel can write any JSON into the file, and a
    //  string where Config expects an int is the kind of thing that
    //  breaks a binding somewhere far away from the cause.
    function int(key: string, fallback: int): int {
        const v = Number(root.values[key]);
        return Number.isFinite(v) ? Math.round(v) : fallback;
    }

    function real(key: string, fallback: real): real {
        const v = Number(root.values[key]);
        return Number.isFinite(v) ? v : fallback;
    }

    function bool(key: string, fallback: bool): bool {
        const v = root.values[key];
        return typeof v === "boolean" ? v : fallback;
    }

    function text(key: string, fallback: string): string {
        const v = root.values[key];
        return typeof v === "string" ? v : fallback;
    }

    function has(key: string): bool {
        return root.values[key] !== undefined;
    }

    function set(key: string, value): void {
        //  Replaced rather than mutated: QML does not notice a change made
        //  inside an object it is already holding.
        const next = Object.assign({}, root.values);
        next[key] = value;
        root.values = next;
        flush.restart();
    }

    //  Back to whatever Config says, by removing the override rather than
    //  by writing the default in - so changing a default in Config later
    //  actually reaches anyone who pressed reset.
    function clear(key: string): void {
        if (!root.has(key))
            return;
        const next = Object.assign({}, root.values);
        delete next[key];
        root.values = next;
        flush.restart();
    }

    function clearAll(): void {
        root.values = ({});
        flush.restart();
    }

    //  Dragging a number up should cost one write, not forty.
    Timer {
        id: flush

        interval: 600

        onTriggered: file.setText(JSON.stringify(root.values, null, 2) + "\n")
    }

    FileView {
        id: file

        path: root.path
        blockLoading: true
        blockWrites: true
        printErrors: false

        onLoaded: {
            try {
                const parsed = JSON.parse(file.text());
                root.values = (parsed && typeof parsed === "object") ? parsed : ({});
            } catch (e) {
                root.values = ({});
            }
        }
    }
}
