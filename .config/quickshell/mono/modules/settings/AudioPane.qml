//  mono :: settings / audio

import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

PaneBody {
    id: pane

    //  Tracking every PipeWire node costs something, so it only happens
    //  while this pane is the open one.
    Binding {
        target: Devices
        property: "active"
        value: pane.visible
    }

    PaneHeader { text: "OUTPUT" }

    Repeater {
        model: Devices.sinks

        ControlRow {
            required property var modelData

            readonly property bool current: Audio.sink && Audio.sink.id === modelData.id

            label: Devices.labelFor(modelData)
            detail: current ? "[default]" : ""
            selected: current

            onClicked: Devices.makeDefault(modelData)
        }
    }

    PaneNote {
        text: "no outputs found"
        visible: Devices.sinks.length === 0
    }

    ControlSlider {
        label: "Volume"
        detail: Audio.muted ? "muted" : Audio.percent + "%"
        value: Audio.volume

        onMoved: v => Audio.setVolume(v)
    }

    ControlRow {
        label: "Mute output"
        detail: Audio.muted ? "[ON]" : "[OFF]"
        selected: Audio.muted

        onClicked: Audio.toggleMute()
    }

    PaneHeader { text: "INPUT" }

    Repeater {
        model: Devices.sources

        ControlRow {
            required property var modelData

            readonly property bool current: Audio.source && Audio.source.id === modelData.id

            label: Devices.labelFor(modelData)
            detail: current ? "[default]" : ""
            selected: current

            onClicked: Devices.makeDefault(modelData)
        }
    }

    ControlSlider {
        label: "Microphone"
        detail: Audio.micMuted ? "muted" : Audio.micPercent + "%"
        value: Audio.micVolume

        onMoved: v => Audio.setMicVolume(v)
    }

    ControlRow {
        label: "Mute microphone"
        detail: Audio.micMuted ? "[ON]" : "[OFF]"
        selected: Audio.micMuted

        onClicked: Audio.toggleMicMute()
    }

    PaneHeader { text: "MORE" }

    ControlRow {
        label: "Per-application volumes"
        detail: "pavucontrol >"
        primary: true

        onClicked: Quickshell.execDetached(["pavucontrol"])
    }
}
