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

        //  Two kinds of battery exist in sysfs and this only knew about
        //  one. Laptops that report ENERGY expose energy_full in
        //  microwatt-hours; laptops that report CHARGE expose charge_full
        //  in microamp-hours instead, and have no energy_* node at all.
        //  The old loop required energy_full to be readable before it
        //  would print anything, so on a charge-reporting battery it
        //  printed nothing and every row read "unknown".
        //
        //  Everything readable is dumped and the arithmetic is done in
        //  parseBattery, where it can be seen.
        command: ["sh", "-c",
            'for d in /sys/class/power_supply/BAT* /sys/class/power_supply/CMB*; do '
          + '[ -d "$d" ] || continue; '
          + '[ -r "$d/energy_full" ] || [ -r "$d/charge_full" ] || continue; '
          + 'echo "name=${d##*/}"; '
          + 'for k in cycle_count energy_full energy_full_design power_now '
          + 'charge_full charge_full_design current_now '
          + 'voltage_now voltage_min_design; do '
          + '[ -r "$d/$k" ] && echo "$k=$(cat "$d/$k" 2>/dev/null)"; done; '
          + 'break; done']

        stdout: StdioCollector {
            id: batOut

            onStreamFinished: root.parseBattery(String(batOut.text))
        }
    }

    function parseBattery(text: string): void {
        const raw = ({});
        const lines = text.split("\n");
        for (let i = 0; i < lines.length; i++) {
            const eq = lines[i].indexOf("=");
            if (eq < 0)
                continue;
            const key = lines[i].slice(0, eq);
            const val = lines[i].slice(eq + 1).trim();
            if (val !== "")
                raw[key] = val;
        }

        if (raw["name"] !== undefined)
            root.batName = raw["name"];
        root.cycleCount = raw["cycle_count"] !== undefined
            ? parseInt(raw["cycle_count"], 10) : -1;

        //  Everything in sysfs here is micro-something: microwatt-hours,
        //  microamp-hours, microvolts, microwatts, microamps.
        const micro = k => (raw[k] !== undefined ? parseInt(raw[k], 10) / 1000000 : -1);

        //  Volts, for turning amp-hours into watt-hours. The nominal
        //  design voltage is the right one for a capacity figure - the
        //  live voltage sags under load and would make the battery look
        //  like it shrank every time you opened a browser.
        const volts = micro("voltage_min_design") > 0
            ? micro("voltage_min_design") : micro("voltage_now");

        const energyFull = micro("energy_full");
        const chargeFull = micro("charge_full");
        root.energyFullWh = energyFull > 0 ? energyFull
            : (chargeFull > 0 && volts > 0 ? chargeFull * volts : 0);

        const energyDesign = micro("energy_full_design");
        const chargeDesign = micro("charge_full_design");
        root.energyDesignWh = energyDesign > 0 ? energyDesign
            : (chargeDesign > 0 && volts > 0 ? chargeDesign * volts : 0);

        //  Same again for the draw: watts directly, or amps times volts.
        const watts = micro("power_now");
        const amps = micro("current_now");
        root.powerW = watts > 0 ? watts
            : (amps > 0 && micro("voltage_now") > 0 ? amps * micro("voltage_now") : 0);
    }
}
