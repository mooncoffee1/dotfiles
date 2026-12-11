//  mono :: volume
//
//  Click to mute, scroll to adjust, right click opens pavucontrol if you
//  have it. The OSD reacts to the change, wherever the change came from.

import Quickshell
import qs.config
import qs.components
import qs.services

BarItem {
    id: root

    visible: Audio.ready

    onClicked: Audio.toggleMute()
    onRightClicked: Quickshell.execDetached(["pavucontrol"])
    onScrolled: delta => Audio.addVolume(delta > 0 ? 0.02 : -0.02)

    MonoText {
        text: Audio.muted ? "VOL --" : "VOL " + Audio.percent
        color: Audio.muted ? Theme.fgFaint : Theme.fg
    }
}
