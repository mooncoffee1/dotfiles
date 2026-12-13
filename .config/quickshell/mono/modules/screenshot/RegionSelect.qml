//  mono :: screenshot region selector
//
//  Drag a rectangle, adjust it as often as you like, then press Enter to
//  take the shot. Escape cancels. The capture itself is done by `mono-shot`
//  once this overlay is off screen, so the overlay never ends up in it.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.components

Scope {
    id: root

    property bool active: false
    //  "X,Y WxH" in compositor coordinates, as grim wants it.
    property string pending: ""

    function start(): void {
        root.pending = "";
        if (Config.screenshotFreeze)
            freeze.running = true;
        root.active = true;
    }

    function cancel(): void {
        root.active = false;
        root.pending = "";
        freeze.running = false;
    }

    //  The freeze is hyprpicker's, not grim's and not hyprshot's.
    //
    //  `hyprpicker -r -z` puts a still copy of the screen on a layer
    //  above everything and holds it there, so the desktop stops moving
    //  while you pick a region - and grim, capturing the compositor,
    //  captures that still frame rather than whatever has changed since.
    //
    //  Which is why it has to outlive the capture. Killing it the moment
    //  the overlay closes would hand grim the live screen back and the
    //  shot would not match what you selected. It is stopped in shot's
    //  onExited instead.
    //
    //  Not installed is not an error here: the process fails, nothing
    //  freezes, and the screenshot still works exactly as before.
    Process {
        id: freeze
        command: ["hyprpicker", "-r", "-z"]
    }

    Process {
        id: shot

        //  Bound live, so pending must not be cleared until this has
        //  exited - clearing it on launch, as the old detached call did,
        //  would rewrite the command out from under a running process.
        command: ["mono-shot", "geometry", root.pending]

        onExited: {
            freeze.running = false;
            root.pending = "";
        }
    }

    function confirm(geometry: string): void {
        //  A click with no drag gives an empty geometry. Returning here
        //  without clearing `active` left this overlay on screen holding
        //  Exclusive keyboard focus, and - because every overlay shares
        //  one slot - refused all the others until the shell restarted.
        if (geometry === "") {
            root.cancel();
            return;
        }
        root.pending = geometry;
        root.active = false;
        //  Give the compositor a moment to drop the overlay.
        shotTimer.restart();
    }

    //  No freeze for a full-screen shot: there is nothing to select, so
    //  nothing to hold still while you do it.
    function shootFullScreen(): void {
        Quickshell.execDetached(["mono-shot", "screen"]);
    }

    Timer {
        id: shotTimer

        interval: 160

        onTriggered: {
            if (root.pending === "") {
                freeze.running = false;
                return;
            }
            //  A Process, not execDetached: the freeze has to be released
            //  when the capture is done, and a detached one never says.
            shot.running = true;
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win

            required property var modelData
            screen: win.modelData

            visible: root.active

            WlrLayershell.namespace: "mono-screenshot"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: root.active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            property real startX: 0
            property real startY: 0
            property real curX: 0
            property real curY: 0
            property bool hasSelection: false

            readonly property real selX: Math.min(win.startX, win.curX)
            readonly property real selY: Math.min(win.startY, win.curY)
            readonly property real selW: Math.abs(win.curX - win.startX)
            readonly property real selH: Math.abs(win.curY - win.startY)
            readonly property bool usable: win.hasSelection && win.selW >= 4 && win.selH >= 4

            //  Compositor-global geometry: this screen's offset plus the
            //  selection inside it.
            readonly property string geometry: {
                const x = Math.round((win.modelData?.x ?? 0) + win.selX);
                const y = Math.round((win.modelData?.y ?? 0) + win.selY);
                return x + "," + y + " " + Math.round(win.selW) + "x" + Math.round(win.selH);
            }

            onVisibleChanged: {
                win.hasSelection = false;
                win.startX = 0;
                win.startY = 0;
                win.curX = 0;
                win.curY = 0;
                if (win.visible)
                    keys.forceActiveFocus();
            }

            Item {
                id: keys

                anchors.fill: parent
                focus: true

                Keys.onEscapePressed: root.cancel()
                Keys.onReturnPressed: {
                    if (win.usable)
                        root.confirm(win.geometry);
                }
                Keys.onEnterPressed: {
                    if (win.usable)
                        root.confirm(win.geometry);
                }

                //  Dim everything except the selection: four panes around it.
                Repeater {
                    model: 4

                    Rectangle {
                        id: shade

                        required property int index

                        color: Qt.rgba(0, 0, 0, 0.45)

                        x: {
                            if (!win.usable)
                                return 0;
                            if (shade.index === 2)
                                return 0;
                            if (shade.index === 3)
                                return win.selX + win.selW;
                            return 0;
                        }
                        y: {
                            if (!win.usable)
                                return 0;
                            if (shade.index === 0)
                                return 0;
                            if (shade.index === 1)
                                return win.selY + win.selH;
                            return win.selY;
                        }
                        width: {
                            if (!win.usable)
                                return shade.index === 0 ? keys.width : 0;
                            if (shade.index <= 1)
                                return keys.width;
                            if (shade.index === 2)
                                return win.selX;
                            return Math.max(0, keys.width - win.selX - win.selW);
                        }
                        height: {
                            if (!win.usable)
                                return shade.index === 0 ? keys.height : 0;
                            if (shade.index === 0)
                                return win.selY;
                            if (shade.index === 1)
                                return Math.max(0, keys.height - win.selY - win.selH);
                            return win.selH;
                        }
                    }
                }

                //  Selection outline
                Rectangle {
                    x: win.selX
                    y: win.selY
                    width: win.selW
                    height: win.selH
                    color: "transparent"
                    border.width: 1
                    border.color: "#ffffff"
                    visible: win.usable
                }

                //  Size readout, kept inside the screen
                Rectangle {
                    x: Math.min(keys.width - width - 8, Math.max(8, win.selX))
                    y: win.selY > 30 ? win.selY - 26 : win.selY + win.selH + 6
                    width: sizeLabel.implicitWidth + 16
                    height: 22
                    color: "#000000"
                    border.width: 1
                    border.color: "#ffffff"
                    visible: win.usable

                    MonoText {
                        id: sizeLabel

                        anchors.centerIn: parent
                        text: Math.round(win.selW) + " x " + Math.round(win.selH)
                        color: "#ffffff"
                        font.pixelSize: Config.fontSmall
                    }
                }

                //  Hint
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 40
                    width: hint.implicitWidth + 28
                    height: 34
                    color: "#000000"
                    border.width: 1
                    border.color: "#ffffff"
                    visible: !win.usable

                    MonoText {
                        id: hint

                        anchors.centerIn: parent
                        text: "drag a region  ·  enter to capture  ·  esc to cancel"
                        color: "#ffffff"
                        font.pixelSize: Config.fontSmall
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.CrossCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton

                    onPressed: event => {
                        if (event.button === Qt.RightButton) {
                            root.cancel();
                            return;
                        }
                        win.startX = event.x;
                        win.startY = event.y;
                        win.curX = event.x;
                        win.curY = event.y;
                        win.hasSelection = true;
                    }

                    onPositionChanged: event => {
                        if (!win.hasSelection)
                            return;
                        win.curX = event.x;
                        win.curY = event.y;
                    }
                }
            }
        }
    }
}
