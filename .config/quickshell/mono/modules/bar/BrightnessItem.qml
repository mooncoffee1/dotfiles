//  mono :: screen brightness
//
//  Hidden on machines with no backlight. Scroll to adjust, click for the
//  panel, right-click to toggle the night light without opening anything.

import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

BarItem {
    id: root

    visible: Brightness.available

    onClicked: popup.toggle()
    onRightClicked: NightLight.toggle()
    onScrolled: delta => Brightness.add(delta > 0 ? 5 : -5)

    MonoText {
        text: "BRI " + Brightness.percent
        color: NightLight.active ? "#d6b58d" : Theme.fg
    }

    ControlPopup {
        id: popup

        anchorItem: root
        panelWidth: 240
        title: "DISPLAY"

        ControlSlider {
            label: "Screen"
            detail: Brightness.percent + "%"
            value: Brightness.percent / 100
            step: 0.05

            //  brightnessctl refuses 0 on most panels and a black screen you
            //  cannot see to fix is a poor outcome either way, so the floor
            //  is 1 rather than 0.
            onMoved: v => Brightness.set(Math.max(1, Math.round(v * 100)))
        }

        ControlRow {
            label: "Night light"
            detail: NightLight.active ? "ON" : "OFF"
            selected: NightLight.active

            onClicked: NightLight.toggle()
        }

        //  2500K is as warm as this is worth going, 6500K is daylight.
        //  Usable with the night light off too: it sets what the next
        //  toggle will start at.
        ControlSlider {
            label: "Warmth"
            detail: NightLight.temperature + "K"
            value: (NightLight.temperature - 2500) / (6500 - 2500)
            step: 0.1

            onMoved: v => NightLight.setTemperature(2500 + v * (6500 - 2500))
        }
    }
}
