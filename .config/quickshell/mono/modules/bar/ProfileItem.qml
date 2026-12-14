//  mono :: power profile
//
//  Three positions on a slider drawn in text: "o--" saver, "-o-" balanced,
//  "--o" performance. Monospaced, so the marker sits in exactly the same
//  three places whichever one is active and the module never resizes.
//
//  Click steps forward, right-click steps back.

import QtQuick
import qs.config
import qs.components
import qs.services

BarItem {
    id: root

    padding: 4
    visible: Profiles.available

    onClicked: Profiles.cycle(false)
    onRightClicked: Profiles.cycle(true)
    //  Kept from the panel work: the wheel steps too, which it did not
    //  before and costs nothing.
    onScrolled: delta => Profiles.cycle(delta < 0)

    MonoText {
        text: {
            if (Profiles.isSaver)
                return "o--";
            if (Profiles.isPerformance)
                return "--o";
            return "-o-";
        }
        color: Profiles.isPerformance ? Theme.fg : Theme.fgDim
        font.family: Config.fontMono
        font.letterSpacing: 0
    }

    BarPopup {
        anchorItem: root
        shown: root.hoveredLong

        Column {
            id: popupBody

            //  Set by the longest line in the popup. Only the rule
            //  stretches to fill it, and measuring that would be
            //  circular, so it is the one thing left out of the sum.
            width: Math.max(head.implicitWidth, value.implicitWidth,
                hint.implicitWidth, 200)
            spacing: 6

            MonoText {
                id: head

                text: "power profile"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                font.letterSpacing: 1
            }

            MonoText {
                id: value

                text: Profiles.label
                color: Theme.fg
            }

            MonoDivider {
                width: popupBody.width
                height: 1
                color: Theme.border
            }

            MonoText {
                id: hint

                text: "click steps forward  ·  right steps back"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }
    }
}
