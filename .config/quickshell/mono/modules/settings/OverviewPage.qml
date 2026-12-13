//  mono :: settings / overview
//
//  What this machine is and what it is doing. The live readings come from
//  SysInfo, which only polls while something is watching - this page
//  takes a watch while it exists and gives it back when it is gone.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.config
import qs.components
import qs.services

Item {
    id: page

    Component.onCompleted: SysInfo.watch()
    Component.onDestruction: SysInfo.unwatch()

    readonly property var monitor: Hyprland.focusedMonitor?.lastIpcObject ?? ({})

    readonly property string displayText: {
        const w = Number(page.monitor.width ?? 0);
        const h = Number(page.monitor.height ?? 0);
        return w > 0 && h > 0 ? w + " x " + h : "unknown";
    }

    readonly property string refreshText: {
        const r = Number(page.monitor.refreshRate ?? 0);
        return r > 0 ? r.toFixed(0) + " Hz" : "unknown";
    }

    readonly property string scaleText: {
        const s = Number(page.monitor.scale ?? 0);
        return s > 0 ? s.toFixed(2) + "x" : "unknown";
    }

    property string host: "unknown"
    property string cpu: "unknown"

    FileView {
        path: "/etc/hostname"
        printErrors: false
        Component.onCompleted: reload()
        onLoaded: {
            const t = String(text()).trim();
            if (t !== "")
                page.host = t;
        }
    }

    //  /proc/cpuinfo repeats the model once per thread; the first is
    //  enough, and reading the whole file to take one line is still
    //  cheaper than shelling out to lscpu.
    FileView {
        path: "/proc/cpuinfo"
        printErrors: false
        Component.onCompleted: reload()
        onLoaded: {
            const lines = String(text()).split("\n");
            for (let i = 0; i < lines.length; i++) {
                if (lines[i].indexOf("model name") !== 0)
                    continue;
                const value = lines[i].split(":")[1] ?? "";
                const name = value.trim()
                    .replace(/\(R\)|\(TM\)/g, "")
                    .replace(/ CPU.*$/, "")
                    .replace(/\s+/g, " ")
                    .trim();
                if (name !== "")
                    page.cpu = name;
                return;
            }
        }
    }

    Flickable {
        anchors.fill: parent
        contentHeight: body.implicitHeight + 48
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: body

            x: 16
            y: 18
            width: parent.width - 32
            spacing: 22

            MonoText {
                text: "system overview"
                color: Theme.fgDim
                font.letterSpacing: 1
            }

            Column {
                width: parent.width
                spacing: 2

                InfoRow { key: "host";       value: page.host }
                InfoRow { key: "compositor"; value: "Hyprland" }
                InfoRow { key: "processor";  value: page.cpu }
                InfoRow {
                    key: "memory"
                    value: SysInfo.memTotalKb > 0 ? SysInfo.human(SysInfo.memTotalKb) : "unknown"
                }
                InfoRow { key: "display";      value: page.displayText }
                InfoRow { key: "refresh rate"; value: page.refreshText }
                InfoRow { key: "scale";        value: page.scaleText }
                InfoRow { key: "uptime";       value: SysInfo.uptimeText }
            }

            Rectangle { width: parent.width; height: 1; color: Theme.border }

            MonoText {
                text: "resource monitor"
                color: Theme.fgDim
                font.letterSpacing: 1
            }

            Column {
                width: parent.width
                spacing: 8

                SegmentMeter {
                    width: parent.width
                    animate: true
                    value: SysInfo.memRatio
                    label: SysInfo.memPercent + "%"
                    widest: "100%"
                    fill: SysInfo.memRatio > 0.9 ? Theme.urgent : Theme.fg
                }

                InfoRow {
                    key: "memory in use"
                    value: SysInfo.memTotalKb > 0
                        ? SysInfo.human(SysInfo.memUsedKb) + " of " + SysInfo.human(SysInfo.memTotalKb)
                        : "unknown"
                }

                InfoRow {
                    key: "load average"
                    value: SysInfo.load1.toFixed(2) + "  ·  " + SysInfo.load5.toFixed(2)
                }

                InfoRow {
                    key: "cpu temperature"
                    value: SysInfo.hasTemp ? SysInfo.tempC + "°C" : "no sensor"
                }
            }

            //  Per-core load and disk activity belong with the process
            //  list, not here - that is the task manager panel.
            MonoText {
                width: parent.width
                text: "cpu and disk activity arrive with the system panel"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }
    }
}
