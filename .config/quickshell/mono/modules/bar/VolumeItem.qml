//  mono :: volume
//
//  Left mutes, right opens pavucontrol, scroll changes the level. Hover for
//  the detail - no panel, nothing to click inside.

import QtQuick
import qs.config
import qs.components
import qs.services

BarItem {
    id: root

    onClicked: Audio.toggleMute()
    onRightClicked: Centre.show("output")
    onScrolled: delta => Audio.addVolume(delta > 0 ? 0.02 : -0.02)

    MonoText {
        font.family: Config.fontMono
        font.letterSpacing: 0
        text: !Audio.ready || Audio.muted
            ? Audio.sinkLabel.padEnd(3, " ") + "  --"
            : Audio.sinkLabel.padEnd(3, " ") + " " + Config.fixedNumber(Math.round(Audio.volume * 100), 3)
        color: Audio.muted ? Theme.fgFaint : Theme.fg
    }

    BarPopup {
        anchorItem: root
        shown: root.hoveredLong

        Column {
            width: Config.popupWidth
            spacing: 5

            MonoText {
                text: "volume"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                font.letterSpacing: 1
            }

            //  Red when muted: the number still reads 35%, so the colour
            //  is the only thing saying you will not hear it.
            SegmentMeter {
                value: Audio.volume
                label: Audio.muted ? "mute" : Math.round(Audio.volume * 100) + "%"
                widest: "100%"
                fill: Audio.muted && Config.meterColorCoded ? Theme.bad : Theme.fg
            }

            MonoText {
                text: String(Audio.sink?.description ?? "")
                width: parent.width
                elide: Text.ElideRight
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                visible: text !== ""
            }

            MonoText {
                text: "mic " + (Audio.micMuted ? "muted" : "live")
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }

            MonoDivider { width: parent.width; height: 1; color: Theme.border }

            MonoText {
                text: "click mute  ·  right mixer  ·  scroll level"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }
    }
}
