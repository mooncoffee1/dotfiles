//  mono :: settings / notifications
//
//  The first panel that changes the shell rather than the system. Every
//  control writes one key into Prefs; Config reads it back with its own
//  value as the fallback, so "reset" removes the key rather than writing
//  the default in - change a default in Config later and anyone who
//  pressed reset actually gets it.

import QtQuick
import qs.config
import qs.components
import qs.services

Item {
    id: page

    //  ---- a number you step ------------------------------------------------
    component Stepper: Item {
        id: stepper

        property string caption: ""
        property string note: ""
        property string key: ""
        property int value: 0
        property int step: 1
        property int minimum: 0
        property int maximum: 100
        property string suffix: ""

        width: parent ? parent.width : 0
        implicitHeight: 46
        height: implicitHeight

        function apply(v: int): void {
            Prefs.set(stepper.key, Math.max(stepper.minimum, Math.min(stepper.maximum, v)));
        }

        MonoText {
            id: cap

            x: 2
            anchors.top: parent.top
            anchors.topMargin: 2
            text: stepper.caption
            color: Theme.fgDim
        }

        MonoText {
            anchors.left: cap.left
            anchors.right: parent.right
            anchors.top: cap.bottom
            anchors.topMargin: 2
            wrapMode: Text.Wrap
            text: stepper.note
            color: Theme.fgFaint
            font.pixelSize: Config.fontSmall
            visible: text !== ""
        }

        Row {
            anchors.right: parent.right
            anchors.rightMargin: 2
            anchors.top: parent.top
            spacing: 6

            Action {
                label: "-"
                onActivated: stepper.apply(stepper.value - stepper.step)
            }

            Rectangle {
                width: 74
                height: 22
                color: "transparent"
                border.width: 1
                border.color: Theme.border

                MonoText {
                    anchors.centerIn: parent
                    text: stepper.value + stepper.suffix
                    color: Theme.fg
                    font.pixelSize: Config.fontSmall
                }

                MouseArea {
                    anchors.fill: parent
                    onWheel: wheel => stepper.apply(
                        stepper.value + (wheel.angleDelta.y > 0 ? stepper.step : -stepper.step))
                }
            }

            Action {
                label: "+"
                onActivated: stepper.apply(stepper.value + stepper.step)
            }

            Action {
                label: "reset"
                dim: !Prefs.has(stepper.key)
                onActivated: Prefs.clear(stepper.key)
            }
        }
    }

    //  ---- a thing that is on or off ----------------------------------------
    component Switch: Item {
        id: toggle

        property string caption: ""
        property string note: ""
        property string key: ""
        property bool value: false

        width: parent ? parent.width : 0
        implicitHeight: 46
        height: implicitHeight

        MonoText {
            id: toggleCap

            x: 2
            anchors.top: parent.top
            anchors.topMargin: 2
            text: toggle.caption
            color: Theme.fgDim
        }

        MonoText {
            anchors.left: toggleCap.left
            anchors.right: parent.right
            anchors.top: toggleCap.bottom
            anchors.topMargin: 2
            wrapMode: Text.Wrap
            text: toggle.note
            color: Theme.fgFaint
            font.pixelSize: Config.fontSmall
            visible: text !== ""
        }

        Row {
            anchors.right: parent.right
            anchors.rightMargin: 2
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

    Flickable {
        id: flick

        anchors.fill: parent
        contentHeight: body.implicitHeight + 48
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: body

            x: 16
            y: 16
            width: parent.width - 36
            spacing: 18

            Item {
                width: parent.width
                height: heading.implicitHeight

                SectionHead {
                    id: heading

                    anchors.left: parent.left
                    anchors.right: headingRight.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: "notifications"
                }

                Row {
                    id: headingRight

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Action {
                        label: "do not disturb"
                        lit: Notifs.dnd
                        onActivated: Notifs.toggleDnd()
                    }
                }
            }

            Stepper {
                caption: "time on screen"
                note: "how long a popup stays before it retires to the centre"
                key: "notifTimeout"
                value: Config.notifTimeout
                step: 500
                minimum: 1000
                maximum: 30000
                suffix: " ms"
            }

            Stepper {
                caption: "popups at once"
                note: "a burst past this stacks up out of sight, not on screen"
                key: "notifMaxVisible"
                value: Config.notifMaxVisible
                minimum: 1
                maximum: 12
            }

            Stepper {
                caption: "history kept"
                note: "rows in the centre, oldest dropped first"
                key: "notifHistoryMax"
                value: Config.notifHistoryMax
                step: 10
                minimum: 10
                maximum: 500
            }

            Rectangle { width: parent.width; height: 1; color: Theme.border }

            Switch {
                caption: "countdown bar"
                note: "the thin line along the bottom of a popup"
                key: "notifShowProgress"
                value: Config.notifShowProgress
            }

            Switch {
                caption: "pause on hover"
                note: "stop the countdown while the pointer is over a popup"
                key: "notifPauseOnHover"
                value: Config.notifPauseOnHover
            }

            Switch {
                caption: "do not disturb mutes alert sounds"
                note: "only streams that mark themselves as alerts - not an app's own audio"
                key: "dndMutesEventSounds"
                value: Config.dndMutesEventSounds
            }

            Rectangle { width: parent.width; height: 1; color: Theme.border }

            Item {
                width: parent.width
                height: 26

                MonoText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "history"
                    color: Theme.fgDim
                    font.letterSpacing: 1
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    MonoText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Notifs.history.length + " kept  ·  " + Notifs.unread + " unread"
                        color: Theme.fgFaint
                        font.pixelSize: Config.fontSmall
                    }

                    Action {
                        label: "clear"
                        onActivated: {
                            Notifs.dismissAll();
                            Notifs.clearHistory();
                        }
                    }
                }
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
