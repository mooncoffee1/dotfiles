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

    //  Bound rather than set in open() and close(), so the flag cannot be
    //  left raised by a path that closes the centre some other way - the
    //  overlay escape hatch, a reload, anything added later. A stuck flag
    //  here means no notification popups at all, with nothing to see.
    Binding {
        target: Notifs
        property: "centreOpen"
        value: root.isOpen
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
                text: "do not disturb - popups and alert sounds are off"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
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
            anchors.top: dndBanner.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 1
            clip: true
            //  Handing a ListView a plain array rebuilds every row and
            //  snaps the view back to the top, so a notification arriving
            //  while you read an older one yanked the list out from under
            //  you. ScriptModel diffs it and keeps the scroll position.
            model: ScriptModel {
                values: Notifs.history
                objectProp: "key"
            }
            boundsBehavior: Flickable.StopAtBounds

            delegate: Item {
                id: entry

                required property var modelData

                width: ListView.view.width
                height: entryBody.implicitHeight + 22

                readonly property bool critical: (entry.modelData?.urgency ?? NotificationUrgency.Normal) === NotificationUrgency.Critical
                readonly property bool actionable: Notifs.actionable[String(entry.modelData?.id ?? "")] === true

                Rectangle {
                    anchors.fill: parent
                    color: entryMouse.containsMouse ? Theme.surface : "transparent"
                }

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

                            text: (entry.modelData?.appName ?? "").toLowerCase()
                            //  Brighter while it can still do something.
                            color: entry.critical ? Theme.urgent
                                : entry.actionable ? Theme.fgDim : Theme.fgFaint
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

                //  Left runs the notification's action, if it still has
                //  one - an app that closed it itself took the action
                //  with it, and then there is nothing to run. Right drops
                //  the row either way. Flicking still works: a Flickable
                //  takes the grab back off a child once you move.
                MouseArea {
                    id: entryMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: entry.actionable ? Qt.PointingHandCursor : Qt.ArrowCursor

                    onClicked: event => {
                        const key = entry.modelData?.key;
                        if (event.button === Qt.RightButton) {
                            Notifs.forget(key);
                            return;
                        }
                        if (Notifs.activateId(entry.modelData?.id))
                            Notifs.forget(key);
                    }
                }
            }
        }
    }
}
