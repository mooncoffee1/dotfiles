//  mono :: lockscreen face
//
//  The visible part of the lockscreen. One instance per screen; all of them
//  share the password and PAM state through `controller`.

import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

Item {
    id: root

    //  The Lock scope: password, errorText, busy, submit()
    required property var controller

    readonly property string user: Quickshell.env("USER") ?? ""

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
    }

    Column {
        anchors.centerIn: parent
        width: 360
        spacing: 0

        MonoText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, "HH:mm")
            color: Theme.fg
            font.pixelSize: 72
            font.weight: Font.Light
            font.letterSpacing: 2
        }

        MonoText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, "dddd dd MMMM").toLowerCase()
            color: Theme.fgDim
            font.pixelSize: Config.fontSize
            bottomPadding: 40
        }

        //  Password box
        Rectangle {
            id: box

            anchors.horizontalCenter: parent.horizontalCenter
            width: 300
            height: 38
            color: Theme.surface
            border.color: root.controller.busy ? Theme.fgDim : (root.controller.errorText !== "" ? Theme.urgent : Theme.border)
            border.width: 1

            MonoText {
                anchors.centerIn: parent
                text: "checking"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                font.letterSpacing: 2
                visible: root.controller.busy
            }

            TextInput {
                id: input

                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12

                verticalAlignment: TextInput.AlignVCenter
                font.family: Config.fontFamily
                font.pixelSize: Config.fontSize + 2
                color: Theme.fg
                echoMode: TextInput.Password
                passwordCharacter: "*"
                passwordMaskDelay: 0
                clip: true
                focus: true
                enabled: !root.controller.busy
                opacity: root.controller.busy ? 0 : 1

                onTextChanged: root.controller.password = input.text

                Keys.onReturnPressed: root.controller.submit()
                Keys.onEnterPressed: root.controller.submit()
                Keys.onEscapePressed: input.text = ""

                cursorDelegate: TextCursor { active: input.activeFocus }

                //  The controller clears the password after a failed attempt.
                Connections {
                    target: root.controller

                    function onPasswordChanged(): void {
                        if (root.controller.password === "" && input.text !== "")
                            input.text = "";
                    }
                }
            }
        }

        //  Error / hint line
        MonoText {
            anchors.horizontalCenter: parent.horizontalCenter
            topPadding: 14
            text: root.controller.errorText !== "" ? root.controller.errorText : root.user
            color: root.controller.errorText !== "" ? Theme.urgent : Theme.fgFaint
            font.pixelSize: Config.fontSmall
            font.letterSpacing: 1
        }
    }

    //  Battery, bottom right - handy to see while the lid is open and locked.
    MonoText {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 20
        anchors.bottomMargin: 16
        text: Battery.available ? "BAT " + (Battery.charging ? "+" : "") + Battery.percent : ""
        color: Theme.fgFaint
        font.pixelSize: Config.fontSmall
        visible: text !== ""
    }

    //  Keep the field focused even if focus wanders. Only ticks while focus
    //  is actually missing, so a machine sitting locked overnight is not
    //  woken twice a second for nothing.
    Timer {
        interval: 500
        running: !input.activeFocus && !root.controller.busy
        repeat: true
        onTriggered: input.forceActiveFocus()
    }
}
