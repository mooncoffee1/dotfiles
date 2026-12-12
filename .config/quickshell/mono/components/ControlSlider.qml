//  mono :: control slider
//
//  A flat track with a filled portion, for the popups that let you change
//  something rather than just read it. Drag it, click anywhere on it, or
//  scroll over it.
//
//  `value` is 0..1 and is NOT written to by this component: it emits
//  `moved` and waits to be told the new value by whatever owns it. A slider
//  that moved itself would fight the service it is driving, and you would
//  see it twitch whenever the two disagreed.

import QtQuick
import qs.config

Item {
    id: root

    property string label: ""
    property string detail: ""
    property real value: 0
    property real step: 0.05
    property bool live: true

    signal moved(real value)

    width: parent ? parent.width : 260
    implicitHeight: 34
    height: implicitHeight

    readonly property real clamped: Math.max(0, Math.min(1, root.value))

    MonoText {
        id: name

        anchors.left: parent.left
        anchors.leftMargin: 6
        y: 1
        text: root.label
        color: root.enabled ? Theme.fg : Theme.fgFaint
        font.pixelSize: Config.fontSmall
    }

    MonoText {
        anchors.right: parent.right
        anchors.rightMargin: 6
        y: 1
        text: root.detail
        color: Theme.fgDim
        font.pixelSize: Config.fontSmall
    }

    Rectangle {
        id: track

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 6
        anchors.rightMargin: 6
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 6
        height: 6

        color: "transparent"
        border.width: 1
        border.color: drag.containsMouse || drag.pressed ? Theme.fgDim : Theme.border

        Rectangle {
            x: 1
            y: 1
            width: Math.max(0, (track.width - 2) * root.clamped)
            height: track.height - 2
            color: root.enabled ? Theme.fg : Theme.fgFaint

            //  No animation while dragging: the fill must track the pointer
            //  exactly, or the slider feels like it is lagging behind you.
            Behavior on width {
                enabled: !drag.pressed

                NumberAnimation {
                    duration: Config.animFast
                }
            }
        }

        MouseArea {
            id: drag

            //  Taller than the track it controls: a 6px grab target is a
            //  test of aim, not a control.
            anchors.fill: parent
            anchors.topMargin: -10
            anchors.bottomMargin: -6
            hoverEnabled: true
            enabled: root.enabled
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton

            function emitAt(mx: real): void {
                const v = Math.max(0, Math.min(1, mx / Math.max(1, track.width)));
                root.moved(v);
            }

            onPressed: mouse => drag.emitAt(mouse.x)
            onPositionChanged: mouse => {
                if (drag.pressed && root.live)
                    drag.emitAt(mouse.x);
            }
            onReleased: mouse => {
                if (!root.live)
                    drag.emitAt(mouse.x);
            }

            onWheel: wheel => {
                const dir = wheel.angleDelta.y > 0 ? 1 : -1;
                root.moved(Math.max(0, Math.min(1, root.clamped + dir * root.step)));
            }
        }
    }
}
