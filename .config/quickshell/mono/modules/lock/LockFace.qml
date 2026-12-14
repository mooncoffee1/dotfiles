//  mono :: lockscreen face
//
//  The visible part of the lockscreen. One instance per screen; all of them
//  share the password and PAM state through `controller`.

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components
import qs.services

Item {
    id: root

    //  The Lock scope: password, errorText, busy, submit()
    required property var controller

    readonly property string user: Quickshell.env("USER") ?? ""
    property string host: Quickshell.env("HOSTNAME") ?? ""
    readonly property string identity: root.host !== "" ? root.user + "@" + root.host : root.user

    FileView {
        id: hostFile
        path: "/etc/hostname"
        blockLoading: true
        printErrors: false
        onLoaded: {
            const value = hostFile.text().trim();
            if (value !== "") root.host = value;
        }
    }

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
        width: 300
        spacing: 8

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
            color: Theme.fgFaint
            font.pixelSize: Config.fontSize
            font.weight: Font.Normal
            font.letterSpacing: 0
        }

        Item { width: 1; height: 24 }

        //  Password box
        Rectangle {
            id: box

            anchors.horizontalCenter: parent.horizontalCenter
            width: 300
            height: 38
            color: Theme.bg
            border.color: root.controller.errorText !== "" ? Theme.urgent : (input.activeFocus ? Theme.fgDim : Theme.border)
            border.width: 1

            MonoText {
                anchors.centerIn: parent
                text: "[....] checking"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                font.family: "monospace"
                font.weight: Font.Normal
                font.letterSpacing: 0
                visible: root.controller.busy
            }

            MonoInput {
                id: input

                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12

                verticalAlignment: TextInput.AlignVCenter
                font.family: Config.fontFamily
                font.pixelSize: Config.fontSize + 2
                font.weight: Font.Normal
                font.letterSpacing: 0
                color: Theme.fg
                echoMode: TextInput.Password
                passwordCharacter: "*"
                passwordMaskDelay: 0
                clip: true
                focus: true
                enabled: !root.controller.busy && !root.controller.leaving
                opacity: root.controller.busy ? 0 : 1

                onTextChanged: root.controller.password = input.text

                Keys.onReturnPressed: root.controller.submit()
                Keys.onEnterPressed: root.controller.submit()
                Keys.onEscapePressed: input.text = ""

                //  A key held as the machine suspends never gets its release
                //  event, so on resume the compositor is still repeating it
                //  and the field fills with characters nobody typed.
                //
                //  Auto-repeat has no legitimate use here: nobody's password
                //  is a held-down key. Dropping it costs nothing and makes
                //  that burst impossible.
                Keys.onPressed: event => {
                    if (event.isAutoRepeat)
                        event.accepted = true;
                }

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
            width: parent.width
            height: 28
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: root.controller.errorText !== "" ? "[!] " + root.controller.errorText.toLowerCase() : root.identity
            color: root.controller.errorText !== "" ? Theme.urgent : Theme.fgFaint
            font.pixelSize: Config.fontSmall
            font.weight: Font.Normal
            font.letterSpacing: 0
        }
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 20
        anchors.rightMargin: 20
        anchors.bottomMargin: 44
        height: 1
        color: Theme.border
    }

    MonoText {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 20
        anchors.bottomMargin: 16
        text: "locked"
        color: Theme.fgFaint
        font.pixelSize: Config.fontSmall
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
        running: !input.activeFocus && !root.controller.busy && !root.controller.leaving
        repeat: true
        onTriggered: input.forceActiveFocus()
    }

    //  Second line of defence, and good hygiene on its own: anything typed
    //  and then abandoned is wiped. If a burst does get through some other
    //  way, you come back to an empty field rather than to a screen full of
    //  asterisks you have to clear before you can start.
    //
    //  Restarted on every keystroke, so it cannot fire mid-password.
    Timer {
        id: idleWipe

        interval: 30000
        running: input.text !== "" && !root.controller.busy

        onTriggered: input.text = ""
    }

    Connections {
        target: input

        function onTextChanged() {
            if (input.text !== "")
                idleWipe.restart();
        }
    }
}
