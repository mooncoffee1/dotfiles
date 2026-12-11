import QtQuick
import Quickshell
import qs.config
import qs.components

BarItem {
    id: root
    padding: 5
    onClicked: Quickshell.execDetached(["kdeconnect-app"])
    onRightClicked: Quickshell.execDetached(["kdeconnect-cli", "--refresh"])
    MonoText {
        text: "PHONE"
        color: Theme.fgDim
        font.pixelSize: Config.fontSmall
    }
}
