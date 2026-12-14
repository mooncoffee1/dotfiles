//  mono :: microphone
//
//  Only shown when the mic is muted or quiet, so it stays out of the way
//  until it matters. Click to unmute.

import qs.config
import qs.components
import qs.services

BarItem {
    id: root

    visible: Audio.micReady && (Audio.micMuted || Audio.micPercent < 20)

    onClicked: Audio.toggleMicMute()
    onRightClicked: Centre.show("input")
    onScrolled: delta => Audio.setMicVolume(Audio.micVolume + (delta > 0 ? 0.05 : -0.05))

    MonoText {
        font.family: Config.fontMono
        font.letterSpacing: 0
        text: Audio.micMuted ? "MIC OFF" : "MIC " + Config.fixedNumber(Audio.micPercent, 3)
        color: Audio.micMuted ? Theme.urgent : Theme.fgDim
    }
}
