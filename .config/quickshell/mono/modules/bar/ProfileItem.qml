import QtQuick
import qs.config
import qs.components
import qs.services

BarItem {
    id: root
    onClicked: Profiles.cycle(false)
    onRightClicked: Profiles.cycle(true)
    MonoText { text: Profiles.shortLabel; color: Theme.fgDim }
    BarPopup {
        anchorItem: root
        shown: root.hoveredLong
        Column {
            spacing: 5
            MonoText { text: Profiles.label; color: Theme.fg }
            MonoText { text: Profiles.available ? "click to cycle power profile" : "enable a PowerProfiles D-Bus provider"; color: Theme.fgFaint; font.pixelSize: Config.fontSmall }
        }
    }
}
