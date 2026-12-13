pragma Singleton

//  mono :: usage
//
//  How often each application has been launched from the launcher, kept in
//  ~/.local/state/mono/launcher-usage.json so the ordering survives a
//  restart.
//
//  Counts only, deliberately: no decay, no timestamps, no "frecency". A
//  plain count is predictable - the app you launch most is at the top and
//  stays there - and predictable beats clever for something you navigate
//  by muscle memory.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string path: (Quickshell.env("XDG_STATE_HOME")
        || (Quickshell.env("HOME") + "/.local/state"))
        + "/mono/launcher-usage.json"

    property var counts: ({})

    function countFor(id: string): int {
        const key = String(id ?? "").trim();
        return key === "" ? 0 : Number(root.counts[key] ?? 0);
    }

    function record(id: string): void {
        const key = String(id ?? "").trim();
        if (key === "")
            return;
        //  Replaced rather than mutated: QML does not notice a change made
        //  inside an object it is already holding.
        const next = Object.assign({}, root.counts);
        next[key] = root.countFor(key) + 1;
        root.counts = next;
        flush.restart();
    }

    //  Launching three things in a row should cost one write, not three.
    Timer {
        id: flush

        interval: 2000

        onTriggered: file.setText(JSON.stringify(root.counts))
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
                root.counts = (parsed && typeof parsed === "object") ? parsed : ({});
            } catch (e) {
                //  A truncated or hand-edited file should cost you your
                //  ordering, not your launcher.
                root.counts = ({});
            }
        }
    }
}
