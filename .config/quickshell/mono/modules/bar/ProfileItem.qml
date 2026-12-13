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
    //  Stepping backwards moved to the wheel, which was free here.
    onScrolled: delta => Profiles.cycle(delta < 0)
    onRightClicked: Panel.show("power")
    onMiddleClicked: Panel.show("power")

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
            spacing: 5

            MonoText {
                text: "power profile"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                font.letterSpacing: 1
            }

            MonoText {
                text: Profiles.label
                color: Theme.fg
            }

            MonoText {
                text: Profiles.performanceAvailable
                    ? "saver  ·  balanced  ·  performance"
                    : "saver  ·  balanced"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }

            MonoText {
                text: "click steps forward  ·  right steps back"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }
    }
}
