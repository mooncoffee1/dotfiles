pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Counted subscribers: no polling while all popups are closed.
    property int watchers: 0
    readonly property bool active: root.watchers > 0
    function watch(): void { root.watchers += 1; }
    function unwatch(): void { root.watchers = Math.max(0, root.watchers - 1); }

    function poll(): void {
        if (root.active && !reader.running)
            reader.running = true;
    }

    Timer {
        interval: 2000
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: root.poll()
    }

    function fields(text: string): var {
        const raw = ({});
        for (const line of text.split("\n")) {
            const eq = line.indexOf("=");
            if (eq > 0 && line.slice(eq + 1).trim() !== "")
                raw[line.slice(0, eq)] = line.slice(eq + 1).trim();
        }
        return raw;
    }

    property string batName: ""
    readonly property string batPath: root.batName !== "" ? "/sys/class/power_supply/" + root.batName : ""
    property bool found: false
    property int keysRead: 0
    property int cycleCount: -1
    property real energyFullWh: 0
    property real energyDesignWh: 0
    property real healthPercent: 0
    property real powerNowW: 0
    property bool powerValid: false
    // Compatibility for callers of the previous service. This is now live.
    readonly property real powerW: root.powerNowW

    onActiveChanged: if (root.active) root.powerValid = false
    function refresh(): void { root.poll(); }

    function parseBattery(text: string): void {
        const raw = root.fields(text);
        root.found = raw.end === "1";
        root.keysRead = Object.keys(raw).length - (root.found ? 1 : 0);
        root.batName = raw.name ?? "";
        const cycles = Number(raw.cycle_count);
        root.cycleCount = Number.isFinite(cycles) && cycles >= 0 ? cycles : -1;
        const micro = k => raw[k] === undefined ? NaN : Number(raw[k]) / 1000000;
        const volts = micro("voltage_now");
        const nominal = micro("voltage_min_design") > 0 ? micro("voltage_min_design") : volts;
        const ef = micro("energy_full"), ed = micro("energy_full_design");
        const cf = micro("charge_full"), cd = micro("charge_full_design");
        root.energyFullWh = ef > 0 ? ef : (cf > 0 && nominal > 0 ? cf * nominal : 0);
        root.energyDesignWh = ed > 0 ? ed : (cd > 0 && nominal > 0 ? cd * nominal : 0);
        root.healthPercent = ef > 0 && ed > 0 ? ef / ed * 100
            : cf > 0 && cd > 0 ? cf / cd * 100 : 0;
        const direct = micro("power_now");
        const current = micro("current_now");
        const watts = Number.isFinite(direct) ? Math.abs(direct)
            : Number.isFinite(current) && volts > 0 ? Math.abs(current * volts) : NaN;
        root.powerValid = root.found && Number.isFinite(watts);
        root.powerNowW = root.powerValid ? watts : 0;
    }

    Process {
        id: reader
        command: ["sh", "-c",
            "for d in /sys/class/power_supply/*; do\n"
          + "    [ -r \"$d/type\" ] && IFS= read -r type < \"$d/type\" || continue\n"
          + "    [ \"$type\" = Battery ] || continue\n"
          + "    if [ -r \"$d/scope\" ]; then\n"
          + "        IFS= read -r scope < \"$d/scope\"\n"
          + "        [ \"$scope\" = Device ] && continue\n"
          + "    fi\n"
          + "    if [ -r \"$d/present\" ]; then\n"
          + "        IFS= read -r present < \"$d/present\"\n"
          + "        [ \"$present\" = 0 ] && continue\n"
          + "    fi\n"
          + "    printf 'name=%s\\n' \"${d##*/}\"\n"
          + "    for k in cycle_count energy_full energy_full_design charge_full charge_full_design voltage_min_design voltage_now power_now current_now; do\n"
          + "        [ -r \"$d/$k\" ] && IFS= read -r val < \"$d/$k\" && printf '%s=%s\\n' \"$k\" \"$val\"\n"
          + "    done\n"
          + "    printf 'end=1\\n'\n"
          + "    break\n"
          + "done\n"]
        stdout: StdioCollector {
            id: output
            onStreamFinished: if (root.active) root.parseBattery(String(output.text))
        }
    }
}
