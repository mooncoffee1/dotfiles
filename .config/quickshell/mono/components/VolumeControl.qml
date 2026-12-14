//  mono :: a volume you can scroll
//
//  The bar's own gesture in a box: scroll to change, click to mute.
//  Deliberately not a slider - there is no handle anywhere in this shell,
//  and a meter made of characters has nowhere to put one.

import QtQuick
import qs.config

Item {
    id: root

    property real value: 0
    property string label: ""
    property string widest: "100%"
    property color fill: Theme.fg
    property bool inverted: false
    property real step: 0.05

    signal adjusted(real value)
    signal toggled

    width: parent ? parent.width : Config.popupWidth
    implicitHeight: meter.implicitHeight
    height: implicitHeight

    SegmentMeter {
        id: meter

        width: root.width
        value: root.value
        label: root.label
        widest: root.widest
        fill: root.inverted ? Theme.bg : root.fill
        ink: root.inverted ? Theme.bg : Theme.fg
        track: root.inverted ? Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.48) : Theme.fgFaint
        brackets: root.inverted ? Theme.bg : Theme.fgFaint
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        //  Clicking the bar puts the level where you clicked, and dragging
        //  along it keeps setting - which is what everyone expects of a
        //  bar, handle or no handle.
        //
        //  Clicking the reading in front of it mutes instead. Mapping that
        //  part of the width onto a value would mean the "42%" itself was
        //  a click target that silences the stream, which is the opposite
        //  of what it looks like it does.
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton || mouse.x < meter.barX) {
                root.toggled();
                return;
            }
            root.adjusted(meter.valueAt(mouse.x));
        }

        onPositionChanged: mouse => {
            if (pressed && mouse.x >= meter.barX)
                root.adjusted(meter.valueAt(mouse.x));
        }

        onWheel: wheel => {
            const next = root.value + (wheel.angleDelta.y > 0 ? root.step : -root.step);
            root.adjusted(Math.max(0, Math.min(1, next)));
        }
    }
}
