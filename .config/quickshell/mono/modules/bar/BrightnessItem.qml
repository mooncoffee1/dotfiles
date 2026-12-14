//  mono :: brightness
//
//  Left toggles night light, scroll changes the level. Hover for the
//  detail - no panel, nothing to click inside.
//
//  Night light moved from right-click to left: with the panel gone, left
//  is the primary action on every module in this bar.

import QtQuick
import qs.config
import qs.components
import qs.services

BarItem {
    id: root

    //  Hidden on a machine with no backlight.
    visible: Brightness.available

    onClicked: NightLight.toggle()
    //  The step is configurable; this was the one place still hard
    //  coded, so the bar and the keys moved in different amounts.
    onScrolled: delta => Brightness.add(delta > 0 ? Config.brightnessStep : -Config.brightnessStep)

    MonoText {
        font.family: Config.fontMono
        font.letterSpacing: 0
        text: "BRI " + Config.fixedNumber(Brightness.percent, 3) + (NightLight.active ? "~" : " ")
        //  The one warm colour in the shell, and it earns it: this is the
        //  only way to see at a glance that the screen is being tinted.
        color: NightLight.active ? Theme.fgDim : Theme.fg
    }

    BarPopup {
        anchorItem: root
        shown: root.hoveredLong

        Column {
            width: Config.popupWidth
            spacing: 5

            MonoText {
                text: "display"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                font.letterSpacing: 1
            }

            //  The same warm tone the bar glyph takes while night light
            //  is on, so the popup and the bar never disagree.
            SegmentMeter {
                value: Brightness.percent / 100
                label: Brightness.percent + "%"
                widest: "100%"
                fill: NightLight.active && Config.meterColorCoded
                    ? Theme.fgDim
                    : Theme.fg
            }

            MonoText {
                text: NightLight.active
                    ? "night light on  ·  " + NightLight.temperature + "K"
                    : "night light off"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
            }

            MonoDivider { width: parent.width; height: 1; color: Theme.border }

            MonoText {
                text: "click night light  ·  scroll level"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }
    }
}
