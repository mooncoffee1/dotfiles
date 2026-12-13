//  mono :: a small bordered button
//
//  The shape the notification centre's dnd/clear buttons already use,
//  lifted out so the settings panels do not each grow their own.
//
//  `dim` is for a button that is present but has nothing to do - reset
//  on a value nobody has changed. Greyed and inert rather than hidden,
//  so the row does not change width the moment you touch it.

import QtQuick
import qs.config

Rectangle {
    id: button

    property string label: ""
    property bool lit: false
    property bool dim: false

    //  What "on" looks like. Everything is Theme.fg unless the state
    //  itself means something - a performance profile that costs battery
    //  is worth saying in a colour.
    property color accent: Theme.fg

    signal activated

    implicitWidth: caption.implicitWidth + 18
    implicitHeight: 22
    width: implicitWidth
    height: implicitHeight

    opacity: button.dim ? 0.4 : 1
    color: button.lit ? button.accent
        : (press.containsMouse && !button.dim ? Theme.surface : "transparent")
    border.width: 1
    border.color: button.lit ? button.accent : Theme.border

    MonoText {
        id: caption

        anchors.centerIn: parent
        text: button.label
        color: button.lit ? Theme.bg : Theme.fgDim
        font.pixelSize: Config.fontSmall
        font.letterSpacing: 1
    }

    MouseArea {
        id: press

        anchors.fill: parent
        hoverEnabled: true
        enabled: !button.dim

        onClicked: button.activated()
    }
}
