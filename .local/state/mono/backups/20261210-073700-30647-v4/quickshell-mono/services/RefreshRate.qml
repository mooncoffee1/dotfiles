pragma Singleton
import QtQuick
import QtQml
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Singleton {
    id: root
    property int rate: 0
    property bool pending: false
    readonly property string helper: Quickshell.env("HOME") + "/.local/bin/mono-hz"
    function toggle(): void { Quickshell.execDetached([root.helper, "toggle"]); }
    function refresh(): void {
        if (probe.running) { root.pending = true; return; }
        probe.running = true;
    }
    Process {
        id: probe
        command: [root.helper, "get"]
        running: true
        stdout: StdioCollector {
            id: result
            onStreamFinished: {
                const hz = Number(result.text.trim());
                if (Number.isFinite(hz) && hz >= 0) root.rate = Math.round(hz);
            }
        }
        onExited: {
            if (root.pending) { root.pending = false; Qt.callLater(root.refresh); }
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (["configreloaded", "monitoradded", "monitoraddedv2", "monitorremoved", "monitorremovedv2"].includes(event.name)) root.refresh();
        }
    }
}
