//  mono :: screenshot region selector
//
//  Drag a rectangle, adjust it as often as you like, then press Enter to
//  take the shot. Escape cancels. The capture itself is done by `mono-shot`
//  once this overlay is off screen, so the overlay never ends up in it.

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.components
import qs.services

Scope {
    id: root

    property bool active: false
    //  "X,Y WxH" in compositor coordinates, as grim wants it.
    property string pending: ""

    //  The freeze goes up first and arms this overlay once the held
    //  frame is actually on screen, so the selector is never the thing
    //  underneath. Without `still` installed mono-freeze arms straight
    //  away and this behaves exactly as it did before.
    //  What the selection is for. A recording must NOT freeze the
    //  screen - the whole point is that it keeps moving.
    property string purpose: "shot"

    function start(): void {
        root.begin("shot");
    }

    function startRecording(): void {
        root.begin("record");
    }

    function begin(kind: string): void {
        root.purpose = kind;
        root.pending = "";
        if (kind === "shot")
            Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/bin/mono-freeze", "on"]);
        else
            root.active = true;
    }

    //  Called back by mono-freeze, over the shell's own IPC.
    function armed(): void {
        root.active = true;
    }

    function cancel(): void {
        const wasShot = root.purpose === "shot";
        root.active = false;
        root.pending = "";
        root.purpose = "shot";
        if (wasShot)
            Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/bin/mono-freeze", "off"]);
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

    function shootFullScreen(): void {
        Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/bin/mono-shot", "screen"]);
    }

    Timer {
        id: shotTimer

        //  Long enough for the selector's surface to be gone before grim
        //  looks, and no longer. With no_anim on mono-screenshot there is
        //  no animation to outlast - it is one or two frames of compositor
        //  work, so 90ms at 120Hz is about ten frames of margin. Raise it
        //  if you ever catch the selection edge in a shot.
        interval: 50

        onTriggered: {
            if (root.pending === "")
                return;
            if (root.purpose === "record") {
                Recorder.start(root.pending);
            } else {
                //  mono-freeze takes the shot and then lets the screen
                //  go, so grim gets the held frame and not whatever
                //  moved while the overlay was coming down. It calls
                //  mono-shot to do the capture.
                Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/bin/mono-freeze", "shot", root.pending]);
            }
            root.purpose = "shot";
            root.pending = "";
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
