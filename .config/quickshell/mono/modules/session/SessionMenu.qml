//  mono :: session menu
//
//  Super+Escape. Arrows or j/k to move, Enter to confirm, Escape to leave,
//  or press the number next to an entry.

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import qs.components

Scope {
    id: root

    property bool isOpen: false
    property int selected: 0

    //  shell.qml wires this to the lockscreen.
    signal lockRequested

    readonly property var entries: [
        {
            "label": "lock",
            "detail": "lock the screen",
            "action": "lock"
        },
        {
            "label": "log out",
            "detail": "exit hyprland",
            "action": "logout"
        },
        {
            "label": "suspend",
            "detail": "sleep, locked",
            "action": "suspend"
        },
        {
            "label": "reboot",
            "detail": "restart now",
            "action": "reboot"
        },
        {
            "label": "shut down",
            "detail": "power off",
            "action": "poweroff"
        }
    ]

    function toggle(): void {
        root.isOpen = !root.isOpen;
    }

    function open(): void {
        root.isOpen = true;
    }

    function close(): void {
        root.isOpen = false;
    }

    function run(action: string): void {
        root.isOpen = false;

        if (action === "lock") {
            root.lockRequested();
            return;
        }

        if (action === "logout") {
            Hyprland.dispatch("hl.dsp.exit()");
            return;
        }

        if (action === "suspend") {
            //  Lock first so waking up lands on the lockscreen.
            root.lockRequested();
            Quickshell.execDetached(["systemctl", "suspend"]);
            return;
        }

        if (action === "reboot") {
            Quickshell.execDetached(["systemctl", "reboot"]);
            return;
        }

        if (action === "poweroff")
            Quickshell.execDetached(["systemctl", "poweroff"]);
    }

    PanelWindow {
        id: win

        visible: root.isOpen

        WlrLayershell.namespace: "mono-session"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        onVisibleChanged: {
            root.selected = 0;
            if (win.visible)
                keys.forceActiveFocus();
        }

        MouseArea {
            anchors.fill: parent

            onClicked: root.close()
        }

        Item {
            id: keys

            anchors.fill: parent
            focus: true

            Keys.onEscapePressed: root.close()
            Keys.onReturnPressed: root.run(root.entries[root.selected].action)
            Keys.onEnterPressed: root.run(root.entries[root.selected].action)
            Keys.onUpPressed: root.selected = (root.selected - 1 + root.entries.length) % root.entries.length
            Keys.onDownPressed: root.selected = (root.selected + 1) % root.entries.length

            Keys.onPressed: event => {
                if (event.key === Qt.Key_K) {
                    root.selected = (root.selected - 1 + root.entries.length) % root.entries.length;
                    event.accepted = true;
                } else if (event.key === Qt.Key_J) {
                    root.selected = (root.selected + 1) % root.entries.length;
                    event.accepted = true;
                } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                    const index = event.key - Qt.Key_1;
                    if (index < root.entries.length) {
                        root.selected = index;
                        root.run(root.entries[index].action);
                    }
                    event.accepted = true;
                }
            }

            Rectangle {
                anchors.centerIn: parent
                width: 320
                height: column.implicitHeight + 2
                color: Theme.bg
                border.width: 1
                border.color: Theme.border

                MouseArea {
                    anchors.fill: parent
                }

                Column {
                    id: column

                    x: 1
                    y: 1
                    width: parent.width - 2

                    Repeater {
                        model: root.entries

                        Rectangle {
                            id: row

                            required property var modelData
                            required property int index

                            width: column.width
                            height: 44
                            color: row.index === root.selected ? Theme.fg : "transparent"

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true

                                onEntered: root.selected = row.index
                                onClicked: root.run(row.modelData.action)
                            }

                            MonoText {
                                x: 16
                                anchors.verticalCenter: parent.verticalCenter
                                text: String(row.index + 1)
                                color: row.index === root.selected ? Theme.bg : Theme.fgFaint
                                font.pixelSize: Config.fontSmall
                            }

                            MonoText {
                                x: 40
                                anchors.verticalCenter: parent.verticalCenter
                                text: row.modelData.label
                                color: row.index === root.selected ? Theme.bg : Theme.fg
                            }

                            MonoText {
                                anchors.right: parent.right
                                anchors.rightMargin: 16
                                anchors.verticalCenter: parent.verticalCenter
                                text: row.modelData.detail
                                color: row.index === root.selected ? Theme.bg : Theme.fgFaint
                                font.pixelSize: Config.fontSmall
                            }
                        }
                    }
                }
            }
        }
    }
}
