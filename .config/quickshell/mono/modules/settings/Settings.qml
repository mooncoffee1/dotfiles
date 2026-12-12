//  mono :: settings
//
//  The things you open a settings window to change - refresh rate, which
//  speakers, wifi, touchpad, power - in one place, instead of remembering
//  which module to click or which terminal program to run.
//
//  Built to cost nothing when shut. The window itself is behind a
//  LazyLoader, so while it is closed there is no window, no buffers and no
//  bindings; only the open pane is instantiated, so the other four do not
//  exist; and every service it reads is gated on the window being up, so
//  no polling happens either. Opening it is the only thing that spends
//  anything.
//
//  Left and right, or 1-5, change section. Escape closes.

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.components
import qs.services

Scope {
    id: root

    property bool isOpen: false
    property int section: 0

    readonly property var sections: [
        { "name": "DISPLAY", "pane": "DisplayPane.qml" },
        { "name": "AUDIO", "pane": "AudioPane.qml" },
        { "name": "NETWORK", "pane": "NetworkPane.qml" },
        { "name": "INPUT", "pane": "InputPane.qml" },
        { "name": "POWER", "pane": "PowerPane.qml" }
    ]

    function toggle(): void {
        if (root.isOpen) {
            root.close();
            return;
        }
        root.open();
    }

    function open(): void {
        root.isOpen = true;
    }

    function close(): void {
        root.isOpen = false;
    }

    function step(delta: int): void {
        const n = root.sections.length;
        root.section = (root.section + delta + n) % n;
    }

    LazyLoader {
        active: root.isOpen

        component: PanelWindow {
            id: win

            visible: true

            WlrLayershell.namespace: "mono-settings"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            //  Click outside to dismiss, the way every other overlay here
            //  behaves.
            MouseArea {
                anchors.fill: parent

                onClicked: root.close()
            }

            Rectangle {
                id: panel

                anchors.centerIn: parent
                width: Math.min(Config.settingsWidth, parent.width - 48)
                height: Math.min(Config.settingsHeight, parent.height - 48)

                color: Theme.bg
                border.color: Theme.border
                border.width: 1

                //  Swallows clicks so they do not reach the dismiss area.
                MouseArea {
                    anchors.fill: parent
                }

                focus: true

                Keys.onEscapePressed: root.close()
                Keys.onUpPressed: root.step(-1)
                Keys.onDownPressed: root.step(1)

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_K) {
                        root.step(-1);
                        event.accepted = true;
                    } else if (event.key === Qt.Key_J) {
                        root.step(1);
                        event.accepted = true;
                    } else if (event.key >= Qt.Key_1
                        && event.key < Qt.Key_1 + root.sections.length) {
                        root.section = event.key - Qt.Key_1;
                        event.accepted = true;
                    }
                }

                Component.onCompleted: panel.forceActiveFocus()

                //  ---- navigation --------------------------------------
                Rectangle {
                    id: nav

                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Config.settingsNavWidth
                    color: "transparent"

                    Column {
                        anchors.fill: parent
                        anchors.margins: Config.popupPadding
                        spacing: 2

                        MonoText {
                            text: "SETTINGS"
                            color: Theme.fgDim
                            font.pixelSize: Config.fontSmall
                            font.letterSpacing: 1
                            bottomPadding: 8
                        }

                        Repeater {
                            model: root.sections

                            Rectangle {
                                id: navRow

                                required property int index
                                required property var modelData

                                readonly property bool current: root.section === navRow.index

                                width: nav.width - 2 * Config.popupPadding
                                height: 26
                                color: navRow.current ? Theme.fg
                                    : (navMouse.containsMouse ? Theme.surface : "transparent")

                                MonoText {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: String(navRow.modelData.name)
                                    color: navRow.current ? Theme.bg : Theme.fgDim
                                    font.pixelSize: Config.fontSmall
                                    font.letterSpacing: 1
                                }

                                MonoText {
                                    anchors.right: parent.right
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: String(navRow.index + 1)
                                    color: navRow.current ? Theme.bg : Theme.fgFaint
                                    font.pixelSize: Config.fontSmall
                                }

                                MouseArea {
                                    id: navMouse

                                    anchors.fill: parent
                                    hoverEnabled: true

                                    onClicked: root.section = navRow.index
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    anchors.left: nav.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 1
                    color: Theme.border
                }

                //  ---- the open pane, and only the open pane -----------
                Loader {
                    id: pane

                    anchors.left: nav.right
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: hint.top
                    anchors.leftMargin: 1 + Config.popupPadding
                    anchors.rightMargin: Config.popupPadding
                    anchors.topMargin: Config.popupPadding
                    anchors.bottomMargin: 4

                    source: String(root.sections[root.section].pane)
                }

                MonoText {
                    id: hint

                    anchors.left: nav.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: 1 + Config.popupPadding
                    anchors.bottomMargin: 8
                    text: "1-5 or j/k section   ·   esc close"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }
            }
        }
    }
}
