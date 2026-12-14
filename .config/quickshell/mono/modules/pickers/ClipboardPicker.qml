//  mono :: clipboard history
//
//  Reads cliphist, which `mono-session` keeps filled in the background.
//  Picking an entry puts it back on the clipboard.

import Quickshell
import Quickshell.Io
import qs.config
import qs.components

Scope {
    id: root

    property bool isOpen: false
    property var entries: []
    onIsOpenChanged: if (!root.isOpen) root.entries = []

    function toggle(): void {
        if (root.isOpen) {
            root.isOpen = false;
            return;
        }
        root.load();
        root.isOpen = true;
    }

    function close(): void {
        root.isOpen = false;
    }

    function load(): void {
        if (!listProc.running)
            listProc.running = true;
    }

    function paste(entry): void {
        //  cliphist stores an id per entry; decode writes the original
        //  bytes back out, which wl-copy puts on the clipboard.
        Quickshell.execDetached(["sh", "-c", "cliphist decode \"$1\" | wl-copy", "sh", String(entry.value)]);
        root.isOpen = false;
    }

    Process {
        id: listProc

        command: ["cliphist", "list"]

        stdout: StdioCollector {
            id: listOut

            onStreamFinished: {
                const lines = listOut.text.split("\n");
                const out = [];
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i];
                    if (line.trim() === "")
                        continue;
                    //  "<id>\t<preview>"
                    const tab = line.indexOf("\t");
                    if (tab < 0)
                        continue;
                    const id = line.slice(0, tab);
                    const preview = line.slice(tab + 1).trim();
                    out.push({
                        "label": preview,
                        "detail": "",
                        "value": id
                    });
                }
                if (root.isOpen) root.entries = out;
            }
        }
    }

    PickerWindow {
        isOpen: root.isOpen
        prompt: "clipboard"
        emptyText: root.entries.length === 0 ? "no clipboard history." : "no matches."
        entries: root.entries

        onAccepted: entry => root.paste(entry)
        onCancelled: root.close()
    }
}
