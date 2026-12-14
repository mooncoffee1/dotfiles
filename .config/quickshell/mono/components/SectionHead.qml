//  mono :: a section heading
//
//  The word, then a rule made of characters running out to the edge.
//  Drawn rather than ruled on purpose: a 1px Rectangle reads as a border
//  and boxes the content in, where a row of dots reads as a continuation
//  of the label - which is what a heading is.

import QtQuick
import qs.config

Item {
    id: head

    property string text: ""
    property string mark: "."
    property color textColor: Theme.fgDim

    //  Something to put at the right end: a count, a state, a reading.
    property string trailing: ""
    property color trailingColor: Theme.fgFaint

    width: parent ? parent.width : 0
    implicitHeight: 18
    height: implicitHeight

    MonoText {
        id: label

        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: head.text
        color: head.textColor
        font.pixelSize: Config.fontSmall
        font.letterSpacing: Config.fontSpacing
    }

    MonoText {
        id: trail

        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: head.trailing
        color: head.trailingColor
        font.pixelSize: Config.fontSmall
        visible: head.trailing !== ""
    }

    //  Long enough for any panel width and clipped to what is left. The
    //  alternative is measuring the font and counting characters, which
    //  is a lot of arithmetic for a dotted line.
    MonoText {
        anchors.left: label.right
        anchors.leftMargin: Config.spaceNormal
        anchors.right: trail.visible ? trail.left : parent.right
        anchors.rightMargin: trail.visible ? Config.spaceNormal : 0
        anchors.verticalCenter: parent.verticalCenter
        clip: true
        horizontalAlignment: Text.AlignLeft
        text: head.mark.repeat(160)
        color: Theme.fgFaint
        font.family: Config.fontMono
        font.pixelSize: Config.fontSmall
        font.letterSpacing: 2
        opacity: 0.55
    }
}
