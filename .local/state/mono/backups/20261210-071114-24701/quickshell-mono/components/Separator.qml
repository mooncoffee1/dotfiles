//  mono :: separator
//
//  One pixel, centred vertically in the bar. Full-height so it can sit
//  inside a Row without needing anchors of its own.

import QtQuick
import qs.config

Item {
    id: root

    property color lineColor: Theme.border
    property real fraction: 0.45

    implicitWidth: 1
    implicitHeight: Config.barHeight

    Rectangle {
        anchors.centerIn: parent
        width: 1
        height: Math.round(root.height * root.fraction)
        color: root.lineColor
    }
}
