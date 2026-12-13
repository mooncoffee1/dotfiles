//  mono :: settings / recording
//
//  A front end for wf-recorder, using the region picker the screenshot
//  tool already has rather than a second one of its own - and without
//  the freeze, since a still picture of the desktop is not a recording.

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.config
import qs.components
import qs.services

Item {
    id: page

    readonly property var sources: {
        const out = [];
        const nodes = Pipewire.nodes?.values ?? [];
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            const kind = String(n?.properties?.["media.class"] ?? "");
            if (kind === "Audio/Source" || kind === "Audio/Sink")
                out.push(n);
        }
        return out;
    }

    function nameOf(n): string {
        const d = String(n?.description ?? "").trim();
        return d !== "" ? d : String(n?.name ?? "unknown");
    }

    function sourceLabel(): string {
        if (Recorder.audioSource === "")
            return "none";
        for (let i = 0; i < page.sources.length; i++) {
            if (String(page.sources[i].name) === Recorder.audioSource)
                return page.nameOf(page.sources[i]);
        }
        return Recorder.audioSource;
    }

    function openSourcePicker(): void {
        const out = [{
            "label": "none",
            "detail": "no sound",
            "current": Recorder.audioSource === "",
            "value": ""
        }];
        for (let i = 0; i < page.sources.length; i++) {
            const n = page.sources[i];
            const isSink = String(n?.properties?.["media.class"] ?? "") === "Audio/Sink";
            out.push({
                //  A sink shows up here on purpose: recording the output
                //  is how you capture what the machine is playing, and
                //  wf-recorder takes the node name either way.
                "label": page.nameOf(n),
                "detail": isSink ? "what you hear" : "microphone",
                "current": String(n.name) === Recorder.audioSource,
                "value": String(n.name)
            });
        }
        chooser.title = "record sound from";
        chooser.items = out;
        chooser.open();
    }

    Flickable {
        id: flick

        anchors.fill: parent
        contentHeight: body.implicitHeight + 48
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: body

            x: 16
            y: 18
            width: parent.width - 36
            spacing: 20

            MonoText {
                width: parent.width
                wrapMode: Text.Wrap
                text: "wf-recorder is not installed - pacman -S wf-recorder"
                color: Theme.urgent
                font.pixelSize: Config.fontSmall
                visible: !Recorder.available
            }

            Item {
                width: parent.width
                height: heading.implicitHeight

                SectionHead {
                    id: heading

                    anchors.left: parent.left
                    anchors.right: headingRight.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: "recording"
                }

                MonoText {
                    id: headingRight

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: Recorder.recording ? Recorder.elapsed : "idle"
                    color: Recorder.recording ? Theme.urgent : Theme.fgFaint
                    font.family: Config.fontMono
                    font.letterSpacing: 0
                }
            }

            Row {
                spacing: 6

                Action {
                    label: "whole screen"
                    dim: !Recorder.available || Recorder.recording
                    onActivated: Recorder.start("")
                }

                Action {
                    label: "pick a region"
                    dim: !Recorder.available || Recorder.recording
                    onActivated: Recorder.startRegion()
                }

                Action {
                    label: "stop"
                    lit: Recorder.recording
                    dim: !Recorder.recording
                    onActivated: Recorder.stop()
                }
            }

            Rectangle { width: parent.width; height: 1; color: Theme.border }

            Rectangle {
                width: parent.width
                height: 30
                color: sourceHover.containsMouse ? Theme.surface : "transparent"

                MonoText {
                    x: 2
                    anchors.verticalCenter: parent.verticalCenter
                    text: "sound"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }

                MonoText {
                    id: changeSound

                    anchors.right: parent.right
                    anchors.rightMargin: 2
                    anchors.verticalCenter: parent.verticalCenter
                    text: "change"
                    color: sourceHover.containsMouse ? Theme.fgDim : Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                    font.letterSpacing: 1
                }

                MonoText {
                    anchors.right: changeSound.left
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width / 2
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                    text: page.sourceLabel()
                    color: Theme.fg
                }

                MouseArea {
                    id: sourceHover

                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !Recorder.recording

                    onClicked: page.openSourcePicker()
                }
            }

            Column {
                width: parent.width
                spacing: 2

                InfoRow { key: "saved to"; value: Recorder.directory }

                InfoRow {
                    key: "last recording"
                    value: Recorder.lastFile === ""
                        ? "none yet"
                        : String(Recorder.lastFile).split("/").pop()
                }
            }

            Action {
                label: "open the folder"
                dim: Recorder.lastFile === ""
                onActivated: Recorder.reveal()
            }

            MonoText {
                width: parent.width
                wrapMode: Text.Wrap
                text: Recorder.error
                color: Theme.urgent
                font.pixelSize: Config.fontSmall
                visible: Recorder.error !== ""
            }

            MonoText {
                width: parent.width
                wrapMode: Text.Wrap
                text: "the region picker does not freeze the screen for a recording"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }
    }

    ChoiceOverlay {
        id: chooser

        anchors.fill: parent

        onChosen: value => Recorder.audioSource = String(value)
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
}
