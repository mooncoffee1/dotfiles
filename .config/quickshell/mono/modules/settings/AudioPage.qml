//  mono :: settings / audio
//
//  What pavucontrol was for: pick the output, pick the input, and set
//  each application's volume on its own.
//
//  Every node is handed to the tracker, and only then classified.
//  Filtering on media.class to decide what to track was the wrong way
//  round: properties are empty until a node is bound, so the filter
//  matched nothing, so nothing was tracked, so the properties stayed
//  empty - and the applications list was permanently blank.

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.config
import qs.components
import qs.services

Item {
    id: page

    readonly property var allNodes: Pipewire.nodes?.values ?? []

    //  Binds `audio` and `properties` on everything, for as long as this
    //  page exists - which is only while the panel is open on it.
    PwObjectTracker {
        objects: page.allNodes
    }

    function classOf(n): string {
        return String(n?.properties?.["media.class"] ?? "");
    }

    function nodesOf(wanted: string): var {
        const out = [];
        for (let i = 0; i < page.allNodes.length; i++) {
            if (page.classOf(page.allNodes[i]) === wanted)
                out.push(page.allNodes[i]);
        }
        return out;
    }

    readonly property var sinks: page.nodesOf("Audio/Sink")
    readonly property var sources: page.nodesOf("Audio/Source")
    readonly property var playback: page.nodesOf("Stream/Output/Audio")
    readonly property var capture: page.nodesOf("Stream/Input/Audio")

    //  Nothing is classified until the tracker has bound at least one
    //  node, so an empty list early on is "not yet", not "none".
    readonly property bool bound: page.sinks.length > 0 || page.sources.length > 0

    function deviceName(n): string {
        const d = String(n?.description ?? "").trim();
        if (d !== "")
            return d;
        const nick = String(n?.nickname ?? "").trim();
        return nick !== "" ? nick : String(n?.name ?? "unknown");
    }

    //  An application names itself three different ways depending on what
    //  wrote the stream. Take the first that is actually there.
    function streamName(n): string {
        const p = n?.properties ?? ({});
        const app = String(p["application.name"] ?? "").trim();
        if (app !== "")
            return app;
        const binary = String(p["application.process.binary"] ?? "").trim();
        if (binary !== "")
            return binary;
        const d = String(n?.description ?? "").trim();
        return d !== "" ? d : String(n?.name ?? "stream");
    }

    function streamDetail(n): string {
        return String(n?.properties?.["media.name"] ?? "").trim();
    }

    function percent(n): string {
        return Math.round((n?.audio?.volume ?? 0) * 100) + "%";
    }

    function setVolume(n, v: real): void {
        if (n?.audio)
            n.audio.volume = Math.max(0, Math.min(1, v));
    }

    function toggleMute(n): void {
        if (n?.audio)
            n.audio.muted = !n.audio.muted;
    }

    //  Loud is worth a colour: past 100% PipeWire is amplifying, which is
    //  where clipping comes from.
    function volumeColour(v: real, muted: bool): color {
        if (!Config.meterColorCoded)
            return Theme.fg;
        if (muted)
            return Theme.fgFaint;
        if (v > 0.99)
            return Theme.urgent;
        return Theme.fg;
    }

    property string picking: ""

    function openPicker(which: string): void {
        const list = which === "output" ? page.sinks : page.sources;
        const chosen = which === "output" ? Pipewire.defaultAudioSink : Pipewire.defaultAudioSource;
        const out = [];
        for (let i = 0; i < list.length; i++) {
            out.push({
                "label": page.deviceName(list[i]),
                "detail": list[i] === chosen ? "in use" : "",
                "current": list[i] === chosen,
                "value": list[i]
            });
        }
        page.picking = which;
        chooser.title = which === "output" ? "output device" : "input device";
        chooser.items = out;
        chooser.open();
    }

    component PickerRow: Rectangle {
        id: pickRow

        property string caption: ""
        property string current: ""

        signal activated

        width: parent ? parent.width : 0
        height: 28
        color: rowHover.containsMouse ? Theme.surface : "transparent"

        MonoText {
            x: 2
            anchors.verticalCenter: parent.verticalCenter
            text: pickRow.caption
            color: Theme.fgFaint
            font.pixelSize: Config.fontSmall
        }

        MonoText {
            id: changeHint

            anchors.right: parent.right
            anchors.rightMargin: 2
            anchors.verticalCenter: parent.verticalCenter
            text: "[change]"
            color: rowHover.containsMouse ? Theme.fgDim : Theme.fgFaint
            font.family: Config.fontMono
            font.pixelSize: Config.fontSmall
            font.letterSpacing: 0
        }

        MonoText {
            anchors.right: changeHint.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            width: pickRow.width * 0.5
            horizontalAlignment: Text.AlignRight
            elide: Text.ElideRight
            text: pickRow.current
            color: Theme.fg
        }

        MouseArea {
            id: rowHover

            anchors.fill: parent
            hoverEnabled: true

            onClicked: pickRow.activated()
        }
    }

    component StreamRow: Item {
        id: stream

        required property var node

        readonly property bool muted: stream.node?.audio?.muted ?? false
        readonly property real level: stream.node?.audio?.volume ?? 0

        width: parent ? parent.width : 0
        implicitHeight: rows.implicitHeight + 12
        height: implicitHeight

        Column {
            id: rows

            y: 6
            width: parent.width
            spacing: 3

            Item {
                width: parent.width
                height: title.implicitHeight

                MonoText {
                    id: title

                    width: parent.width * 0.55
                    elide: Text.ElideRight
                    text: page.streamName(stream.node)
                    color: stream.muted ? Theme.fgFaint : Theme.fg
                }

                MonoText {
                    anchors.right: parent.right
                    width: parent.width * 0.42
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                    text: page.streamDetail(stream.node)
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }
            }

            VolumeControl {
                width: parent.width
                value: stream.level
                label: stream.muted ? "mute" : page.percent(stream.node)
                fill: page.volumeColour(stream.level, stream.muted)

                onAdjusted: v => page.setVolume(stream.node, v)
                onToggled: page.toggleMute(stream.node)
            }
        }
    }

    Flickable {
        id: flick

        anchors.fill: parent
        contentHeight: body.implicitHeight + 40
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: body

            x: 16
            y: 16
            width: parent.width - 36
            spacing: 14

            SectionHead {
                text: "output"
                trailing: Audio.muted ? "muted" : Audio.percent + "%"
                trailingColor: Audio.muted ? Theme.urgent : Theme.fgFaint
            }

            VolumeControl {
                width: parent.width
                value: Audio.volume
                label: Audio.muted ? "mute" : Audio.percent + "%"
                fill: page.volumeColour(Audio.volume, Audio.muted)

                onAdjusted: v => Audio.setVolume(v)
                onToggled: Audio.toggleMute()
            }

            PickerRow {
                caption: "device"
                current: page.deviceName(Pipewire.defaultAudioSink)

                onActivated: page.openPicker("output")
            }

            SectionHead {
                text: "input"
                trailing: Audio.micMuted ? "muted" : Audio.micPercent + "%"
                trailingColor: Audio.micMuted ? Theme.urgent : Theme.fgFaint
            }

            VolumeControl {
                width: parent.width
                value: Audio.micVolume
                label: Audio.micMuted ? "mute" : Audio.micPercent + "%"
                fill: page.volumeColour(Audio.micVolume, Audio.micMuted)

                onAdjusted: v => Audio.setMicVolume(v)
                onToggled: Audio.toggleMicMute()
            }

            PickerRow {
                caption: "device"
                current: page.deviceName(Pipewire.defaultAudioSource)

                onActivated: page.openPicker("input")
            }

            SectionHead {
                text: "applications"
                trailing: page.playback.length > 0 ? String(page.playback.length) : ""
            }

            MonoText {
                text: page.bound ? "nothing playing" : "reading…"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
                visible: page.playback.length === 0
            }

            Column {
                width: parent.width
                spacing: 0

                Repeater {
                    model: page.playback

                    StreamRow {
                        required property var modelData

                        node: modelData
                    }
                }
            }

            SectionHead {
                text: "using the microphone"
                trailing: String(page.capture.length)
                visible: page.capture.length > 0
            }

            Column {
                width: parent.width
                spacing: 0
                visible: page.capture.length > 0

                Repeater {
                    model: page.capture

                    StreamRow {
                        required property var modelData

                        node: modelData
                    }
                }
            }

            MonoText {
                width: parent.width
                wrapMode: Text.Wrap
                text: "click the bar to set  ·  the reading or right click to mute"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }
    }

    ScrollRail {
        anchors.right: parent.right
        anchors.rightMargin: 4
        anchors.top: parent.top
        anchors.topMargin: 8
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        target: flick
    }

    ChoiceOverlay {
        id: chooser

        anchors.fill: parent

        onChosen: value => {
            if (page.picking === "output")
                Pipewire.preferredDefaultAudioSink = value;
            else
                Pipewire.preferredDefaultAudioSource = value;
        }
    }
}
