//  mono :: settings / system
//
//  What mission-center and gnome-system-monitor were for.
//
//  The process table comes from one `ps` every two seconds rather than
//  from walking /proc in QML, and only while this page is on screen.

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

    component ProcRow: Rectangle {
        id: proc

        required property var entry

        width: parent ? parent.width : 0
        height: 28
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
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: proc.entry.name
            color: Theme.fgDim
        }

        MonoText {
            id: numbers

            anchors.right: buttons.left
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            text: proc.entry.cpu.toFixed(1) + " " + proc.entry.mem.toFixed(1)
            color: proc.entry.cpu >= 20 ? Theme.fg : Theme.fgFaint
            font.family: Config.fontMono
            font.pixelSize: Config.fontSmall
            font.letterSpacing: 0
        }

        Row {
            id: buttons

            anchors.right: parent.right
            anchors.rightMargin: 2
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            //  Only on the row under the pointer, or the table is a wall
            //  of buttons and every one of them closes something.
            visible: hover.hovered || page.confirming === proc.entry.pid

            Action {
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
                label: "force"
                visible: page.confirming === proc.entry.pid

                onActivated: {
                    Procs.kill(proc.entry.pid, true);
                    page.confirming = -1;
                }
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
            spacing: 18

            MonoText {
                text: "resources"
                color: Theme.fgDim
                font.letterSpacing: 1
            }

            Column {
                width: parent.width
                spacing: 8

                SegmentMeter {
                    width: parent.width
                    animate: true
                    value: Procs.cpuRatio
                    label: "cpu " + Procs.cpuPercent + "%"
                    widest: "cpu 100%"
                    fill: Procs.cpuRatio > 0.85 ? Theme.urgent : Theme.fg
                }

                SegmentMeter {
                    width: parent.width
                    animate: true
                    value: SysInfo.memRatio
                    label: "ram " + SysInfo.memPercent + "%"
                    widest: "cpu 100%"
                    fill: SysInfo.memRatio > 0.9 ? Theme.urgent : Theme.fg
                }

                SegmentMeter {
                    width: parent.width
                    animate: true
                    value: Procs.diskRatio
                    label: "ssd " + Math.round(Procs.diskRatio * 100) + "%"
                    widest: "cpu 100%"
                    fill: Procs.diskRatio > 0.9 ? Theme.urgent : Theme.fg
                }
            }

            Column {
                width: parent.width
                spacing: 2

                InfoRow {
                    key: "memory in use"
                    value: SysInfo.memTotalKb > 0
                        ? SysInfo.human(SysInfo.memUsedKb) + " of " + SysInfo.human(SysInfo.memTotalKb)
                        : "unknown"
                }

                InfoRow {
                    key: "disk in use"
                    value: Procs.diskText !== "" ? Procs.diskText : "unknown"
                }

                InfoRow {
                    key: "load average"
                    value: SysInfo.load1.toFixed(2) + "  ·  " + SysInfo.load5.toFixed(2)
                }

                InfoRow {
                    key: "cpu temperature"
                    value: SysInfo.hasTemp ? SysInfo.tempC + "°C" : "no sensor"
                }

                InfoRow { key: "uptime"; value: SysInfo.uptimeText }
            }

            Rectangle { width: parent.width; height: 1; color: Theme.border }

            Item {
                width: parent.width
                height: procHeading.implicitHeight

                MonoText {
                    id: procHeading

                    text: "processes"
                    color: Theme.fgDim
                    font.letterSpacing: 1
                }

                MonoText {
                    anchors.right: parent.right
                    text: "heaviest first  ·  end asks twice"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }
            }

            Column {
                width: parent.width
                spacing: 0

                Repeater {
                    model: Procs.list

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
}
