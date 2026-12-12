//  mono :: segmented picker
//
//  A label with a short row of mutually exclusive options on the right -
//  80/90/100, 60/120. The chosen one inverts, the way the active workspace
//  does, so the state is readable without a dot or a tick.
//
//  width comes from the parent, the way ControlRow takes it: an Item does
//  not size itself from anchored children, so without this the row is zero
//  wide and the options anchor themselves off the left edge of the panel.
//
//  `enabled` is Item's own, not a redeclared one. Shadowing it would have
//  left the real property untouched, so a disabled row would still take
//  clicks - and QML propagates enabled to children for free.

import QtQuick
import qs.config

Item {
    id: root

    property string label: ""
    //  [{ "text": "80%", "value": 80 }, ...]
    property var options: []
    property var current: null

    signal picked(var value)

    width: parent ? parent.width : 260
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
                    : (segMouse.containsMouse ? Theme.surface : "transparent")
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
                    hoverEnabled: true

                    onClicked: root.picked(seg.modelData.value)
                }
            }
        }
    }
}
