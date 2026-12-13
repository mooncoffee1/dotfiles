pragma Singleton

//  mono :: processes and resources
//
//  What the system panel reads. Counted watchers, like SysInfo: `ps` and
//  `df` every two seconds behind a window nobody has open is two process
//  spawns a second for nothing.
//
//  `ps` rather than walking /proc in QML. Reading, parsing and diffing a
//  few hundred /proc/<pid>/stat files from JavaScript every two seconds
//  on a laptop is a real cost; one spawn that does it in C and hands back
//  thirty sorted lines is not.
//
//  CPU is read from /proc/stat as a delta between polls, because the
//  figure in /proc/stat is cumulative since boot - reading it once tells
//  you the average since you turned the machine on, which is never what
//  anyone wants to see.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property int watchers: 0
    readonly property bool active: root.watchers > 0

    function watch(): void {
        root.watchers = root.watchers + 1;
    }

    function unwatch(): void {
        root.watchers = Math.max(0, root.watchers - 1);
    }

    //  [{ pid, cpu, mem, name }], heaviest first.
    property var list: []

    property real cpuRatio: 0
    readonly property int cpuPercent: Math.round(root.cpuRatio * 100)

    property real diskRatio: 0
    property string diskText: ""

    //  Previous /proc/stat totals, for the delta.
    property real lastBusy: -1
    property real lastTotal: -1

    function poll(): void {
        if (!psProc.running)
            psProc.running = true;
        statFile.reload();
        if (!dfProc.running)
            dfProc.running = true;
    }

    function kill(pid: int, hard: bool): void {
        if (pid <= 1)
            return;
        Quickshell.execDetached(["kill", hard ? "-KILL" : "-TERM", String(pid)]);
        //  Give it a moment to actually go before re-reading, or the row
        //  you just killed is still in the list and looks like a failure.
        settle.restart();
    }

    Timer {
        id: settle

        interval: 400

        onTriggered: root.poll()
    }

    Timer {
        interval: 2000
        running: root.active
        repeat: true
        triggeredOnStart: true

        onTriggered: root.poll()
    }

    onActiveChanged: if (root.active) {
        //  A fresh watcher gets a fresh baseline: the delta from whenever
        //  the panel was last open would be meaningless.
        root.lastBusy = -1;
        root.lastTotal = -1;
        root.poll();
    }

    Process {
        id: psProc

        command: ["sh", "-c",
            "ps -eo pid=,pcpu=,pmem=,comm= --sort=-pcpu 2>/dev/null | head -n 24"]

        stdout: StdioCollector {
            id: psOut

            onStreamFinished: {
                const out = [];
                const lines = String(psOut.text).split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i].trim();
                    if (line === "")
                        continue;
                    //  Split on runs of whitespace, but only the first
                    //  three times: a command name can contain spaces.
                    const m = line.match(/^(\d+)\s+(\S+)\s+(\S+)\s+(.*)$/);
                    if (!m)
                        continue;
                    out.push({
                        "pid": Number(m[1]),
                        "cpu": Number(m[2]) || 0,
                        "mem": Number(m[3]) || 0,
                        "name": String(m[4]).trim()
                    });
                }
                root.list = out;
            }
        }
    }

    Process {
        id: dfProc

        command: ["sh", "-c", "df -P / 2>/dev/null | tail -1"]

        stdout: StdioCollector {
            id: dfOut

            onStreamFinished: {
                const parts = String(dfOut.text).trim().split(/\s+/);
                if (parts.length < 5)
                    return;
                const used = Number(parts[2]);
                const avail = Number(parts[3]);
                const total = used + avail;
                if (!Number.isFinite(total) || total <= 0)
                    return;
                root.diskRatio = Math.max(0, Math.min(1, used / total));
                root.diskText = root.human(used) + " of " + root.human(total);
            }
        }
    }

    //  df -P reports 1K blocks.
    function human(kb: real): string {
        const mb = kb / 1024;
        if (mb < 1024)
            return Math.round(mb) + "M";
        const gb = mb / 1024;
        return gb < 100 ? gb.toFixed(1) + "G" : Math.round(gb) + "G";
    }

    FileView {
        id: statFile

        path: "/proc/stat"
        printErrors: false

        onLoaded: {
            const first = String(statFile.text()).split("\n")[0] ?? "";
            const parts = first.trim().split(/\s+/);
            if (parts[0] !== "cpu")
                return;
            //  user nice system idle iowait irq softirq steal …
            let total = 0;
            for (let i = 1; i < parts.length; i++) {
                const v = Number(parts[i]);
                if (Number.isFinite(v))
                    total += v;
            }
            const idle = (Number(parts[4]) || 0) + (Number(parts[5]) || 0);
            const busy = total - idle;

            if (root.lastTotal >= 0) {
                const dt = total - root.lastTotal;
                const db = busy - root.lastBusy;
                if (dt > 0)
                    root.cpuRatio = Math.max(0, Math.min(1, db / dt));
            }
            root.lastBusy = busy;
            root.lastTotal = total;
        }
    }
}
