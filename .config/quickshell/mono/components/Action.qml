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
    property bool primary: false
    readonly property bool hovered: press.containsMouse
    readonly property bool inverted: !button.dim && (button.primary || press.containsMouse)
    property bool parentInverted: false

    //  What "on" looks like. Everything is Theme.fg unless the state
    //  itself means something - a performance profile that costs battery
    //  is worth saying in a colour.
    property color accent: Theme.fg

    signal activated

    implicitWidth: caption.implicitWidth + 18
    implicitHeight: 22
    width: implicitWidth
    height: implicitHeight

    opacity: button.dim ? 0.65 : 1
    color: button.inverted ? (button.parentInverted ? Theme.bg : Theme.fg) : "transparent"
    border.width: 1
    border.color: button.parentInverted ? Theme.bg : button.inverted || button.lit ? Theme.fg : Theme.border

    MonoText {
        id: caption

        anchors.centerIn: parent
        text: button.label
        color: button.parentInverted ? (button.inverted ? Theme.fg : Theme.bg) : button.inverted ? Theme.bg : button.lit ? Theme.fg : Theme.fgDim
        font.pixelSize: Config.fontSmall
        font.letterSpacing: Config.fontSpacing
    }

    MouseArea {
        id: press

        anchors.fill: parent
        hoverEnabled: true
        enabled: !button.dim

        onClicked: button.activated()
    }
}
