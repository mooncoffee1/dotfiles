//  mono :: active window title

import QtQuick
import Quickshell.Hyprland
import qs.config
import qs.components

BarItem {
    id: root

    readonly property string title: Hyprland.activeToplevel?.title ?? ""

    property int titleLimit: Config.barTitleWidth

    hoverEnabled: false
    padding: 4

    MonoText {
        text: root.title
        color: Theme.fgDim
        elide: Text.ElideRight
        width: Math.min(implicitWidth, Config.barTitleWidth, root.titleLimit)
    }
}
