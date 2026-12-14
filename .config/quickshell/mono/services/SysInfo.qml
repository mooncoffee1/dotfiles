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

    property int memTotalKb: 0
    property int memAvailableKb: 0
    readonly property int memUsedKb: Math.max(0, root.memTotalKb - root.memAvailableKb)
    readonly property real memRatio: root.memTotalKb > 0 ? root.memUsedKb / root.memTotalKb : 0
    property real load1: 0
    property real load5: 0
    property int uptimeSec: 0
    property string tempPath: ""
    property int tempMilli: -1
    readonly property int tempC: root.tempMilli >= 0 ? Math.round(root.tempMilli / 1000) : -1
    readonly property bool hasTemp: root.tempMilli >= 0

    function human(kb: int): string {
        const mb = kb / 1024;
        if (mb < 1024) return Math.round(mb) + "M";
        const gb = mb / 1024;
        return (gb >= 10 ? Math.round(gb) : Math.round(gb * 10) / 10) + "G";
    }

    onActiveChanged: if (root.active) {
        root.tempMilli = -1;
    }

    function parseReadings(text: string): void {
        const raw = root.fields(text);
        const t = Number(raw.temp);
        root.tempMilli = Number.isFinite(t) && t >= 0 && t <= 150000 ? t : -1;
        root.tempPath = raw.path ?? "";
        root.memTotalKb = Number(raw.MemTotal) || 0;
        root.memAvailableKb = Number(raw.MemAvailable) || 0;
        root.load1 = Number(raw.load1) || 0;
        root.load5 = Number(raw.load5) || 0;
        root.uptimeSec = Math.floor(Number(raw.uptime) || 0);
    }

    Process {
        id: reader
        command: ["sh", "-c",
            "emit_temp() {\n"
          + "    [ -r \"$1\" ] && IFS= read -r value < \"$1\" || return 1\n"
          + "    case \"$value\" in ''|*[!0-9]*) return 1;; esac\n"
          + "    [ \"$value\" -le 150000 ] || return 1\n"
          + "    printf 'temp=%s\\npath=%s\\n' \"$value\" \"$1\"\n"
          + "}\n"
          + "# Prefer labelled package sensors; do not report NVMe, GPU or ACPI as CPU.\n"
          + "found=0\n"
          + "for h in /sys/class/hwmon/hwmon*; do\n"
          + "    [ -r \"$h/name\" ] && IFS= read -r name < \"$h/name\" || continue\n"
          + "    case \"$name\" in coretemp|k10temp|zenpower|cpu_thermal) ;; *) continue;; esac\n"
          + "    for l in \"$h\"/temp*_label; do\n"
          + "        [ -r \"$l\" ] && IFS= read -r label < \"$l\" || continue\n"
          + "        case \"$label\" in 'Package id '*|Tdie|Tctl) if emit_temp \"${l%_label}_input\"; then found=1; break 2; fi;; esac\n"
          + "    done\n"
          + "done\n"
          + "if [ \"$found\" = 0 ]; then\n"
          + "    for z in /sys/class/thermal/thermal_zone*; do\n"
          + "        [ -r \"$z/type\" ] && IFS= read -r type < \"$z/type\" || continue\n"
          + "        case \"$type\" in x86_pkg_temp|cpu_thermal|cpu-thermal|cpu-thermal-zone) if emit_temp \"$z/temp\"; then found=1; break; fi;; esac\n"
          + "    done\n"
          + "fi\n"
          + "if [ \"$found\" = 0 ]; then\n"
          + "    for h in /sys/class/hwmon/hwmon*; do\n"
          + "        [ -r \"$h/name\" ] && IFS= read -r name < \"$h/name\" || continue\n"
          + "        case \"$name\" in coretemp|k10temp|zenpower|cpu_thermal) if emit_temp \"$h/temp1_input\"; then break; fi;; esac\n"
          + "    done\n"
          + "fi\n"
          + "while read -r key value rest; do\n"
          + "    case \"$key\" in MemTotal:|MemAvailable:) printf '%s=%s\\n' \"${key%:}\" \"$value\";; esac\n"
          + "    [ \"$key\" = MemAvailable: ] && break\n"
          + "done < /proc/meminfo\n"
          + "read -r l1 l5 rest < /proc/loadavg && printf 'load1=%s\\nload5=%s\\n' \"$l1\" \"$l5\"\n"
          + "read -r up rest < /proc/uptime && printf 'uptime=%s\\n' \"$up\"\n"]
        stdout: StdioCollector {
            id: output
            onStreamFinished: if (root.active) root.parseReadings(String(output.text))
        }
    }
}
