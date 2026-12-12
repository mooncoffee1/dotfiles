//  mono :: segmented picker
//
//  A label with a short row of mutually exclusive options on the right -
//  80/90/100, 60/120. The chosen one inverts, the way the active workspace
//  does, so the state is readable without a dot or a tick.

import QtQuick
import qs.config

Item {
    id: root

    property string label: ""
    //  [{ "text": "80%", "value": 80 }, ...]
    property var options: []
    property var current: null
    property bool enabled: true

    signal picked(var value)

    implicitHeight: 20
    height: implicitHeight

    MonoText {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: root.label
        color: root.enabled ? Theme.fgDim : Theme.fgFaint
        font.pixelSize: Config.fontSmall
    }

    Row {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        Repeater {
            model: root.options

            Rectangle {
                id: seg

                required property var modelData

                readonly property bool on: root.current === seg.modelData.value

                implicitWidth: segText.implicitWidth + 12
                width: implicitWidth
                height: 18
                color: seg.on ? Theme.fg
                    : (segMouse.containsMouse && root.enabled ? Theme.surface : "transparent")
                border.width: 1
                border.color: seg.on ? Theme.fg : Theme.border

                MonoText {
                    id: segText

                    anchors.centerIn: parent
                    text: String(seg.modelData.text)
                    color: seg.on ? Theme.bg : (root.enabled ? Theme.fgDim : Theme.fgFaint)
                    font.pixelSize: Config.fontSmall
                }

                MouseArea {
                    id: segMouse

                    anchors.fill: parent
                    hoverEnabled: root.enabled
                    enabled: root.enabled

                    onClicked: root.picked(seg.modelData.value)
                }
            }
        }
    }
}
