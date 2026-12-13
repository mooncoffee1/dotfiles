//  mono :: control centre, an empty feed
//
//  Nothing has arrived. Rather than one stray line of text against a
//  large blank, the space gets a robot having a quiet moment.
//
//  Fourteen characters wide and eight rows tall: in a monospace face a
//  character is about twice as tall as it is wide, so eight rows of
//  fourteen is very close to a square on screen.
//
//  Nothing here anchors, because every row is positioned by the Column
//  and a positioner refuses to lay out a child that anchors itself.
//  Centring is done by giving each row the full width and letting the
//  text centre inside it.

import QtQuick
import qs.config
import qs.components

Column {
    id: root

    readonly property var art: [
        "    z z z     ",
        "      |       ",
        "   .-------.  ",
        "   | _   _ |  ",
        "   |  ___  |  ",
        "   '-------'  ",
        "    |     |   ",
        "   [_]   [_]  "
    ]

    spacing: 1

    Repeater {
        model: root.art

        MonoText {
            required property string modelData

            width: root.width
            horizontalAlignment: Text.AlignHCenter
            text: modelData
            color: Theme.fgFaint
            font.family: Config.fontMono
            font.pixelSize: Config.fontSmall
            font.letterSpacing: 0
        }
    }

    Item {
        width: root.width
        height: 12
    }

    MonoText {
        width: root.width
        horizontalAlignment: Text.AlignHCenter
        text: "nothing yet"
        color: Theme.fgFaint
        font.pixelSize: Config.fontSmall
        font.letterSpacing: 1
    }
}
