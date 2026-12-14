//  mono :: bar item
//
//  Padded, optionally clickable container for one thing in the bar.
//  Children go in a Row; the item sizes itself around them.

import QtQuick
import qs.config

Rectangle {
    id: root

    default property alias content: layout.data

    property int padding: Config.barItemPadding
    property int spacing: 6
    property bool hoverEnabled: true
    property bool active: false
    readonly property bool hovered: mouse.containsMouse
    //  True once the pointer has rested on the item for a moment. Bar
    //  popups hang off this so they don't flicker as you sweep past.
    property bool hoveredLong: false

    signal clicked(var mouse)
    signal rightClicked(var mouse)
    signal middleClicked(var mouse)
    signal scrolled(real delta)

    implicitWidth: layout.implicitWidth + root.padding * 2
    implicitHeight: Config.barHeight

    color: root.active ? Theme.fg : (root.hoverEnabled && mouse.containsMouse ? Theme.surface : "transparent")

    Behavior on color {
        ColorAnimation {
            duration: Config.animFast
        }
    }

    onHoveredChanged: {
        if (!root.visible) { hoverTimer.stop(); root.hoveredLong = false; return; }
        if (root.hovered && Config.barPopups) {
            hoverTimer.restart();
        } else {
            hoverTimer.stop();
            root.hoveredLong = false;
        }
    }

    onVisibleChanged: if (!root.visible) { hoverTimer.stop(); root.hoveredLong = false; }

    Timer {
        id: hoverTimer


        interval: Config.popupDelay

        onTriggered: root.hoveredLong = root.visible && root.hovered && Config.barPopups
    }

    Row {
        id: layout

        anchors.centerIn: parent
        spacing: root.spacing
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

        onClicked: event => {
            if (event.button === Qt.RightButton)
                root.rightClicked(event);
            else if (event.button === Qt.MiddleButton)
                root.middleClicked(event);
            else
                root.clicked(event);
        }

        onWheel: event => {
            root.scrolled(event.angleDelta.y);
        }
    }
}
