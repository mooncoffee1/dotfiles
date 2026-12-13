pragma Singleton

//  mono :: system readings
//
//  Memory, load and CPU temperature, read straight from /proc and /sys.
//
//  Polls ONLY while something is looking. `active` is held true by the popup
//  that displays it, so with nothing open this costs exactly nothing - no
//  timer, no reads, no wakeups. That is the whole reason these readings are
//  behind a hover rather than on the bar.

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    //  Counted, not set. The battery popup and the settings window can
    //  both want these readings at once, and whichever closed first would
    //  otherwise switch them off under the other one.
    //
    //  It used to be a plain bool that nothing anywhere ever set, so the
    //  timer below never ran and the cpu temperature read "no sensor" on
    //  a machine that has one.
    property int watchers: 0
    readonly property bool active: root.watchers > 0

    function watch(): void {
        root.watchers = root.watchers + 1;
    }

    function unwatch(): void {
        root.watchers = Math.max(0, root.watchers - 1);
    }

    property int memTotalKb: 0
    property int memAvailableKb: 0
    //  "Used" as everything but what the kernel says is available, which is
    //  the figure that matches what you feel, rather than Total - Free.
    readonly property int memUsedKb: Math.max(0, root.memTotalKb - root.memAvailableKb)
    readonly property real memRatio: root.memTotalKb > 0
        ? root.memUsedKb / root.memTotalKb : 0
    readonly property int memPercent: Math.round(root.memRatio * 100)

    property real load1: 0
    property real load5: 0

    //  Millidegrees in the file, so -1 means "no sensor found".
    property int tempMilli: -1
    readonly property int tempC: root.tempMilli >= 0
        ? Math.round(root.tempMilli / 1000) : -1
    readonly property bool hasTemp: root.tempC >= 0

    property int uptimeSec: 0

    //  Where the CPU temperature lives, found once. hwmon numbering is not
    //  stable across boots and thermal_zone ordering is not either, so the
    //  sensor is looked up by name rather than assumed.
    property string tempPath: ""

    function human(kb: int): string {
        const mb = kb / 1024;
        if (mb < 1024)
            return Math.round(mb) + "M";
        const gb = mb / 1024;
        return (gb >= 10 ? Math.round(gb) : Math.round(gb * 10) / 10) + "G";
    }

    readonly property string uptimeText: {
        const s = root.uptimeSec;
        if (s <= 0)
            return "";
        const d = Math.floor(s / 86400);
        const h = Math.floor((s % 86400) / 3600);
        const m = Math.floor((s % 3600) / 60);
        if (d > 0)
            return d + "d " + h + "h";
        return h > 0 ? h + "h " + m + "m" : m + "m";
    }

    function poll(): void {
        //  sysfs and procfs do not emit inotify, so watchChanges would never
        //  fire: each reading is an explicit re-read.
        memFile.reload();
        loadFile.reload();
        uptimeFile.reload();
        if (root.tempPath !== "")
            tempFile.reload();
    }

    Timer {
        interval: 2000
        running: root.active
        repeat: true
        triggeredOnStart: true

        onTriggered: root.poll()
    }

    //  Re-read the moment someone starts watching, rather than showing a
    //  stale number until the first tick.
    onActiveChanged: if (root.active)
        root.poll();

    Process {
        id: finder

        command: ["sh", "-c", "for h in /sys/class/hwmon/hwmon*; do n=$(cat \"$h/name\" 2>/dev/null); case \"$n\" in coretemp|k10temp|zenpower|cpu_thermal) [ -f \"$h/temp1_input\" ] && { printf '%s' \"$h/temp1_input\"; exit 0; } ;; esac; done; for h in /sys/class/hwmon/hwmon*; do [ -f \"$h/temp1_input\" ] && { printf '%s' \"$h/temp1_input\"; exit 0; }; done; [ -f /sys/class/thermal/thermal_zone0/temp ] && printf '%s' /sys/class/thermal/thermal_zone0/temp; exit 0"]
        running: true

        stdout: StdioCollector {
            id: finderOut

            onStreamFinished: {
                root.tempPath = String(finderOut.text).trim();
                if (root.active && root.tempPath !== "")
                    tempFile.reload();
            }
        }
    }

    FileView {
        id: memFile

        path: "/proc/meminfo"
        printErrors: false

        onLoaded: {
            const lines = String(memFile.text()).split("\n");
            for (let i = 0; i < lines.length; i++) {
                const parts = lines[i].split(/\s+/);
                if (parts[0] === "MemTotal:")
                    root.memTotalKb = Number(parts[1]) || 0;
                else if (parts[0] === "MemAvailable:")
                    root.memAvailableKb = Number(parts[1]) || 0;
                //  Both wanted values are near the top; stop reading the
                //  other fifty lines.
                if (root.memTotalKb > 0 && root.memAvailableKb > 0)
                    break;
            }
        }
    }

    FileView {
        id: loadFile

        path: "/proc/loadavg"
        printErrors: false

        onLoaded: {
            const parts = String(loadFile.text()).trim().split(/\s+/);
            root.load1 = Number(parts[0]) || 0;
            root.load5 = Number(parts[1]) || 0;
        }
    }

    FileView {
        id: uptimeFile

        path: "/proc/uptime"
        printErrors: false

        onLoaded: root.uptimeSec = Math.floor(
            Number(String(uptimeFile.text()).trim().split(/\s+/)[0]) || 0)
    }

    FileView {
        id: tempFile

        path: root.tempPath
        printErrors: false

        onLoaded: {
            const v = Number(String(tempFile.text()).trim());
            root.tempMilli = Number.isFinite(v) ? v : -1;
        }
        onLoadFailed: root.tempMilli = -1
    }
}
