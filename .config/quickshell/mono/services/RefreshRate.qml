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
    readonly property string helper: Quickshell.env("HOME") + "/.config/hypr/bin/mono-hz"
    //  Re-probe after a toggle. Hyprland emits no event for a mode change
    //  made through the helper, so the reading never moved and the button
    //  said 120 hz whatever it had just switched to.
    function toggle(): void {
        Quickshell.execDetached([root.helper, "toggle"]);
        settle.count = 0;
        settle.restart();
    }

    //  Twice, half a second apart: the first catches a quick switch, the
    //  second covers a monitor that takes its time coming back.
    Timer {
        id: settle

        property int count: 0

        interval: 500
        repeat: true

        onTriggered: {
            settle.count = settle.count + 1;
            root.refresh();
            if (settle.count >= 3)
                settle.stop();
        }
    }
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
