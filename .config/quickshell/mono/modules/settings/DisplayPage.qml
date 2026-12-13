//  mono :: settings / display
//
//  What wdisplays and nwg-displays were for.
//
//  Changes apply immediately through `hyprctl eval` and are written to a
//  generated monitors.lua for next time. That file does nothing until it
//  is required from your config - the banner at the top says so, with
//  the one line to add, rather than quietly forgetting everything at the
//  next reboot.

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components
import qs.services

Item {
    id: page

    property var monitors: []
    property string picking: ""

    Component.onCompleted: refresh.running = true

    function refreshSoon(): void {
        settle.restart();
    }

    Timer {
        id: settle

        interval: 600

        onTriggered: refresh.running = true
    }

    Process {
        id: refresh

        command: ["hyprctl", "monitors", "all", "-j"]

        stdout: StdioCollector {
            id: refreshOut

            onStreamFinished: {
                try {
                    const parsed = JSON.parse(String(refreshOut.text));
                    page.monitors = Array.isArray(parsed) ? parsed : [];
                } catch (e) {
                    page.monitors = [];
                }
            }
        }
    }

    function modeOf(m): string {
        const w = Number(m.width ?? 0);
        const h = Number(m.height ?? 0);
        const r = Number(m.refreshRate ?? 0);
        if (w <= 0 || h <= 0)
            return "unknown";
        return w + "x" + h + (r > 0 ? "@" + r.toFixed(2) : "");
    }

    function openModes(m): void {
        const modes = Array.isArray(m.availableModes) ? m.availableModes : [];
        const current = page.modeOf(m);
        const out = [
            { "label": "preferred", "detail": "whatever the display asks for",
              "current": false, "value": "preferred" },
            { "label": "highrr", "detail": "highest refresh rate",
              "current": false, "value": "highrr" },
            { "label": "highres", "detail": "highest resolution",
              "current": false, "value": "highres" }
        ];
        for (let i = 0; i < modes.length; i++) {
            const text = String(modes[i]);
            out.push({
                "label": text,
                "detail": "",
                //  hyprctl prints the live mode to two decimals and the
                //  mode list to three, so compare on the part before the @.
                "current": text.split("@")[0] === current.split("@")[0]
                    && text.indexOf(String(Math.floor(Number(m.refreshRate ?? 0)))) >= 0,
                "value": text
            });
        }
        page.picking = String(m.name);
        chooser.title = String(m.name) + " mode";
        chooser.items = out;
        chooser.open();
    }

    function setScale(m, value: real): void {
        HyprConf.applyMonitor(String(m.name), { "scale": Number(value.toFixed(2)) });
        page.refreshSoon();
    }

    function setTransform(m, value: int): void {
        HyprConf.applyMonitor(String(m.name), { "transform": value });
        page.refreshSoon();
    }

    component MonitorCard: Rectangle {
        id: card

        required property var mon

        width: parent ? parent.width : 0
        implicitHeight: rows.implicitHeight + 28
        height: implicitHeight
        color: "transparent"
        border.width: 1
        border.color: Theme.border

        Column {
            id: rows

            x: 16
            y: 14
            width: parent.width - 32
            spacing: 6

            Item {
                width: parent.width
                height: title.implicitHeight

                MonoText {
                    id: title

                    text: String(card.mon.name ?? "?")
                    color: Theme.fg
                }

                MonoText {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width / 2
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                    text: String(card.mon.description ?? "")
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }
            }

            InfoRow { key: "mode";     value: page.modeOf(card.mon) }
            InfoRow { key: "position"; value: (card.mon.x ?? 0) + ", " + (card.mon.y ?? 0) }
            InfoRow { key: "scale";    value: Number(card.mon.scale ?? 1).toFixed(2) + "x" }
            InfoRow {
                key: "vrr"
                value: (card.mon.vrr ?? false) ? "on" : "off"
            }

            Item {
                width: parent.width
                height: 26

                MonoText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "mode"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }

                Action {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    label: "change"
                    onActivated: page.openModes(card.mon)
                }
            }

            Item {
                width: parent.width
                height: 26

                MonoText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "scale"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Action {
                        label: "-"
                        onActivated: page.setScale(card.mon,
                            Math.max(0.5, Number(card.mon.scale ?? 1) - 0.05))
                    }

                    Action {
                        label: "auto"
                        onActivated: {
                            HyprConf.applyMonitor(String(card.mon.name), { "scale": "auto" });
                            page.refreshSoon();
                        }
                    }

                    Action {
                        label: "+"
                        onActivated: page.setScale(card.mon,
                            Math.min(3, Number(card.mon.scale ?? 1) + 0.05))
                    }
                }
            }

            Item {
                width: parent.width
                height: 26

                MonoText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "rotation"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Repeater {
                        model: [
                            { "label": "0", "value": 0 },
                            { "label": "90", "value": 1 },
                            { "label": "180", "value": 2 },
                            { "label": "270", "value": 3 }
                        ]

                        Action {
                            required property var modelData

                            label: modelData.label
                            lit: Number(card.mon.transform ?? 0) === modelData.value
                            onActivated: page.setTransform(card.mon, modelData.value)
                        }
                    }
                }
            }
        }
    }

    Flickable {
        anchors.fill: parent
        contentHeight: body.implicitHeight + 56
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: body

            x: 28
            y: 28
            width: parent.width - 56
            spacing: 18

            MonoText {
                text: "displays"
                color: Theme.fgDim
                font.letterSpacing: 1
            }

            //  The honest banner: changes are live either way, but they
            //  only survive a reboot once this is required.
            Rectangle {
                width: parent.width
                implicitHeight: wiring.implicitHeight + 24
                visible: !HyprConf.wired
                color: Theme.surface
                border.width: 1
                border.color: Theme.border

                Column {
                    id: wiring

                    x: 14
                    y: 12
                    width: parent.width - 28
                    spacing: 4

                    MonoText {
                        text: "changes apply now but will not survive a reboot"
                        color: Theme.urgent
                        font.pixelSize: Config.fontSmall
                    }

                    MonoText {
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: "add this one line to your hyprland config, next to the other requires:"
                        color: Theme.fgDim
                        font.pixelSize: Config.fontSmall
                    }

                    MonoText {
                        text: HyprConf.requireLine
                        color: Theme.fg
                        font.family: Config.fontMono
                        font.letterSpacing: 0
                        font.pixelSize: Config.fontSmall
                    }
                }
            }

            Column {
                width: parent.width
                spacing: 12

                Repeater {
                    model: page.monitors

                    MonitorCard {
                        required property var modelData

                        mon: modelData
                    }
                }
            }

            MonoText {
                text: "no monitors reported"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
                visible: page.monitors.length === 0
            }

            Item {
                width: parent.width
                height: 26

                MonoText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: HyprConf.wired ? "saved to monitors.lua" : "monitors.lua is written but not required yet"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Action {
                        label: "re-read"
                        onActivated: refresh.running = true
                    }

                    Action {
                        label: "forget all"
                        onActivated: {
                            HyprConf.forget();
                            page.refreshSoon();
                        }
                    }
                }
            }
        }
    }

    ChoiceOverlay {
        id: chooser

        anchors.fill: parent

        onChosen: value => {
            HyprConf.applyMonitor(page.picking, { "mode": String(value) });
            page.refreshSoon();
        }
    }
}
