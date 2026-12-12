// Left-click opens the panel like every other item, right-click mutes,
// scroll adjusts without opening anything.
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.config
import qs.components
import qs.services

BarItem {
    id: root
    onClicked: popup.toggle()
    onRightClicked: Audio.toggleMute()
    onScrolled: delta => Audio.addVolume(delta > 0 ? 0.02 : -0.02)
    MonoText {
        text: !Audio.ready || Audio.muted
            ? Audio.sinkLabel + " --"
            : Audio.sinkLabel + " " + Audio.percent
        color: !Audio.ready || Audio.muted ? Theme.fgFaint : Theme.fg
    }
    ControlPopup {
        id: popup
        anchorItem: root
        panelWidth: 300
        title: "VOLUME"
        readonly property var devices: visible ? Array.from(Pipewire.nodes?.values ?? []).filter(n => n && !n.isStream && n.audio) : []
        readonly property var outputs: devices.filter(n => n.isSink)
        readonly property var inputs: devices.filter(n => !n.isSink)
        PwObjectTracker { objects: popup.devices }

        //  The levels first: changing them is what this panel is opened for
        //  most of the time, and switching device is the rarer errand.
        ControlSlider {
            label: Audio.sinkIsBluetooth ? "Volume (bluetooth)" : "Volume"
            detail: Audio.muted ? "muted" : Audio.percent + "%"
            value: Audio.muted ? 0 : Audio.volume
            enabled: Audio.ready

            onMoved: v => {
                //  Dragging a muted slider means you want to hear it.
                if (Audio.muted && v > 0)
                    Audio.toggleMute();
                Audio.setVolume(v);
            }
        }

        ControlSlider {
            label: "Microphone"
            detail: Audio.micMuted ? "muted" : Audio.micPercent + "%"
            value: Audio.micMuted ? 0 : Audio.micVolume
            enabled: Audio.micReady

            onMoved: v => {
                if (Audio.micMuted && v > 0)
                    Audio.toggleMicMute();
                Audio.setMicVolume(v);
            }
        }

        Rectangle { width: parent.width; height: 1; color: Theme.border }

        MonoText { text: "OUTPUT"; color: Theme.fgDim; font.pixelSize: Config.fontSmall }
        Flickable {
            width: parent.width
            height: Math.min(outList.implicitHeight, 168)
            contentWidth: width
            contentHeight: outList.implicitHeight
            clip: true
            Column {
                id: outList
                width: parent.width
                Repeater {
                    model: popup.outputs
                    ControlRow {
                        required property var modelData
                        label: modelData.description || modelData.nickname || modelData.name
                        selected: modelData === Pipewire.defaultAudioSink
                        detail: selected ? "ACTIVE" : ""
                        onClicked: Pipewire.preferredDefaultAudioSink = modelData
                    }
                }
                MonoText { visible: popup.outputs.length === 0; text: "No output available"; color: Theme.fgFaint }
            }
        }
        MonoText { text: "INPUT"; color: Theme.fgDim; font.pixelSize: Config.fontSmall }
        Flickable {
            width: parent.width
            height: Math.min(inList.implicitHeight, 168)
            contentWidth: width
            contentHeight: inList.implicitHeight
            clip: true
            Column {
                id: inList
                width: parent.width
                Repeater {
                    model: popup.inputs
                    ControlRow {
                        required property var modelData
                        label: modelData.description || modelData.nickname || modelData.name
                        selected: modelData === Pipewire.defaultAudioSource
                        detail: selected ? "ACTIVE" : ""
                        onClicked: Pipewire.preferredDefaultAudioSource = modelData
                    }
                }
                MonoText { visible: popup.inputs.length === 0; text: "No input available"; color: Theme.fgFaint }
            }
        }
        ControlRow { label: "Advanced audio settings"; detail: ">"; onClicked: { popup.close(); Quickshell.execDetached(["pavucontrol"]); } }
    }
}
