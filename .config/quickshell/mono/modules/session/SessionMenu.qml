//  mono :: session menu
//
//  Super+Escape. Arrows or j/k to move, Enter to confirm, Escape to leave,
//  or press the number next to an entry.

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import "../../components/Navigation.js" as Nav
import qs.components

Scope {
    id: root

    property bool isOpen: false
    property int selected: 0
    property string pendingAction: ""
    readonly property var menuEntries: root.pendingAction === "" ? root.entries : [
        { "label": "no", "detail": "cancel", "action": "no" },
        { "label": "yes", "detail": "confirm " + root.pendingAction, "action": "yes" }
    ]

    function move(delta: int): void {
        const n = root.menuEntries.length;
        if (n > 0) root.selected = ((root.selected + delta) % n + n) % n;
    }

    function back(): void {
        if (root.pendingAction !== "") {
            root.pendingAction = "";
            root.selected = 0;
        } else root.close();
    }

    function choose(action: string): void {
        if (root.pendingAction !== "") {
            const pending = root.pendingAction;
            root.pendingAction = "";
            root.selected = 0;
            if (action === "yes") root.run(pending);
            return;
        }
        if (action === "logout" || action === "reboot" || action === "poweroff") {
            root.selected = 0;
            root.pendingAction = action;
        } else root.run(action);
    }

    function accept(): void {
        const entry = root.menuEntries[root.selected];
        if (entry) root.choose(entry.action);
    }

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
            root.pendingAction = "";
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

            Keys.onEscapePressed: root.back()
            Keys.onReturnPressed: event => { if (!event.isAutoRepeat) root.accept(); event.accepted = true; }
            Keys.onEnterPressed: event => { if (!event.isAutoRepeat) root.accept(); event.accepted = true; }
            Keys.onUpPressed: root.move(-1)
            Keys.onDownPressed: root.move(1)

            Keys.onPressed: event => {
                if (Nav.handle(event, delta => root.move(delta), null, () => root.selected = 0, () => root.selected = root.menuEntries.length - 1, null)) return;
                if (event.key === Qt.Key_K) {
                    root.move(-1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_J) {
                    root.move(1);
                    event.accepted = true;
                } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                    const index = event.key - Qt.Key_1;
                    if (!event.isAutoRepeat && root.pendingAction === "" && index < root.entries.length) {
                        root.selected = index;
                        root.choose(root.entries[index].action);
                    }
                    event.accepted = true;
                }
            }

            Rectangle {
                anchors.centerIn: parent
                width: 360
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

                    MonoHeader {
                        width: column.width
                        title: root.pendingAction === "" ? "session" : "confirm action?"
                        detail: root.pendingAction === "" ? String(root.entries.length).padStart(2, "0") : root.pendingAction
                        backVisible: false
                    }
                    MonoDivider { width: column.width }
                    Repeater {
                        model: root.menuEntries

                        MonoListRow {
                            id: row

                            required property var modelData
                            required property int index

                            width: column.width
                            height: Config.launcherRowHeight
                            terminal: true
                            selected: row.index === root.selected
                        hovered: rowMouse.containsMouse

                            MouseArea {
                                id: rowMouse
                                hoverEnabled: true
                                anchors.fill: parent

                                //  Keyboard owns the selection; see Launcher.
                                onClicked: root.choose(row.modelData.action)
                            }

                            MonoText {
                                x: row.contentInset
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.pendingAction === "" ? String(row.index + 1) : (row.index === 0 ? "[ ]" : "[!]")
                                font.family: Config.fontMono
                                font.letterSpacing: 0
                                color: row.detailInk
                                font.pixelSize: Config.fontSmall
                            }

                            MonoText {
                                x: 65
                                anchors.verticalCenter: parent.verticalCenter
                                text: row.modelData.label
                                color: row.ink
                            }

                            MonoText {
                                anchors.right: parent.right
                                anchors.rightMargin: 16
                                anchors.verticalCenter: parent.verticalCenter
                                text: row.modelData.detail
                                color: row.detailInk
                                font.pixelSize: Config.fontSmall
                            }
                        }
                    }
                    MonoFooter {
                        width: column.width
                        hints: root.pendingAction === "" ? "enter: select   esc: close" : "enter: confirm   esc: back"
                    }
                }
            }
        }
    }
}
