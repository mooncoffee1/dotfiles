//  mono :: animations
//
//  Shows nothing while animations are on, because that is the normal
//  state and a bar item reading "everything is as you left it" is noise.
//  It appears only once they are off, so the bar becomes the reminder
//  that you flipped something - and clicking it puts them back.
//
//  The toggle is SUPER+SHIFT+A either way, which is the half that works
//  when this module is invisible.

import QtQuick
import qs.config
import qs.components
import qs.services

BarItem {
    id: root

    padding: 4

    //  Hidden in the good case. Nothing else in the bar depends on this
    //  slot's width, so appearing and vanishing shifts only itself.
    visible: !Animations.enabled

    onClicked: Animations.toggle()

    MonoText {
        text: "STATIC"
        color: Theme.fgFaint
    }

    BarPopup {
        anchorItem: root
        shown: root.hoveredLong

        Column {
            spacing: 5

            MonoText {
                text: "ANIMATIONS"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                font.letterSpacing: 1
            }

            MonoText {
                text: "Off"
                color: Theme.fg
            }

            MonoText {
                text: "windows, workspaces and layers move without easing"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
            }

            MonoText {
                text: "click restores them   super+shift+a toggles"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }
    }
}
