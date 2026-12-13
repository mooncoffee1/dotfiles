//  mono :: key on the left, value on the right
//
//  The row the battery popup has always drawn inline, lifted out so the
//  settings window speaks in the same units rather than inventing a
//  second kind of row.

import QtQuick
import qs.config

Item {
    id: row

    property string key: ""
    property string value: ""
    property color keyColor: Theme.fgFaint
    property color valueColor: Theme.fgDim

    width: parent ? parent.width : 0
    implicitHeight: 20
    height: implicitHeight

    MonoText {
        anchors.left: row.left
        anchors.verticalCenter: row.verticalCenter
        text: row.key
        color: row.keyColor
        font.pixelSize: Config.fontSmall
    }

    //  Held to half the row so a long device name runs out of room
    //  instead of running under the key.
    MonoText {
        anchors.right: row.right
        anchors.verticalCenter: row.verticalCenter
        width: row.width / 2
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideRight
        text: row.value
        color: row.valueColor
        font.pixelSize: Config.fontSmall
    }
}
