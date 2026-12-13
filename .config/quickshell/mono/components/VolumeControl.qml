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
        fill: root.fill
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton

        onClicked: root.toggled()

        onWheel: wheel => {
            const next = root.value + (wheel.angleDelta.y > 0 ? root.step : -root.step);
            root.adjusted(Math.max(0, Math.min(1, next)));
        }
    }
}
