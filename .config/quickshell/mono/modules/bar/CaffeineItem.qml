//  mono :: idle inhibitor
//
//  "IDLE", bright while the inhibitor is on and faint while it is off.
//  Colour rather than a filled block: an inverted background is a heavy
//  thing to put on the bar for a state you toggle often. The word never
//  changes, so the module never resizes either.

import QtQuick
import qs.config
import qs.components
import qs.services

BarItem {
    id: root

    padding: 4

    onClicked: Caffeine.toggle()
    onRightClicked: Panel.show("power")
    onMiddleClicked: Panel.show("power")

    MonoText {
        text: "IDLE"
        color: Caffeine.active ? Theme.fg : Theme.fgFaint
    }

    BarPopup {
        anchorItem: root
        shown: root.hoveredLong

        Column {
            spacing: 5

            MonoText {
                text: "idle"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                font.letterSpacing: 1
            }

            MonoText {
                text: Caffeine.active ? "stay awake" : "idle allowed"
                color: Theme.fg
            }

            MonoText {
                text: Caffeine.active
                    ? "the screen will not blank and nothing will suspend"
                    : "the normal idle and suspend policy applies"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
            }

            MonoText {
                text: "click toggles"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }
    }
}
