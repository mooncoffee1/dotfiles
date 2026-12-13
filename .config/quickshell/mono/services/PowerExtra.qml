pragma Singleton

//  mono :: the readings UPower does not give us
//
//  Cycle count and design capacity live in sysfs, not on the UPower
//  device. Read in one shot by a single sh call, and only while the
//  battery popup is up - the same rule SysInfo follows.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    //  Set by the popup. Nothing is read while this is false.
    //  Counted, like SysInfo - and dead for the same reason before that:
    //  nothing anywhere ever set this, so the timer below never ran, so
    //  powerW and healthPercent stayed at zero and the battery popup has
    //  been reporting "unknown" health since it was written.
    property int watchers: 0
    readonly property bool active: root.watchers > 0

    function watch(): void {
        root.watchers = root.watchers + 1;
    }

    function unwatch(): void {
        root.watchers = Math.max(0, root.watchers - 1);
    }

    property string batName: ""
    property int cycleCount: -1
    property real energyFullWh: 0
    property real energyDesignWh: 0
    property real powerW: 0
    readonly property real healthPercent: root.energyDesignWh > 0
        ? (root.energyFullWh / root.energyDesignWh) * 100
        : 0

    function refresh(): void {
        battery.running = true;
    }

    //  Read immediately when someone starts watching, rather than showing
    //  a zero until the first five-second tick.
    onActiveChanged: if (root.active)
        root.refresh();

    Timer {
        running: root.active
        interval: 5000
        repeat: true
        triggeredOnStart: true

        onTriggered: root.refresh()
    }

    Process {
        id: battery

        command: ["sh", "-c",
            'for d in /sys/class/power_supply/BAT*; do '
          + '[ -r "$d/energy_full" ] || continue; '
          + 'echo "name=${d##*/}"; '
          + 'for k in cycle_count energy_full energy_full_design power_now; do '
          + '[ -r "$d/$k" ] && echo "$k=$(cat "$d/$k" 2>/dev/null)"; done; '
          + 'break; done']

        stdout: StdioCollector {
            id: batOut

            onStreamFinished: root.parseBattery(String(batOut.text))
        }
    }

    function parseBattery(text: string): void {
        const lines = text.split("\n");
        for (let i = 0; i < lines.length; i++) {
            const eq = lines[i].indexOf("=");
            if (eq < 0)
                continue;
            const key = lines[i].slice(0, eq);
            const val = lines[i].slice(eq + 1).trim();
            if (val === "")
                continue;
            //  energy_* and power_now are microwatt-hours and microwatts.
            if (key === "name")
                root.batName = val;
            else if (key === "cycle_count")
                root.cycleCount = parseInt(val, 10);
            else if (key === "energy_full")
                root.energyFullWh = parseInt(val, 10) / 1000000;
            else if (key === "energy_full_design")
                root.energyDesignWh = parseInt(val, 10) / 1000000;
            else if (key === "power_now")
                root.powerW = parseInt(val, 10) / 1000000;
        }
    }
}
