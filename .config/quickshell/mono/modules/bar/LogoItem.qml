//  mono :: the logo
//
//  Far left of the bar, before the workspaces. Click opens settings,
//  right click opens it on a particular page.
//
//  Drawn as text rather than as an image: /\/\ is the shell's own mark,
//  it costs nothing, it scales with the font, and it takes the theme's
//  colour like everything else here. An icon would be the only raster in
//  the entire bar.

import QtQuick
import qs.config
import qs.components
import qs.services

BarItem {
    id: root

    //  Set by the bar so the item can open the window.
    property var settings: null

    padding: 8

    onClicked: {
        if (root.settings)
            root.settings.toggle();
    }

    onRightClicked: {
        if (root.settings)
            root.settings.page = "system";
        if (root.settings)
            root.settings.open();
    }

    MonoText {
        text: "/\\/\\"
        color: root.active || root.hovered ? Theme.fg : Theme.fgDim
        font.family: Config.fontMono
        font.letterSpacing: 0
    }

    BarPopup {
        anchorItem: root
        shown: root.hoveredLong

        Column {
            spacing: 5

            MonoText {
                text: "mono"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                font.letterSpacing: 1
            }

            MonoText {
                text: Recorder.recording ? "recording  ·  " + Recorder.elapsed : "settings"
                color: Recorder.recording ? Theme.urgent : Theme.fg
            }

            MonoText {
                text: "click settings  ·  right the system panel"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }
    }
}
