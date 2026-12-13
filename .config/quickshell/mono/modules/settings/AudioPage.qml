//  mono :: settings / audio
//
//  What pavucontrol was for: pick the output, pick the input, and set
//  each application's volume on its own.
//
//  Nodes are filtered on media.class rather than on isSink/isStream,
//  because those two cannot tell an audio source apart from a webcam -
//  both are "not a sink and not a stream", and a camera appearing in the
//  microphone list is the kind of thing nobody reports, they just stop
//  trusting the list.
//
//  Everything shown is handed to a PwObjectTracker. A node's `audio` is
//  null until something is tracking it, so an untracked row renders a
//  volume of zero that does nothing when you scroll it.

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.config
import qs.components
import qs.services

Item {
    id: page

    function classOf(n): string {
        return String(n?.properties?.["media.class"] ?? "");
    }

    function nodesOf(wanted: string): var {
        const out = [];
        const nodes = Pipewire.nodes?.values ?? [];
        for (let i = 0; i < nodes.length; i++) {
            if (page.classOf(nodes[i]) === wanted)
                out.push(nodes[i]);
        }
        return out;
    }

    readonly property var sinks: page.nodesOf("Audio/Sink")
    readonly property var sources: page.nodesOf("Audio/Source")
    readonly property var playback: page.nodesOf("Stream/Output/Audio")
    readonly property var capture: page.nodesOf("Stream/Input/Audio")

    //  Binds `audio` on everything on screen, for as long as it is.
    PwObjectTracker {
        objects: page.sinks
            .concat(page.sources)
            .concat(page.playback)
            .concat(page.capture)
    }

    function deviceName(n): string {
        const d = String(n?.description ?? "").trim();
        if (d !== "")
            return d;
        const nick = String(n?.nickname ?? "").trim();
        return nick !== "" ? nick : String(n?.name ?? "unknown");
    }

    //  An application stream names itself three different ways depending
    //  on what wrote it. Take the first that is actually there.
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

    //  Which picker is open, so the choice knows where to go.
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

    //  ---- the row that opens a picker -------------------------------------
    component PickerRow: Rectangle {
        id: picker_row

        property string caption: ""
        property string current: ""

        signal activated

        width: parent ? parent.width : 0
        height: 30
        color: rowHover.containsMouse ? Theme.surface : "transparent"

        MonoText {
            x: 2
            anchors.verticalCenter: parent.verticalCenter
            text: picker_row.caption
            color: Theme.fgFaint
            font.pixelSize: Config.fontSmall
        }

        MonoText {
            id: changeHint

            anchors.right: parent.right
            anchors.rightMargin: 2
            anchors.verticalCenter: parent.verticalCenter
            text: "change"
            color: rowHover.containsMouse ? Theme.fgDim : Theme.fgFaint
            font.pixelSize: Config.fontSmall
            font.letterSpacing: 1
        }

        MonoText {
            anchors.right: changeHint.left
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            width: picker_row.width / 2
            horizontalAlignment: Text.AlignRight
            elide: Text.ElideRight
            text: picker_row.current
            color: Theme.fg
        }

        MouseArea {
            id: rowHover

            anchors.fill: parent
            hoverEnabled: true

            onClicked: picker_row.activated()
        }
    }

    //  ---- one application -------------------------------------------------
    component StreamRow: Item {
        id: stream

        required property var node

        readonly property bool muted: stream.node?.audio?.muted ?? false

        width: parent ? parent.width : 0
        implicitHeight: rows.implicitHeight + 14
        height: implicitHeight

        Column {
            id: rows

            y: 7
            width: parent.width
            spacing: 4

            Item {
                width: parent.width
                height: title.implicitHeight

                MonoText {
                    id: title

                    width: parent.width - 120
                    elide: Text.ElideRight
                    text: page.streamName(stream.node)
                    color: stream.muted ? Theme.fgFaint : Theme.fg
                }

                MonoText {
                    anchors.right: parent.right
                    width: 118
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                    text: page.streamDetail(stream.node)
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }
            }

            VolumeControl {
                width: parent.width
                value: stream.node?.audio?.volume ?? 0
                label: stream.muted ? "mute" : page.percent(stream.node)
                fill: stream.muted && Config.meterColorCoded ? Theme.bad : Theme.fg

                onAdjusted: v => page.setVolume(stream.node, v)
                onToggled: page.toggleMute(stream.node)
            }
        }
    }

    Flickable {
        anchors.fill: parent
        contentHeight: body.implicitHeight + 56
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: body

            x: 28
            y: 28
            width: parent.width - 56
            spacing: 22

            //  ---- output ------------------------------------------------
            MonoText {
                text: "output"
                color: Theme.fgDim
                font.letterSpacing: 1
            }

            VolumeControl {
                width: parent.width
                value: Audio.volume
                label: Audio.muted ? "mute" : Audio.percent + "%"
                fill: Audio.muted && Config.meterColorCoded ? Theme.bad : Theme.fg

                onAdjusted: v => Audio.setVolume(v)
                onToggled: Audio.toggleMute()
            }

            PickerRow {
                caption: "device"
                current: page.deviceName(Pipewire.defaultAudioSink)

                onActivated: page.openPicker("output")
            }

            Rectangle { width: parent.width; height: 1; color: Theme.border }

            //  ---- input -------------------------------------------------
            MonoText {
                text: "input"
                color: Theme.fgDim
                font.letterSpacing: 1
            }

            VolumeControl {
                width: parent.width
                value: Audio.micVolume
                label: Audio.micMuted ? "mute" : Audio.micPercent + "%"
                fill: Audio.micMuted && Config.meterColorCoded ? Theme.bad : Theme.fg

                onAdjusted: v => Audio.setMicVolume(v)
                onToggled: Audio.toggleMicMute()
            }

            PickerRow {
                caption: "device"
                current: page.deviceName(Pipewire.defaultAudioSource)

                onActivated: page.openPicker("input")
            }

            Rectangle { width: parent.width; height: 1; color: Theme.border }

            //  ---- applications ------------------------------------------
            Item {
                width: parent.width
                height: playbackHeading.implicitHeight

                MonoText {
                    id: playbackHeading

                    text: "applications"
                    color: Theme.fgDim
                    font.letterSpacing: 1
                }

                MonoText {
                    anchors.right: parent.right
                    text: "scroll to set  ·  click to mute"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }
            }

            MonoText {
                text: "nothing playing"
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

            //  ---- recording ---------------------------------------------
            Rectangle {
                width: parent.width
                height: 1
                color: Theme.border
                visible: page.capture.length > 0
            }

            MonoText {
                text: "using the microphone"
                color: Theme.fgDim
                font.letterSpacing: 1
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
        }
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
