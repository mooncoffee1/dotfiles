//  mono :: screen brightness
//
//  Hidden on machines with no backlight. Scroll to adjust.

import qs.config
import qs.components
import qs.services

BarItem {
    id: root

    visible: Brightness.available

    onRightClicked: NightLight.toggle()

    onScrolled: delta => Brightness.add(delta > 0 ? 5 : -5)

    MonoText {
        text: "BRI " + Brightness.percent
        color: NightLight.active ? "#d6b58d" : Theme.fg
    }
}
