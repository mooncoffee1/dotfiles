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
    //  onRawEvent fires for every Hyprland event there is - window opens,
    //  focus changes, workspace switches. Keep the handler allocation-free:
    //  the array below is built once, not on every event.
    readonly property var watchedEvents: ["configreloaded", "monitoradded", "monitoraddedv2", "monitorremoved", "monitorremovedv2"]

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (root.watchedEvents.indexOf(event.name) >= 0)
                root.refresh();
        }
    }
}
