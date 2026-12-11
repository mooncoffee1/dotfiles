pragma Singleton

//  mono :: display brightness
//
//  Backed by brightnessctl. The shell reads the current value; the
//  `mono-bri` script changes it and pokes the shell over IPC so the OSD
//  shows up even if the key was pressed outside the shell.

import Quickshell
import Quickshell.Io

Singleton {
    id: root

    //  -1 means "no backlight found" - the bar then hides the item.
    property int percent: -1
    readonly property bool available: root.percent >= 0

    property bool refreshPending: false

    function refresh(): void {
        if (readProc.running) {
            root.refreshPending = true;
            return;
        }
        readProc.running = true;
    }

    function set(value: int): void {
        const v = Math.max(1, Math.min(100, Math.round(value)));
        setProc.command = ["brightnessctl", "-q", "-c", "backlight", "set", v + "%"];
        setProc.running = true;
    }

    function add(delta: int): void {
        if (root.percent < 0)
            return;
        root.set(root.percent + delta);
    }

    function parseInfo(text: string): void {
        //  brightnessctl -m prints: device,class,current,percent,max
        const line = text.trim().split("\n")[0] ?? "";
        const parts = line.split(",");
        if (parts.length < 4)
            return;
        const value = parseInt(String(parts[3]).replace("%", ""));
        if (!isNaN(value))
            root.percent = value;
    }

    Process {
        id: readProc

        command: ["brightnessctl", "-m", "-c", "backlight", "info"]
        running: true
        onExited: {
            if (root.refreshPending) {
                root.refreshPending = false;
                Qt.callLater(root.refresh);
            }
        }

        stdout: StdioCollector {
            id: readOut

            onStreamFinished: root.parseInfo(readOut.text)
        }
    }

    Process {
        id: setProc

        onExited: root.refresh()
    }
}
