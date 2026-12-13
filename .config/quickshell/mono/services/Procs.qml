pragma Singleton

//  mono :: processes and resources
//
//  Counted watchers: `ps` every two seconds behind a panel nobody has
//  open is a process spawn a second for nothing.
//
//  One command for all three readings rather than a FileView for the cpu
//  and a Process each for the disk and the table. Three mechanisms meant
//  three ways to fail quietly, and two of them did: the cpu and disk
//  meters drew empty with no label and no error anywhere.
//
//  The output is tagged line by line, so a line that does not parse is
//  skipped instead of shifting everything after it:
//
//      C <busy> <total>          cpu jiffies, cumulative since boot
//      D <used> <total>          disk, 1K blocks
//      P <pid> <cpu> <mem> <name>
//
//  cpu is a delta between polls. The figure in /proc/stat is cumulative,
//  so reading it once tells you the average since you booted, which is
//  never what anyone means by "cpu usage".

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

    property real lastBusy: -1
    property real lastTotal: -1

    //  Set once a reading has actually arrived, so a panel can tell
    //  "nothing is running" apart from "nothing has been read yet".
    property bool ready: false

    function poll(): void {
        if (!probe.running)
            probe.running = true;
    }

    function kill(pid: int, hard: bool): void {
        if (pid <= 1)
            return;
        Quickshell.execDetached(["kill", hard ? "-KILL" : "-TERM", String(pid)]);
        settle.restart();
    }

    function human(kb: real): string {
        const mb = kb / 1024;
        if (mb < 1024)
            return Math.round(mb) + "M";
        const gb = mb / 1024;
        return gb < 100 ? gb.toFixed(1) + "G" : Math.round(gb) + "G";
    }

    //  Whitespace split without a regex: ps pads its columns, so a plain
    //  split on a single space leaves empty strings between them.
    function fields(line: string): var {
        const out = [];
        const parts = String(line).split(" ");
        for (let i = 0; i < parts.length; i++) {
            if (parts[i] !== "")
                out.push(parts[i]);
        }
        return out;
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
        //  A fresh watcher gets a fresh baseline: a delta measured from
        //  whenever the panel was last open would be meaningless.
        root.lastBusy = -1;
        root.lastTotal = -1;
        root.poll();
    }

    Process {
        id: probe

        command: ["sh", "-c",
            "awk '/^cpu /{t=0; for (i = 2; i <= NF; i++) t += $i;"
          + " print \"C\", t - ($5 + $6), t; exit}' /proc/stat 2>/dev/null; "
          + "df -P / 2>/dev/null | awk 'NR == 2 {print \"D\", $3, $3 + $4}'; "
          + "{ ps -eo pid=,pcpu=,pmem=,comm= --sort=-pcpu 2>/dev/null"
          + " || ps -eo pid=,pcpu=,pmem=,comm= 2>/dev/null; } "
          + "| head -n 24 | sed 's/^/P /'"]

        stdout: StdioCollector {
            id: probeOut

            onStreamFinished: {
                const lines = String(probeOut.text).split("\n");
                const procs = [];

                for (let i = 0; i < lines.length; i++) {
                    const f = root.fields(lines[i]);
                    if (f.length < 2)
                        continue;

                    if (f[0] === "C" && f.length >= 3) {
                        const busy = Number(f[1]);
                        const total = Number(f[2]);
                        if (!Number.isFinite(busy) || !Number.isFinite(total))
                            continue;
                        if (root.lastTotal >= 0) {
                            const dt = total - root.lastTotal;
                            const db = busy - root.lastBusy;
                            if (dt > 0)
                                root.cpuRatio = Math.max(0, Math.min(1, db / dt));
                        }
                        root.lastBusy = busy;
                        root.lastTotal = total;
                        continue;
                    }

                    if (f[0] === "D" && f.length >= 3) {
                        const used = Number(f[1]);
                        const size = Number(f[2]);
                        if (!Number.isFinite(used) || !Number.isFinite(size) || size <= 0)
                            continue;
                        root.diskRatio = Math.max(0, Math.min(1, used / size));
                        root.diskText = root.human(used) + " of " + root.human(size);
                        continue;
                    }

                    if (f[0] === "P" && f.length >= 5) {
                        const pid = Number(f[1]);
                        if (!Number.isFinite(pid))
                            continue;
                        procs.push({
                            "pid": pid,
                            "cpu": Number(f[2]) || 0,
                            "mem": Number(f[3]) || 0,
                            //  A command name can contain spaces.
                            "name": f.slice(4).join(" ")
                        });
                    }
                }

                root.list = procs;
                root.ready = true;
            }
        }
    }
}
