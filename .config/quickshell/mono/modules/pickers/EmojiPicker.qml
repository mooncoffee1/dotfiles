//  mono :: emoji picker
//
//  Search by name, Enter copies the emoji to the clipboard.
//  The list lives in data/emoji.json next to the shell.

import QtQml
import Quickshell
import Quickshell.Io
import qs.config
import qs.components

Scope {
    id: root

    property bool isOpen: false
    property var entries: []

    function toggle(): void {
        root.isOpen = !root.isOpen;
    }

    function close(): void {
        root.isOpen = false;
    }

    function copy(entry): void {
        Quickshell.execDetached(["wl-copy", "--", String(entry.glyph)]);
        root.isOpen = false;
    }

    FileView {
        id: dataFile

        path: Quickshell.shellDir + "/data/emoji.json"
        printErrors: false
        blockLoading: true

        onLoaded: root.parse()
    }

    function parse(): void {
        try {
            const data = JSON.parse(dataFile.text());
            const out = [];
            for (let i = 0; i < data.length; i++) {
                const e = data[i];
                out.push({
                    "glyph": e.c,
                    "label": e.n,
                    "detail": e.g ?? "",
                    "value": e.c
                });
            }
            root.entries = out;
        } catch (e) {
            root.entries = [];
        }
    }

    Component.onCompleted: root.parse()

    PickerWindow {
        isOpen: root.isOpen
        prompt: "emoji"
        emptyText: root.entries.length === 0 ? "emoji list unavailable." : "no matches."
        entries: root.entries
        layerNamespace: "mono-emoji"

        onAccepted: entry => root.copy(entry)
        onCancelled: root.close()
    }
}
