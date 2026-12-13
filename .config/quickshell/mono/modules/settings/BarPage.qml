//  mono :: settings / bar
//
//  The bar itself and the workspaces in it. Shell settings, so they go
//  through Prefs; the gaps are Hyprland's, so those go through HyprConf
//  and apply to the compositor.

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.config
import qs.components
import qs.services

Item {
    id: page

    readonly property var spaces: {
        const all = Hyprland.workspaces?.values ?? [];
        const out = [];
        for (let i = 0; i < all.length; i++) {
            if ((all[i]?.id ?? -1) > 0)
                out.push(all[i]);
        }
        return out;
    }

    component Toggle: Item {
        id: toggle

        property string caption: ""
        property string note: ""
        property string key: ""
        property bool value: false

        width: parent ? parent.width : 0
        implicitHeight: Math.max(40, hint.y + hint.implicitHeight + 8)
        height: implicitHeight

        MonoText {
            id: cap

            anchors.top: parent.top
            anchors.topMargin: 3
            text: toggle.caption
            color: Theme.fgDim
        }

        MonoText {
            id: hint

            anchors.left: cap.left
            anchors.right: parent.right
            anchors.top: cap.bottom
            anchors.topMargin: 2
            wrapMode: Text.Wrap
            text: toggle.note
            color: Theme.fgFaint
            font.pixelSize: Config.fontSmall
            visible: text !== ""
        }

        Row {
            anchors.right: parent.right
            anchors.top: parent.top
            spacing: 6

            Action {
                label: toggle.value ? "on" : "off"
                lit: toggle.value
                onActivated: Prefs.set(toggle.key, !toggle.value)
            }

            Action {
                label: "reset"
                dim: !Prefs.has(toggle.key)
                onActivated: Prefs.clear(toggle.key)
            }
        }
    }

    //  Not `Number`: that is the JavaScript constructor, and a
    //  component by that name shadows it for the whole file.
    component Stepper: Item {
        id: num

        property string caption: ""
        property string key: ""
        property int value: 0
        property int step: 1
        property int minimum: 0
        property int maximum: 100
        property string suffix: ""

        width: parent ? parent.width : 0
        implicitHeight: 32
        height: implicitHeight

        MonoText {
            anchors.verticalCenter: parent.verticalCenter
            text: num.caption
            color: Theme.fgDim
        }

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Action {
                label: "-"
                onActivated: Prefs.set(num.key, Math.max(num.minimum, num.value - num.step))
            }

            Rectangle {
                width: 60
                height: 22
                color: "transparent"
                border.width: 1
                border.color: Theme.border

                MonoText {
                    anchors.centerIn: parent
                    text: num.value + num.suffix
                    color: Theme.fg
                    font.pixelSize: Config.fontSmall
                }
            }

            Action {
                label: "+"
                onActivated: Prefs.set(num.key, Math.min(num.maximum, num.value + num.step))
            }

            Action {
                label: "reset"
                dim: !Prefs.has(num.key)
                onActivated: Prefs.clear(num.key)
            }
        }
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
            spacing: 10

            SectionHead { text: "placement" }

            Toggle {
                caption: "bar at the top"
                note: "off puts it along the bottom, and every popup hangs upward instead"
                key: "barTop"
                value: Config.barTop
            }

            Stepper {
                caption: "height"
                key: "barHeight"
                value: Config.barHeight
                minimum: 20
                maximum: 48
                suffix: "px"
            }

            SectionHead { text: "contents" }

            Toggle {
                caption: "window title"
                note: "the focused window, in the middle left of the bar"
                key: "barShowTitle"
                value: Config.barShowTitle
            }

            Toggle {
                caption: "title shows the app only"
                note: "off shows the whole window title, which browsers make very long"
                key: "barTitleAppOnly"
                value: Config.barTitleAppOnly
            }

            Stepper {
                caption: "title width"
                key: "barTitleWidth"
                value: Config.barTitleWidth
                step: 20
                minimum: 120
                maximum: 900
                suffix: "px"
            }

            Toggle {
                caption: "separators"
                note: "the thin rules between groups of items"
                key: "barSeparator"
                value: Config.barSeparator
            }

            Toggle {
                caption: "hover popups"
                note: "the detail panels that hang off each item"
                key: "barPopups"
                value: Config.barPopups
            }

            SectionHead {
                text: "workspaces"
                trailing: String(page.spaces.length)
            }

            Column {
                width: parent.width
                spacing: 0

                Repeater {
                    model: page.spaces

                    Rectangle {
                        id: space

                        required property var modelData

                        readonly property bool here: space.modelData?.active ?? false

                        width: parent ? parent.width : 0
                        height: 26
                        color: hover.containsMouse ? Theme.surface : "transparent"

                        MonoText {
                            id: mark

                            x: 2
                            anchors.verticalCenter: parent.verticalCenter
                            text: space.here ? ">" : " "
                            color: Theme.fg
                            font.family: Config.fontMono
                            font.letterSpacing: 0
                        }

                        MonoText {
                            anchors.left: mark.right
                            anchors.leftMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: String(space.modelData?.name ?? space.modelData?.id ?? "")
                            color: space.here ? Theme.fg : Theme.fgDim
                        }

                        MonoText {
                            anchors.right: parent.right
                            anchors.rightMargin: 2
                            anchors.verticalCenter: parent.verticalCenter
                            text: {
                                const n = space.modelData?.toplevels?.values?.length ?? 0;
                                return n === 1 ? "1 window" : n + " windows";
                            }
                            color: Theme.fgFaint
                            font.pixelSize: Config.fontSmall
                        }

                        MouseArea {
                            id: hover

                            anchors.fill: parent
                            hoverEnabled: true

                            onClicked: Hyprland.dispatch('hl.dsp.focus({ workspace = '
                                + space.modelData.id + ' })')
                        }
                    }
                }
            }

            SectionHead { text: "gaps" }

            Row {
                spacing: 6

                Action {
                    label: "tighter"
                    onActivated: {
                        HyprConf.applyConfig("general.gaps_in", 2);
                        HyprConf.applyConfig("general.gaps_out", 4);
                    }
                }

                Action {
                    label: "normal"
                    onActivated: {
                        HyprConf.applyConfig("general.gaps_in", 5);
                        HyprConf.applyConfig("general.gaps_out", 10);
                    }
                }

                Action {
                    label: "roomy"
                    onActivated: {
                        HyprConf.applyConfig("general.gaps_in", 10);
                        HyprConf.applyConfig("general.gaps_out", 24);
                    }
                }

                Action {
                    label: "forget"
                    onActivated: HyprConf.forget()
                }
            }

            MonoText {
                width: parent.width
                wrapMode: Text.Wrap
                text: HyprConf.wired
                    ? "gaps are written to monitors.lua and survive a reboot"
                    : "gaps apply now but need " + HyprConf.requireLine + " in your config to survive a reboot"
                color: HyprConf.wired ? Theme.fgFaint : Theme.bad
                font.pixelSize: Config.fontSmall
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
