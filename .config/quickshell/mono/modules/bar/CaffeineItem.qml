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

    MonoText {
        text: "IDLE"
        color: Caffeine.active ? Theme.fg : Theme.fgFaint
    }

    BarPopup {
        anchorItem: root
        shown: root.hoveredLong

        Column {
            id: popupBody

            //  Set by the longest line that carries its own width. The
            //  head and the rule stretch to fill it, so measuring those
            //  would be circular - they are left out of the sum.
            width: Math.max(value.implicitWidth, detail.implicitWidth,
                hint.implicitWidth, 200)
            spacing: 6

            SectionHead {
                width: popupBody.width
                text: "idle"
            }

            MonoText {
                id: value

                text: Caffeine.active ? "stay awake" : "idle allowed"
                color: Theme.fg
            }

            MonoText {
                id: detail

                text: Caffeine.active
                    ? "the screen will not blank and nothing will suspend"
                    : "the normal idle and suspend policy applies"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
            }

            Rectangle {
                width: popupBody.width
                height: 1
                color: Theme.border
            }

            MonoText {
                id: hint

                text: "click toggles"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }
    }
}
