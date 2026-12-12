pragma Singleton

//  mono :: the readings UPower does not give us
//
//  Cycle count, design capacity and the charge threshold live in sysfs, not
//  on the UPower device. Read in one shot by a single sh call, and only
//  while the power popup is actually open - the same rule SysInfo follows.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    //  Set by the popup. Nothing is read while this is false.
    property bool active: false

    property string batName: ""
    property int cycleCount: -1
    property real energyFullWh: 0
    property real energyDesignWh: 0
    property real powerW: 0
    property int chargeLimit: -1
    //  The threshold is root-owned unless a udev rule hands it over, so the
    //  picker has to know whether writing it can work before offering to.
    property bool limitWritable: false

    readonly property real healthPercent: root.energyDesignWh > 0
        ? (root.energyFullWh / root.energyDesignWh) * 100
        : 0

    function refresh(): void {
        battery.running = true;
    }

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
          + 'for k in cycle_count energy_full energy_full_design power_now '
          + 'charge_control_end_threshold; do '
          + '[ -r "$d/$k" ] && echo "$k=$(cat "$d/$k" 2>/dev/null)"; done; '
          + 'if [ -w "$d/charge_control_end_threshold" ]; '
          + 'then echo writable=1; else echo writable=0; fi; break; done']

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
            else if (key === "charge_control_end_threshold")
                root.chargeLimit = parseInt(val, 10);
            else if (key === "writable")
                root.limitWritable = val === "1";
        }
    }

    function setChargeLimit(percent: int): void {
        if (root.batName === "" || !root.limitWritable)
            return;
        const path = "/sys/class/power_supply/" + root.batName
            + "/charge_control_end_threshold";
        limitWriter.command = ["sh", "-c", 'printf %s "$1" > "$2"',
            "mono-charge-limit", String(percent), path];
        limitWriter.running = true;
    }

    //  Middle-click on the battery steps through the offered thresholds.
    //  An unknown current value starts from the first one.
    function cycleChargeLimit(options: var): void {
        if (!root.limitWritable || !options || options.length === 0)
            return;
        const i = options.indexOf(root.chargeLimit);
        root.setChargeLimit(options[(i + 1) % options.length]);
    }

    Process {
        id: limitWriter

        stderr: SplitParser { onRead: line => console.warn("charge limit:", line) }

        onExited: (code, status) => root.refresh()
    }
}
