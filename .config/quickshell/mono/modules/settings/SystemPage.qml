//  mono :: settings / system
//
//  What mission-center and gnome-system-monitor were for.
//
//  Everything here is driven by Procs, which polls only while something
//  is watching it - this page takes a watch while it exists, and the
//  panel destroys the page the moment it is closed or you move off it.
//  The history below lives here for the same reason: closing the panel
//  throws it away rather than leaving a chart updating behind it.

import QtQuick
import qs.config
import qs.components
import qs.services

Item {
    id: page

    Component.onCompleted: {
        Procs.watch();
        SysInfo.watch();
    }

    Component.onDestruction: {
        Procs.unwatch();
        SysInfo.unwatch();
    }

    property int confirming: -1
    property string sortBy: "cpu"
    property bool descending: true

    //  One push per poll, because that is what changes. Pushing on a
    //  binding that fires more often would stretch the history over a
    //  shorter time without saying so.
    Connections {
        target: Procs

        function onListChanged() {
            cpuSpark.push(Procs.cpuRatio);
            ramSpark.push(SysInfo.memRatio);
        }
    }

    readonly property var sorted: {
        const out = Procs.list.slice();
        const key = page.sortBy;
        out.sort((a, b) => {
            let d = 0;
            if (key === "name")
                d = String(a.name).localeCompare(String(b.name));
            else if (key === "pid")
                d = a.pid - b.pid;
            else
                d = (a[key] ?? 0) - (b[key] ?? 0);
            return page.descending ? -d : d;
        });
        return out;
    }

    function heat(ratio: real): color {
        if (!Config.meterColorCoded)
            return Theme.fg;
        if (ratio >= 0.85)
            return Theme.urgent;
        if (ratio >= 0.6)
            return Theme.bad;
        if (ratio >= 0.25)
            return Theme.fg;
        return Theme.good;
    }

    function tempColour(c: int): color {
        if (!Config.meterColorCoded)
            return Theme.fgDim;
        if (c >= 85)
            return Theme.urgent;
        if (c >= 70)
            return Theme.bad;
        if (c >= 50)
            return Theme.fg;
        return Theme.good;
    }

    function pick(key: string): void {
        if (page.sortBy === key)
            page.descending = !page.descending;
        else {
            page.sortBy = key;
            //  Names read better A to Z; numbers read better biggest
            //  first, which is the whole reason you opened this.
            page.descending = key !== "name";
        }
    }

    function arrow(key: string): string {
        if (page.sortBy !== key)
            return "";
        return page.descending ? "v" : "^";
    }

    component ProcRow: Rectangle {
        id: proc

        required property var entry

        width: parent ? parent.width : 0
        height: 26
        color: hover.hovered ? Theme.surface : "transparent"

        HoverHandler { id: hover }

        MonoText {
            id: pid

            x: 2
            anchors.verticalCenter: parent.verticalCenter
            width: 46
            text: String(proc.entry.pid)
            color: Theme.fgFaint
            font.family: Config.fontMono
            font.pixelSize: Config.fontSmall
            font.letterSpacing: 0
        }

        MonoText {
            anchors.left: pid.right
            anchors.right: numbers.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: proc.entry.name
            color: Theme.fgDim
            visible: !hover.hovered && page.confirming !== proc.entry.pid
        }

        MonoText {
            id: numbers

            anchors.right: parent.right
            anchors.rightMargin: 2
            anchors.verticalCenter: parent.verticalCenter
            text: proc.entry.cpu.toFixed(1) + "  " + proc.entry.mem.toFixed(1)
            color: page.heat(proc.entry.cpu / 100)
            font.family: Config.fontMono
            font.pixelSize: Config.fontSmall
            font.letterSpacing: 0
            visible: !hover.hovered && page.confirming !== proc.entry.pid
        }

        Row {
            anchors.left: pid.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            visible: hover.hovered || page.confirming === proc.entry.pid

            MonoText {
                anchors.verticalCenter: parent.verticalCenter
                width: 120
                elide: Text.ElideRight
                text: proc.entry.name
                color: Theme.fg
            }

            Action {
                anchors.verticalCenter: parent.verticalCenter
                label: page.confirming === proc.entry.pid ? "sure?" : "end"
                lit: page.confirming === proc.entry.pid

                onActivated: {
                    if (page.confirming === proc.entry.pid) {
                        Procs.kill(proc.entry.pid, false);
                        page.confirming = -1;
                    } else {
                        page.confirming = proc.entry.pid;
                    }
                }
            }

            Action {
                anchors.verticalCenter: parent.verticalCenter
                label: "force"
                visible: page.confirming === proc.entry.pid

                onActivated: {
                    Procs.kill(proc.entry.pid, true);
                    page.confirming = -1;
                }
            }
        }
    }

    component SortTab: Action {
        property string key: ""

        label: (page.sortBy === key ? page.arrow(key) + " " : "") + key
        lit: page.sortBy === key

        onActivated: page.pick(key)
    }

    Flickable {
        id: flick

        anchors.fill: parent
        contentHeight: body.implicitHeight + 40
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: body

            x: 16
            y: 16
            width: parent.width - 36
            spacing: 14

            SectionHead {
                text: "load"
                trailing: SysInfo.hasTemp ? SysInfo.tempC + "°C" : ""
                trailingColor: page.tempColour(SysInfo.tempC)
            }

            Column {
                width: parent.width
                spacing: 10

                Column {
                    width: parent.width
                    spacing: 1

                    SegmentMeter {
                        width: parent.width
                        animate: true
                        value: Procs.cpuRatio
                        label: "cpu " + Procs.cpuPercent + "%"
                        widest: "cpu 100%"
                        fill: page.heat(Procs.cpuRatio)
                    }

                    Sparkline {
                        id: cpuSpark

                        width: parent.width
                        fill: page.heat(Procs.cpuRatio)
                    }
                }

                Column {
                    width: parent.width
                    spacing: 1

                    SegmentMeter {
                        width: parent.width
                        animate: true
                        value: SysInfo.memRatio
                        label: "ram " + SysInfo.memPercent + "%"
                        widest: "cpu 100%"
                        fill: page.heat(SysInfo.memRatio)
                    }

                    Sparkline {
                        id: ramSpark

                        width: parent.width
                        fill: page.heat(SysInfo.memRatio)
                    }
                }

                SegmentMeter {
                    width: parent.width
                    animate: true
                    value: Procs.diskRatio
                    label: "ssd " + Math.round(Procs.diskRatio * 100) + "%"
                    widest: "cpu 100%"
                    fill: page.heat(Procs.diskRatio)
                }
            }

            Column {
                width: parent.width
                spacing: 2

                InfoRow {
                    key: "memory"
                    value: SysInfo.memTotalKb > 0
                        ? SysInfo.human(SysInfo.memUsedKb) + " of " + SysInfo.human(SysInfo.memTotalKb)
                        : "unknown"
                }

                InfoRow {
                    key: "disk"
                    value: Procs.diskText !== "" ? Procs.diskText : "unknown"
                }

                InfoRow {
                    key: "load average"
                    value: SysInfo.load1.toFixed(2) + "  ·  " + SysInfo.load5.toFixed(2)
                }
            }

            SectionHead {
                text: "processes"
                trailing: String(Procs.list.length)
            }

            Row {
                spacing: 6

                MonoText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "sort"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }

                SortTab { key: "cpu" }
                SortTab { key: "mem" }
                SortTab { key: "name" }
                SortTab { key: "pid" }
            }

            Item {
                width: parent.width
                height: 14

                MonoText {
                    x: 48
                    text: "process"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }

                MonoText {
                    anchors.right: parent.right
                    anchors.rightMargin: 2
                    text: "cpu  mem"
                    color: Theme.fgFaint
                    font.family: Config.fontMono
                    font.pixelSize: Config.fontSmall
                    font.letterSpacing: 0
                }
            }

            Column {
                width: parent.width
                spacing: 0

                Repeater {
                    model: page.sorted

                    ProcRow {
                        required property var modelData

                        entry: modelData
                    }
                }
            }

            MonoText {
                text: Procs.ready ? "nothing to show" : "reading…"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
                visible: Procs.list.length === 0
            }
        }
    }

    ScrollRail {
        anchors.right: parent.right
        anchors.rightMargin: 4
        anchors.top: parent.top
        anchors.topMargin: 8
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        target: flick
    }
}
