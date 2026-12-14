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

            //  Set by the longest line in the popup. Only the rule
            //  stretches to fill it, and measuring that would be
            //  circular, so it is the one thing left out of the sum.
            width: Math.max(head.implicitWidth, value.implicitWidth,
                detail.implicitWidth, hint.implicitWidth, 200)
            spacing: 6

            MonoText {
                id: head

                text: "idle"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                font.letterSpacing: 1
            }

            MonoText {
                id: value

                //  A timed hold ends on its own, so the bar says when
                //  rather than letting it switch off unexplained.
                text: !Caffeine.active ? "idle allowed"
                    : Caffeine.until > 0
                        ? "stay awake  ·  " + Caffeine.minutesLeft + " min left"
                        : "stay awake"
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

            MonoDivider {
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
