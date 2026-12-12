//  mono :: idle inhibitor
//
//  "[_]D" a mug, idle allowed. "~[_]D" the same mug steaming, nothing is
//  going to sleep. Click toggles.
//
//  Monospaced and padded to a constant five characters, so switching it on
//  cannot shove the modules to its left along the bar.

import QtQuick
import qs.config
import qs.components
import qs.services

BarItem {
    id: root

    padding: 4
    active: Caffeine.active

    onClicked: Caffeine.toggle()

    MonoText {
        text: Caffeine.active ? "~[_]D" : " [_]D"
        color: {
            if (root.active)
                return Theme.bg;
            return Theme.fgFaint;
        }
        font.family: Config.fontMono
        font.letterSpacing: 0
    }

    BarPopup {
        anchorItem: root
        shown: root.hoveredLong

        Column {
            spacing: 5

            MonoText {
                text: "IDLE"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                font.letterSpacing: 1
            }

            MonoText {
                text: Caffeine.active ? "Stay awake" : "Idle allowed"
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
