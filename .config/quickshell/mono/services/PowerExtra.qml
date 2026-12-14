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

    //  Whether the probe found a battery at all, and how many of its
    //  files were readable - so a panel can tell "no battery" apart from
    //  "a battery that does not report this".
    property bool found: false
    property int keysRead: 0
    property int cycleCount: -1
    property real energyFullWh: 0
    property real energyDesignWh: 0
    //  The smoothed draw, which is the only one worth showing. The raw
    //  value from the EC is an instantaneous sample and it swings by a
    //  factor of two between one read and the next - 7 W and 14 W two
    //  seconds apart on the same idle machine. A single sample is a coin
    //  flip, so this is the mean of the last few.
    property real powerW: 0

    //  The latest raw reading, kept for anything that genuinely wants
    //  the instant rather than the trend.
    property real powerNowW: 0

    property var powerSamples: []

    function pushPower(w: real): void {
        if (!(w > 0)) {
            root.powerNowW = 0;
            return;
        }
        root.powerNowW = w;
        const s = root.powerSamples.slice();
        s.push(w);
        //  Five samples at two seconds is a ten-second mean: long enough
        //  to settle, short enough to follow the machine waking up.
        while (s.length > 5)
            s.shift();
        root.powerSamples = s;
        let total = 0;
        for (let i = 0; i < s.length; i++)
            total += s[i];
        root.powerW = total / s.length;
    }
    readonly property real healthPercent: root.energyDesignWh > 0
        ? (root.energyFullWh / root.energyDesignWh) * 100
        : 0

    //  The one-shot read: the battery's name, its capacity figures, its
    //  cycle count. None of that changes while you are looking at it.
    function refresh(): void {
        battery.running = true;
    }

    //  The live read, and the reason this file was rewritten. A Process
    //  told to run again does not produce a second reading here - the
    //  draw was whatever it had been at startup, for ever - so the
    //  changing values are read the way SysInfo reads the cpu
    //  temperature, which demonstrably works: a FileView reloaded on
    //  each tick.
    readonly property string batPath: root.batName !== ""
        ? "/sys/class/power_supply/" + root.batName : ""

    //  Which of the two shapes this battery reports in, decided once by
    //  the probe below rather than guessed at every read.
    property bool usePowerNow: false

    //  Re-reading a file means pointing the view at it again.
    //
    //  reload() is the obvious way and it does not produce a second
    //  reading here: the draw stayed at whatever it was when the shell
    //  started, for the whole session. Clearing the path and setting it
    //  back is a property change QML cannot collapse or ignore, and a
    //  FileView loads whatever its path points at. The callLater puts
    //  the two assignments in different turns of the event loop so they
    //  cannot be folded into one no-op.
    property string powerPath: ""
    property string voltPath: ""

    function poll(): void {
        if (root.batPath === "")
            return;
        root.powerPath = "";
        root.voltPath = "";
        Qt.callLater(root.aim);
    }

    function aim(): void {
        if (root.batPath === "")
            return;
        //  Voltage first, so it is already there when the current lands
        //  and the two have to be multiplied.
        root.voltPath = root.usePowerNow ? "" : root.batPath + "/voltage_now";
        root.powerPath = root.usePowerNow
            ? root.batPath + "/power_now"
            : root.batPath + "/current_now";
    }

    function microOf(s: string): real {
        const v = Number(String(s).trim());
        return Number.isFinite(v) && v > 0 ? v / 1000000 : -1;
    }

    //  One view, one reading per tick. Two of them firing would put two
    //  samples into a five-sample average and make it lie.
    FileView {
        id: powerFile

        path: root.powerPath
        printErrors: false

        onLoaded: {
            const raw = root.microOf(powerFile.text());
            if (root.usePowerNow) {
                root.pushPower(Math.max(0, raw));
                return;
            }
            const v = root.microOf(voltFile.text());
            root.pushPower(raw > 0 && v > 0 ? raw * v : 0);
        }

        //  No onLoadFailed on purpose: a read that failed says nothing
        //  about the draw, and zeroing it would hand the popup back to
        //  UPower's slow average. The last good figure stands.
    }

    FileView {
        id: voltFile

        path: root.voltPath
        printErrors: false
    }

    //  Read immediately when someone starts watching, rather than showing
    //  a zero until the first five-second tick.
    //  Starting fresh each time something opens: averaging across the
    //  minutes nobody was watching would mix in a different machine.
    onActiveChanged: {
        if (root.active) {
            root.powerSamples = [];
            root.refresh();
            root.poll();
        }
    }

    //  Two seconds, not five. The draw swings by watts as the machine
    //  works, so a five-second-old figure sitting next to a live one
    //  from anywhere else looks like a disagreement rather than what it
    //  is - two different moments. This only runs while something is
    //  watching the reading.
    Timer {
        running: root.active
        interval: 2000
        repeat: true
        triggeredOnStart: true

        onTriggered: root.poll()
    }

    Process {
        id: battery

        //  Read once at startup rather than only when asked. Nothing on
        //  screen depends on it being deferred, and every other way of
        //  triggering it has now failed to produce a reading at least
        //  once. This is the pattern SysInfo's sensor finder uses, and
        //  that one demonstrably works - the cpu temperature reads.
        running: true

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
        //  Found by type, not by name. BAT0/BAT1/BATT/CMB0 are all in
        //  use by different firmware and the kernel promises none of
        //  them; the one thing it does promise is a `type` file saying
        //  Battery. Guessing the name is why this read nothing.
        command: ["sh", "-c",
            'for d in /sys/class/power_supply/*; do '
          + '[ -r "$d/type" ] || continue; '
          + '[ "$(cat "$d/type" 2>/dev/null)" = "Battery" ] || continue; '
          + 'echo "name=${d##*/}"; '
          + 'for k in cycle_count energy_full energy_full_design energy_now power_now '
          + 'charge_full charge_full_design charge_now current_now capacity '
          + 'voltage_now voltage_min_design; do '
          + '[ -r "$d/$k" ] && echo "$k=$(cat "$d/$k" 2>/dev/null)"; done; '
          + 'echo "end=1"; break; done']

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

        //  Nothing at all came back: no power_supply entry says it is a
        //  battery, or none of them is readable. Worth saying out loud
        //  rather than letting five rows read "unknown" with no reason.
        root.found = raw["end"] !== undefined;
        root.keysRead = Object.keys(raw).length - (root.found ? 1 : 0);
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

        //  Which shape this battery reports in. Decided here, once, and
        //  the live read follows it from then on.
        const watts = micro("power_now");
        root.usePowerNow = watts > 0;
        root.poll();
    }
}
