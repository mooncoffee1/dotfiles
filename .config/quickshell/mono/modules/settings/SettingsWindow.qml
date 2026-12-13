//  mono :: settings
//
//  A panel down the right edge, the same shape as the notification
//  centre, rather than a window of its own.
//
//  It was a FloatingWindow first. That was wrong for this shell: every
//  other surface here is anchored to an edge and driven by the keyboard,
//  and a floating window meant a thing to find, move and resize before
//  you could use it. On the right it is one keypress away and gone
//  again with Escape.
//
//  Because it takes exclusive keyboard focus it belongs in the overlay
//  registry in shell.qml, unlike the window version which did not.
//
//  The nav is a wrapped row of names rather than a sidebar: a sidebar
//  costs 190px of a 520px panel and this is a list of eleven words.

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import qs.components
import qs.services

Scope {
    id: root

    property bool isOpen: false
    property string page: "overview"
    property var targetScreen: null

    readonly property var pages: [
        { "id": "overview",      "label": "overview",      "file": "OverviewPage.qml" },
        { "id": "appearance",    "label": "appearance",    "file": "AppearancePage.qml" },
        { "id": "audio",         "label": "audio",         "file": "AudioPage.qml" },
        { "id": "network",       "label": "network",       "file": "NetworkPage.qml" },
        { "id": "bluetooth",     "label": "bluetooth",     "file": "BluetoothPage.qml" },
        { "id": "power",         "label": "power",         "file": "PowerPage.qml" },
        { "id": "bar",           "label": "bar",           "file": "BarPage.qml" },
        { "id": "time",          "label": "time",          "file": "TimePage.qml" },
        { "id": "media",         "label": "media",         "file": "MediaPage.qml" },
        { "id": "notifications", "label": "notifications", "file": "NotificationsPage.qml" },
        { "id": "applications",  "label": "applications",  "file": "ApplicationsPage.qml" },
        { "id": "recording",     "label": "recording",     "file": "RecordingPage.qml" },
        { "id": "system",        "label": "system",        "file": "SystemPage.qml" }
    ]

    //  Every chip the width of the longest name, so the rows line up
    //  instead of each one hugging its own label.
    readonly property string widestLabel: {
        let best = "";
        for (let i = 0; i < root.pages.length; i++) {
            if (String(root.pages[i].label).length > best.length)
                best = String(root.pages[i].label);
        }
        return best;
    }

    function has(id: string): bool {
        return root.indexOf(id) >= 0;
    }

    function indexOf(id: string): int {
        for (let i = 0; i < root.pages.length; i++) {
            if (root.pages[i].id === id)
                return i;
        }
        return -1;
    }

    function fileFor(id: string): string {
        const i = root.indexOf(id);
        return i < 0 ? "" : String(root.pages[i].file);
    }

    //  Wraps, so holding Down walks the whole list rather than stopping.
    function step(delta: int): void {
        const i = root.indexOf(root.page);
        if (i < 0)
            return;
        const n = root.pages.length;
        root.page = root.pages[(i + delta + n) % n].id;
    }

    function open(): void {
        const name = Hyprland.focusedMonitor?.name ?? "";
        root.targetScreen = Quickshell.screens[0] ?? null;
        for (const screen of Quickshell.screens) {
            if (screen.name === name) {
                root.targetScreen = screen;
                break;
            }
        }
        root.isOpen = true;
        Qt.callLater(() => {
            if (root.isOpen) {
                grab.active = true;
                keys.forceActiveFocus();
            }
        });
    }

    function close(): void {
        root.isOpen = false;
        grab.active = false;
    }

    function toggle(): void {
        if (root.isOpen)
            root.close();
        else
            root.open();
    }

    HyprlandFocusGrab {
        id: grab

        windows: [win]

        onCleared: root.close()
    }

    //  Bound rather than set in open() and close(), so no path that
    //  closes this panel can leave notification popups suppressed.
    Binding {
        target: Notifs
        property: "panelOpen"
        value: root.isOpen
    }

    PanelWindow {
        id: win

        visible: root.isOpen
        screen: root.targetScreen

        WlrLayershell.namespace: "mono-settings"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        anchors {
            top: true
            bottom: true
            right: true
        }

        exclusionMode: ExclusionMode.Normal
        implicitWidth: Config.settingsWidth
        color: Theme.bg

        //  Keys are handled here rather than per page, so every panel
        //  behaves the same and a page cannot forget to.
        //
        //  A page that wants a key for itself - the search field in a
        //  picker, the password box - takes focus and these stop firing,
        //  which is the behaviour you want and comes for free.
        Item {
            id: keys

            anchors.fill: parent
            focus: true

            Keys.onEscapePressed: root.close()
            Keys.onUpPressed: root.step(-1)
            Keys.onDownPressed: root.step(1)
            Keys.onLeftPressed: root.step(-1)
            Keys.onRightPressed: root.step(1)

            Keys.onPressed: event => {
                if (event.key === Qt.Key_Tab) {
                    root.step(event.modifiers & Qt.ShiftModifier ? -1 : 1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Home) {
                    root.page = root.pages[0].id;
                    event.accepted = true;
                } else if (event.key === Qt.Key_End) {
                    root.page = root.pages[root.pages.length - 1].id;
                    event.accepted = true;
                }
            }

            Connections {
                target: root

                function onIsOpenChanged() {
                    if (root.isOpen)
                        keys.forceActiveFocus();
                }
            }
        }

        Rectangle {
            id: edge

            anchors.left: parent.left
            width: 1
            height: parent.height
            color: Theme.border
        }

        //  ---- header ------------------------------------------------------
        Item {
            id: header

            anchors.top: parent.top
            anchors.left: edge.right
            anchors.right: parent.right
            height: 44

            MonoText {
                x: 16
                anchors.verticalCenter: parent.verticalCenter
                text: "settings"
                color: Theme.fgDim
                font.letterSpacing: 1
            }

            Row {
                anchors.right: parent.right
                anchors.rightMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                MonoText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "↑↓ to move"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }

                Action {
                    label: "x"
                    onActivated: root.close()
                }
            }
        }

        Rectangle {
            id: headerLine

            anchors.top: header.bottom
            anchors.left: edge.right
            anchors.right: parent.right
            height: 1
            color: Theme.border
        }

        //  ---- nav -----------------------------------------------------------
        TextMetrics {
            id: chipWidest

            font.family: Config.fontFamily
            font.pixelSize: Config.fontSmall
            font.weight: Config.fontWeight
            font.letterSpacing: Config.fontSpacing
            text: root.widestLabel
        }

        Flow {
            id: nav

            anchors.top: headerLine.bottom
            anchors.topMargin: 10
            anchors.left: edge.right
            anchors.leftMargin: 16
            anchors.right: parent.right
            anchors.rightMargin: 16
            spacing: 6

            Repeater {
                model: root.pages

                Rectangle {
                    id: chip

                    required property var modelData

                    readonly property bool current: root.page === chip.modelData.id

                    implicitWidth: Math.ceil(chipWidest.advanceWidth) + 18
                    implicitHeight: 24
                    width: implicitWidth
                    height: implicitHeight
                    color: chip.current ? Theme.fg
                        : (chipHover.containsMouse ? Theme.surface : "transparent")
                    border.width: 1
                    border.color: chip.current ? Theme.fg : Theme.border

                    MonoText {
                        id: chipText

                        anchors.centerIn: parent
                        text: chip.modelData.label
                        color: chip.current ? Theme.bg : Theme.fgDim
                        font.pixelSize: Config.fontSmall
                    }

                    MouseArea {
                        id: chipHover

                        anchors.fill: parent
                        hoverEnabled: true

                        onClicked: {
                            root.page = chip.modelData.id;
                            keys.forceActiveFocus();
                        }
                    }
                }
            }
        }

        Rectangle {
            id: navLine

            anchors.top: nav.bottom
            anchors.topMargin: 10
            anchors.left: edge.right
            anchors.right: parent.right
            height: 1
            color: Theme.border
        }

        //  ---- page -----------------------------------------------------------
        Loader {
            id: pageLoader

            anchors.top: navLine.bottom
            anchors.left: edge.right
            anchors.right: parent.right
            anchors.bottom: parent.bottom

            //  Only while the panel is up: a page that polls should not
            //  poll at a panel nobody has open. Every page that watches a
            //  service releases it in Component.onDestruction, and this
            //  is what destroys them.
            active: root.isOpen
            source: root.fileFor(root.page)
        }
    }
}
