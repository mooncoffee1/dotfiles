//  mono :: settings
//
//  One window instead of pavucontrol, blueman, nm-connection-editor and
//  the rest. Opened with: qs -c mono ipc call settings open
//
//  A FloatingWindow, not a layer surface - this is the first thing in the
//  shell that is an ordinary application window, so Hyprland tiles,
//  floats and moves it like anything else, and it does not take the
//  overlay slot the launcher and the pickers share.
//
//  The nav lists every panel we mean to build, not only the ones that
//  exist. A panel that is not written yet says so when you open it; the
//  alternative is a sidebar that grows a line at a time and never shows
//  where it is going.

import QtQuick
import Quickshell
import qs.config
import qs.components

Scope {
    id: root

    property bool isOpen: false
    property string page: "overview"

    function open(): void {
        root.isOpen = true;
    }

    function close(): void {
        root.isOpen = false;
    }

    function toggle(): void {
        if (root.isOpen)
            root.close();
        else
            root.open();
    }

    readonly property var pages: [
        { "id": "overview",      "label": "overview",      "file": "OverviewPage.qml" },
        { "id": "audio",         "label": "audio",         "file": "AudioPage.qml" },
        { "id": "network",       "label": "network",       "file": "NetworkPage.qml" },
        { "id": "bluetooth",     "label": "bluetooth",     "file": "BluetoothPage.qml" },
        { "id": "display",       "label": "display",       "file": "DisplayPage.qml" },
        { "id": "power",         "label": "power",         "file": "PowerPage.qml" },
        { "id": "input",         "label": "input",         "file": "InputPage.qml" },
        { "id": "notifications", "label": "notifications", "file": "NotificationsPage.qml" },
        { "id": "applications",  "label": "applications",  "file": "ApplicationsPage.qml" },
        { "id": "recording",     "label": "recording",     "file": "RecordingPage.qml" },
        { "id": "system",        "label": "system",        "file": "SystemPage.qml" }
    ]

    function has(id: string): bool {
        for (let i = 0; i < root.pages.length; i++) {
            if (root.pages[i].id === id)
                return true;
        }
        return false;
    }

    function fileFor(id: string): string {
        for (let i = 0; i < root.pages.length; i++) {
            if (root.pages[i].id === id)
                return root.pages[i].file;
        }
        return "";
    }

    FloatingWindow {
        id: win

        visible: root.isOpen
        color: Theme.bg

        implicitWidth: Config.settingsWidth
        implicitHeight: Config.settingsHeight
        minimumSize: Qt.size(640, 460)

        Item {
            id: keys

            anchors.fill: parent
            focus: true

            Keys.onEscapePressed: root.close()

            Connections {
                target: root

                function onIsOpenChanged() {
                    if (root.isOpen)
                        keys.forceActiveFocus();
                }
            }
        }

        //  ---- title bar --------------------------------------------------
        Item {
            id: titleBar

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 44

            MonoText {
                x: 18
                anchors.verticalCenter: parent.verticalCenter
                text: "/\\/\\  ::  mono settings"
                color: Theme.fgDim
                font.family: Config.fontMono
                font.letterSpacing: 0
            }

            MonoText {
                anchors.right: parent.right
                anchors.rightMargin: 18
                anchors.verticalCenter: parent.verticalCenter
                text: root.page
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
                font.letterSpacing: 1
            }
        }

        Rectangle {
            id: titleLine

            anchors.top: titleBar.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            color: Theme.border
        }

        //  ---- nav ----------------------------------------------------------
        Item {
            id: nav

            anchors.top: titleLine.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            width: Config.settingsNavWidth

            Column {
                anchors.top: parent.top
                anchors.topMargin: 10
                anchors.left: parent.left
                anchors.right: parent.right

                Repeater {
                    model: root.pages

                    Rectangle {
                        id: entry

                        required property var modelData

                        readonly property bool current: root.page === entry.modelData.id
                        readonly property bool built: String(entry.modelData.file) !== ""

                        width: nav.width
                        height: 30
                        color: entry.current ? Theme.surface : "transparent"

                        Rectangle {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: 2
                            height: parent.height
                            color: Theme.fg
                            visible: entry.current
                        }

                        MonoText {
                            x: 18
                            anchors.verticalCenter: parent.verticalCenter
                            text: entry.modelData.label
                            color: entry.current ? Theme.fg
                                : entry.built ? Theme.fgDim : Theme.fgFaint
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.page = entry.modelData.id
                        }
                    }
                }
            }
        }

        Rectangle {
            id: navLine

            anchors.top: titleLine.bottom
            anchors.bottom: parent.bottom
            anchors.left: nav.right
            width: 1
            color: Theme.border
        }

        //  ---- page -----------------------------------------------------------
        Loader {
            id: pageLoader

            anchors.top: titleLine.bottom
            anchors.left: navLine.right
            anchors.right: parent.right
            anchors.bottom: parent.bottom

            //  Only while the window is up: a page that polls should not
            //  poll at a window nobody has open.
            active: root.isOpen
            source: root.fileFor(root.page)
        }

        //  Shown where a page has no file yet. Not an error - the nav
        //  lists the whole plan on purpose.
        Item {
            anchors.fill: pageLoader
            visible: root.fileFor(root.page) === ""

            Column {
                anchors.centerIn: parent
                spacing: 6

                MonoText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.page
                    color: Theme.fgDim
                    font.letterSpacing: 1
                }

                MonoText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "not built yet"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }
            }
        }
    }
}
