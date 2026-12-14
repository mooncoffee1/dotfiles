//  mono :: control centre, one switch
//
//  A tile in the 2x2 block: a word, its current reading, and a border
//  that brightens when the thing is on. While the pointer is over it the
//  reading swaps for the gesture hint, because a tile this size has no
//  room to say both at once.

import QtQuick
import qs.config
import qs.components

Rectangle {
    id: tile

    property string caption: ""
    property string state_: ""
    property string hint: ""
    property bool on: false
    property bool warn: false

    //  What the tile fills with when it is on. White is the shell's
    //  word for active - the workspace chip and the dnd button both use
    //  it - but a tile that means something while it is on can fill
    //  with a colour of its own instead.
    property color tone: Theme.fg

    signal clicked
    signal rightClicked

    //  Off reads as a rule rather than a word or a blank: at a glance the
    //  eye sorts four tiles into on and off without reading any of them.
    //  A warning keeps its own word, because "muted" is worth reading.
    readonly property string reading: tile.on || tile.warn ? tile.state_ : "----"

    implicitHeight: 46
    height: implicitHeight

    //  On is drawn the way this shell draws active everywhere else - the
    //  workspace chip, the dnd button - filled, with the text knocked
    //  out of it. Off is quiet: no fill, a faint caption and ---- for a
    //  reading. A muted input overrides the border either way, because
    //  that one is worth noticing.
    color: tile.on ? tile.tone
        : press.containsMouse ? Theme.surface : "transparent"
    opacity: tile.on && press.containsMouse ? 0.85 : 1
    border.width: 1
    border.color: tile.warn && Config.meterColorCoded ? Theme.bad
        : tile.on ? tile.tone
        : press.containsMouse ? Theme.borderActive : Theme.border

    Column {
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - 20
        spacing: 1

        MonoText {
            width: parent.width
            elide: Text.ElideRight
            text: tile.caption
            color: tile.on ? Theme.bg : Theme.fgFaint
            font.pixelSize: Config.fontSmall
            font.letterSpacing: 1
        }

        MonoText {
            width: parent.width
            elide: Text.ElideRight
            text: press.containsMouse && tile.hint !== "" ? tile.hint : tile.reading
            color: tile.on ? Theme.bg
                : tile.warn && Config.meterColorCoded ? Theme.bad : Theme.fgFaint
            opacity: tile.on ? 0.7 : 1
            font.pixelSize: Config.fontSmall
        }
    }

    MouseArea {
        id: press

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        onClicked: mouse => {
            if (mouse.button === Qt.RightButton)
                tile.rightClicked();
            else
                tile.clicked();
        }
    }
}
