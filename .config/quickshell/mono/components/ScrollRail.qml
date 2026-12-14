//  mono :: scroll position
//
//  A hairline down the right edge of a Flickable, there only while there
//  is something to scroll and bright only while you are moving. Two
//  pixels wide: this is a position indicator, not a thing to grab - the
//  wheel and the keyboard already do the grabbing.

import QtQuick
import qs.config

Item {
    id: rail

    required property Flickable target

    //  Nothing to say when everything already fits.
    readonly property bool needed: rail.target
        && rail.target.contentHeight > rail.target.height + 1

    width: Config.scrollWidth
    visible: rail.needed
    opacity: rail.needed ? 1 : 0

    Rectangle {
        anchors.fill: parent
        color: Theme.border
        opacity: 0.35
    }

    Rectangle {
        id: thumb

        width: parent.width
        //  A ratio of nothing is still a thumb you can see.
        height: Math.max(20, rail.height * (rail.target?.visibleArea.heightRatio ?? 1))
        y: (rail.target?.visibleArea.yPosition ?? 0) * rail.height
        color: Theme.fgDim

        opacity: (rail.target?.moving ?? false) ? 1 : 0.45

        Behavior on opacity {
            NumberAnimation {
                duration: 220
            }
        }
    }
}
