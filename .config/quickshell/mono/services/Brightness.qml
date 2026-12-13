pragma Singleton

//  mono :: display brightness
//
//  Backed by brightnessctl. The shell reads the current value; the
//  `mono-bri` script changes it and pokes the shell over IPC so the OSD
//  shows up even if the key was pressed outside the shell.

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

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

    //  ---- external changes ----------------------------------------------
    //  brightnessctl run from a terminal writes straight to sysfs, so
    //  nothing told the shell and the bar kept showing the old value. The
    //  kernel's backlight class emits a udev change event when the value
    //  moves, so listen for that rather than polling: no timer, no process
    //  per tick, and it costs nothing until the brightness actually changes.
    Process {
        id: watcher

        running: Config.brightnessWatch
        //  Through setpriv so the monitor dies with the shell rather than
        //  being orphaned on every restart; exec keeps it a single process
        //  rather than a shell plus a child, and the fallback covers a
        //  system without setpriv.
        command: ["sh", "-c",
            "cmd='udevadm monitor --udev --subsystem-match=backlight'; "
            + "if command -v setpriv >/dev/null 2>&1; then "
            + "exec setpriv --pdeathsig TERM -- $cmd; else exec $cmd; fi"]

        stdout: SplitParser {
            onRead: data => {
                if (String(data).indexOf("change") >= 0)
                    debounce.restart();
            }
        }

        //  udevadm should never exit on its own; if it does, come back
        //  rather than silently losing updates for the rest of the session.
        onExited: {
            if (Config.brightnessWatch)
                revive.start();
        }
    }

    //  One brightness change can produce several udev events. Coalesce them
    //  so a slider drag does not spawn a brightnessctl per event.
    Timer {
        id: debounce

        interval: 120
        onTriggered: root.refresh()
    }

    Timer {
        id: revive

        interval: 5000
        onTriggered: watcher.running = Config.brightnessWatch
    }
}
