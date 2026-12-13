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
    onRightClicked: Panel.show("audio")
    onMiddleClicked: Panel.show("audio")
    onScrolled: delta => Audio.setMicVolume(Audio.micVolume + (delta > 0 ? 0.05 : -0.05))

    MonoText {
        text: Audio.micMuted ? "MIC OFF" : "MIC " + Audio.micPercent
        color: Audio.micMuted ? Theme.urgent : Theme.fgDim
    }
}
