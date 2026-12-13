//  mono :: notification centre
//
//  Everything that arrived, including what Do Not Disturb swallowed.
//  Toggled from the bar, or with: qs -c mono ipc call notifications toggle

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import qs.config
import qs.components
import qs.services

Scope {
    id: root

    property bool isOpen: false
    property var targetScreen: null

    function toggle(): void {
        if (root.isOpen) root.close();
        else root.open();
    }

    function open(): void {
        const name = Hyprland.focusedMonitor?.name ?? "";
        root.targetScreen = Quickshell.screens[0] ?? null;
        for (const screen of Quickshell.screens) {
            if (screen.name === name) { root.targetScreen = screen; break; }
        }
        root.isOpen = true;
        Notifs.markRead();
        Qt.callLater(() => {
            if (root.isOpen) { grab.active = true; keyTarget.forceActiveFocus(); }
        });
    }

    function close(): void {
        root.isOpen = false;
        grab.active = false;
    }

    HyprlandFocusGrab {
        id: grab
        windows: [win]
        onCleared: root.close()
    }

    PanelWindow {
        id: win

        visible: root.isOpen
        screen: root.targetScreen

        WlrLayershell.namespace: "mono-notification-centre"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        Item {
            id: keyTarget
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: root.close()
            Connections {
                target: root
                function onIsOpenChanged() {
                    if (root.isOpen) keyTarget.forceActiveFocus();
                }
            }
        }

        anchors {
            top: true
            bottom: true
            right: true
        }

        //  Sits below the bar rather than under it.
        exclusionMode: ExclusionMode.Normal
        implicitWidth: Config.notifCenterWidth
        color: Theme.bg

        Rectangle {
            anchors.left: parent.left
            width: 1
            height: parent.height
            color: Theme.border
        }

        //  ---- header ----------------------------------------------------
        Item {
            id: header

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 1
            height: 46

            MonoText {
                x: 16
                anchors.verticalCenter: parent.verticalCenter
                text: "notifications"
                color: Theme.fgDim
                font.letterSpacing: 1
            }

            Row {
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                //  Do Not Disturb
                Rectangle {
                    implicitWidth: dndLabel.implicitWidth + 16
                    implicitHeight: 24
                    color: Notifs.dnd ? Theme.fg : (dndMouse.containsMouse ? Theme.surface : "transparent")
                    border.width: 1
                    border.color: Notifs.dnd ? Theme.fg : Theme.border

                    MonoText {
                        id: dndLabel

                        anchors.centerIn: parent
                        text: "dnd"
                        color: Notifs.dnd ? Theme.bg : Theme.fgDim
                        font.pixelSize: Config.fontSmall
                        font.letterSpacing: 1
                    }

                    MouseArea {
                        id: dndMouse

                        anchors.fill: parent
                        hoverEnabled: true

                        onClicked: Notifs.toggleDnd()
                    }
                }

                //  Clear history
                Rectangle {
                    implicitWidth: clearLabel.implicitWidth + 16
                    implicitHeight: 24
                    color: clearMouse.containsMouse ? Theme.surface : "transparent"
                    border.width: 1
                    border.color: Theme.border
                    opacity: Notifs.hasHistory ? 1 : 0.4

                    MonoText {
                        id: clearLabel

                        anchors.centerIn: parent
                        text: "clear"
                        color: Theme.fgDim
                        font.pixelSize: Config.fontSmall
                        font.letterSpacing: 1
                    }

                    MouseArea {
                        id: clearMouse

                        anchors.fill: parent
                        hoverEnabled: true

                        onClicked: {
                            Notifs.dismissAll();
                            Notifs.clearHistory();
                        }
                    }
                }

                //  Close
                Rectangle {
                    implicitWidth: 24
                    implicitHeight: 24
                    color: closeMouse.containsMouse ? Theme.surface : "transparent"
                    border.width: 1
                    border.color: Theme.border

                    MonoText {
                        anchors.centerIn: parent
                        text: "x"
                        color: Theme.fgDim
                        font.pixelSize: Config.fontSmall
                    }

                    MouseArea {
                        id: closeMouse

                        anchors.fill: parent
                        hoverEnabled: true

                        onClicked: root.close()
                    }
                }
            }
        }

        Rectangle {
            id: headerLine

            anchors.top: header.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 1
            height: 1
            color: Theme.border
        }

        //  ---- dnd banner -------------------------------------------------
        Rectangle {
            id: dndBanner

            anchors.top: headerLine.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 1
            height: visible ? 28 : 0
            visible: Notifs.dnd
            color: Theme.surface

            MonoText {
                anchors.centerIn: parent
                text: "dnd - popups and managed sounds off"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
            }
        }

        //  ---- sound controls (session settings) ----------------------------
        Item {
            id: soundControls
            anchors.top: dndBanner.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 1
            height: 42

            MonoText {
                x: 16
                anchors.verticalCenter: parent.verticalCenter
                text: "sound"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                font.letterSpacing: 1
            }

            Row {
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Repeater {
                    model: ["toggle", "down", "level", "up", "preview"]
                    delegate: Rectangle {
                        id: control
                        required property var modelData
                        readonly property string action: String(modelData)
                        readonly property bool selected: action === "toggle" && NotificationSound.enabled
                        readonly property bool available: action === "preview"
                            ? !Notifs.dnd && NotificationSound.enabled && NotificationSound.volume > 0 && !NotificationSound.playing
                            : action !== "level"
                        implicitWidth: action === "level" ? 44 : Math.max(24, soundLabel.implicitWidth + 12)
                        implicitHeight: 24
                        color: selected ? Theme.fg : (soundMouse.containsMouse && available ? Theme.surface : "transparent")
                        border.width: action === "level" ? 0 : 1
                        border.color: selected ? Theme.fg : Theme.border
                        opacity: action === "preview" && !available ? 0.4 : 1

                        MonoText {
                            id: soundLabel
                            anchors.centerIn: parent
                            text: control.action === "toggle" ? (NotificationSound.enabled ? "on" : "off")
                                : control.action === "level" ? NotificationSound.volume + "%"
                                : control.action === "down" ? "-" : control.action === "up" ? "+" : "test"
                            color: control.selected ? Theme.bg : Theme.fgDim
                            font.pixelSize: Config.fontSmall
                        }
                        MouseArea {
                            id: soundMouse
                            anchors.fill: parent
                            enabled: control.available
                            hoverEnabled: true
                            onClicked: {
                                if (control.action === "toggle") NotificationSound.enabled = !NotificationSound.enabled;
                                else if (control.action === "down") NotificationSound.setVolume(NotificationSound.volume - 5);
                                else if (control.action === "up") NotificationSound.setVolume(NotificationSound.volume + 5);
                                else if (control.action === "preview") NotificationSound.preview(false);
                            }
                        }
                    }
                }
            }
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Theme.border
            }
        }

        //  ---- history ----------------------------------------------------
        MonoText {
            anchors.centerIn: parent
            text: "nothing yet"
            color: Theme.fgFaint
            font.pixelSize: Config.fontSmall
            visible: !Notifs.hasHistory
        }

        ListView {
            anchors.top: soundControls.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 1
            clip: true
            model: Notifs.history
            boundsBehavior: Flickable.StopAtBounds

            delegate: Item {
                id: entry

                required property var modelData

                width: ListView.view.width
                height: entryBody.implicitHeight + 22

                readonly property bool critical: (entry.modelData?.urgency ?? NotificationUrgency.Normal) === NotificationUrgency.Critical

                Column {
                    id: entryBody

                    x: 16
                    y: 12
                    width: parent.width - 32
                    spacing: 3

                    Item {
                        width: parent.width
                        height: appLabel.implicitHeight

                        MonoText {
                            id: appLabel

                            text: (entry.modelData?.appName ?? "").toUpperCase()
                            color: entry.critical ? Theme.urgent : Theme.fgFaint
                            font.pixelSize: Config.fontSmall
                            font.letterSpacing: 1
                            elide: Text.ElideRight
                            width: parent.width - 60
                        }

                        MonoText {
                            anchors.right: parent.right
                            text: Qt.formatDateTime(new Date(entry.modelData?.time ?? 0), "HH:mm")
                            color: Theme.fgFaint
                            font.pixelSize: Config.fontSmall
                        }
                    }

                    MonoText {
                        width: parent.width
                        text: entry.modelData?.summary ?? ""
                        color: Theme.fg
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        visible: text !== ""
                    }

                    MonoText {
                        width: parent.width
                        text: entry.modelData?.body ?? ""
                        color: Theme.fgDim
                        font.pixelSize: Config.fontSmall
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        textFormat: Text.StyledText
                        visible: text !== ""
                    }
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Theme.border
                }
            }
        }
    }
}
