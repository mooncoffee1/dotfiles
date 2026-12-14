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

    //  The live read.
    //
    //  Two mechanisms were tried here and neither produces a second
    //  reading: a Process told to run again, and a FileView told to
    //  reload. Both gave the value they had at startup for the rest of
    //  the session, which is why sampling faster and averaging changed
    //  nothing - there was only ever one sample.
    //
    //  This streams instead. One shell loop prints the reading every two
    //  seconds and SplitParser hands over each line as it arrives, which
    //  is how the brightness watcher has always worked. There is nothing
    //  to re-trigger, so there is nothing to fail to re-trigger.
    //
    //  It runs only while something is watching, and dies with the shell
    //  rather than being orphaned - the same setpriv guard the backlight
    //  monitor uses.
    readonly property string batPath: root.batName !== ""
        ? "/sys/class/power_supply/" + root.batName : ""

    readonly property string meterLoop:
        "d=\"$1\"; "
        + "while :; do "
        + "if [ -r \"$d/power_now\" ]; then "
        + "printf 'p %s\\n' \"$(cat \"$d/power_now\" 2>/dev/null)\"; "
        + "else "
        + "printf 'c %s %s\\n' \"$(cat \"$d/current_now\" 2>/dev/null)\" "
        + "\"$(cat \"$d/voltage_now\" 2>/dev/null)\"; "
        + "fi; "
        + "sleep 2; "
        + "done"

    readonly property string meterWrapper:
        "if command -v setpriv >/dev/null 2>&1; then "
        + "exec setpriv --pdeathsig TERM -- sh -c \"$0\" sh \"$1\"; fi; "
        + "exec sh -c \"$0\" sh \"$1\""

    function readMeter(line: string): void {
        const parts = String(line).trim().split(/\s+/);
        const micro = s => {
            const v = Number(s);
            return Number.isFinite(v) && v > 0 ? v / 1000000 : 0;
        };
        if (parts[0] === "p") {
            root.pushPower(micro(parts[1]));
        } else if (parts[0] === "c") {
            const a = micro(parts[1]);
            const v = micro(parts[2]);
            root.pushPower(a > 0 && v > 0 ? a * v : 0);
        }
    }

    Process {
        id: meter

        running: root.active && root.batPath !== ""
        command: ["sh", "-c", root.meterWrapper, root.meterLoop, root.batPath]

        stdout: SplitParser {
            onRead: line => root.readMeter(line)
        }
    }

    //  Read immediately when someone starts watching, rather than showing
    //  a zero until the first five-second tick.
    //  Starting fresh each time something opens: averaging across the
    //  minutes nobody was watching would mix in a different machine.
    onActiveChanged: {
        if (root.active) {
            //  Starting fresh: averaging across the minutes nobody was
            //  watching would mix in a different machine.
            root.powerSamples = [];
            root.refresh();
        }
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
    }
}
