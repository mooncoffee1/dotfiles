//  mono :: active window title

import QtQuick
import Quickshell.Hyprland
import qs.config
import qs.components

BarItem {
    id: root

    readonly property string title: Hyprland.activeToplevel?.title ?? ""

    readonly property string shortTitle: {
        const chars = Array.from(root.title);
        return chars.length > 20 ? chars.slice(0, 19).join("") + "…" : root.title;
    }

    property int titleLimit: Config.barTitleWidth

    hoverEnabled: false
    padding: 4

    MonoText {
        text: root.shortTitle
        color: Theme.fgDim
        elide: Text.ElideRight
        width: Math.min(implicitWidth, Config.barTitleWidth, root.titleLimit)
    }
}
