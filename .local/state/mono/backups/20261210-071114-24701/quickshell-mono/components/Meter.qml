//  mono :: meter
//
//  Flat 0-1 bar, centred vertically in whatever height it is given, so it
//  can sit in a Row without anchors.

import QtQuick
import qs.config

Item {
    id: root

    property real value: 0
    property int thickness: 3
    property color fillColor: Theme.fg
    property color trackColor: Theme.border

    readonly property real clamped: Math.max(0, Math.min(1, root.value))

    implicitWidth: 30
    implicitHeight: root.thickness

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: root.thickness
        color: root.trackColor
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width * root.clamped
        height: root.thickness
        color: root.fillColor

        Behavior on width {
            NumberAnimation {
                duration: Config.animFast
                easing.type: Easing.OutQuad
            }
        }
    }
}
