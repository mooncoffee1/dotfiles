import QtQuick
import qs.config
import qs.components
import qs.services

BarItem {
    id: root
    padding: 4
    onClicked: Caffeine.toggle()
    MonoText {
        text: Caffeine.active ? "AWAKE" : "IDLE"
        color: Caffeine.active ? Theme.fg : Theme.fgFaint
        font.pixelSize: Config.fontSmall
    }
    BarPopup {
        anchorItem: root
        shown: root.hoveredLong
        Column {
            spacing: 4
            MonoText { text: Caffeine.active ? "Caffeine enabled" : "Normal idle policy" }
            MonoText { text: "Click to toggle idle inhibition"; color: Theme.fgDim; font.pixelSize: Config.fontSmall }
        }
    }
}
