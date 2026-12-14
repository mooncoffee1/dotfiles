//  mono :: on-screen display
//
//  Shows briefly when volume, mic or brightness changes - no matter whether
//  the change came from this shell, a media key, or pavucontrol.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import qs.components
import qs.services

Scope {
    id: root

    property string label: ""
    property real value: 0
    property bool showBar: true

    //  Nothing pops up during the first moment after the shell starts,
    //  otherwise initial property reads would trigger it.
    property bool armed: false
    property bool showing: false
    property string targetScreen: ""

    function popup(label: string, value: real, showBar: bool): void {
        if (!root.armed)
            return;
        root.label = label;
        root.value = value;
        root.showBar = showBar;
        if (!root.showing) {
            root.targetScreen = Hyprland.focusedMonitor?.name || Quickshell.screens[0]?.name || "";
            root.showing = true;
        }
        hideTimer.restart();
    }

    Timer {
        interval: 1200
        running: true
        onTriggered: root.armed = true
    }

    Timer {
        id: hideTimer

        interval: Config.osdTimeout
        onTriggered: root.showing = false
    }

    // Hardware/firmware changes only, not ordinary brightnessctl writes.
    Process {
        id: keyboardHardwareWatcher
        command: [Quickshell.env("HOME") + "/.config/hypr/bin/mono-kbd-watch"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                const value = Number(String(line).trim());
                if (String(line).trim() !== "" && Number.isFinite(value) && value >= 0 && value <= 100)
                    root.popup("keyboard backlight", value / 100, true);
            }
        }
        stderr: SplitParser { onRead: line => console.warn(line) }
        onExited: (code, exitStatus) => { if (code !== 0) console.warn("Mono keyboard hardware watcher exited: " + code); }
    }

    //  Change watchers. Binding a property to a service value and reacting to
    //  its change signal catches external changes too.
    QtObject {
        id: watch

        property real volume: Audio.volume
        property bool muted: Audio.muted
        property bool micMuted: Audio.micMuted
        property int brightness: Brightness.percent
        property int profile: Profiles.current
        property bool caffeine: Caffeine.active
        onCaffeineChanged: root.popup(caffeine ? "caffeine on" : "caffeine off", 0, false)

        //  Name the profile from the value that just arrived, not from
        //  Profiles.label - that binding may not have re-evaluated yet.
        onProfileChanged: {
            if (Profiles.available)
                root.popup(Profiles.labelFor(watch.profile), 0, false);
        }

        //  Switching speakers, or a bluetooth set connecting and taking
        //  over as default. Blank means no sink at all - a device going
        //  away rather than a different one being chosen - and that is not
        //  worth an OSD. popup() is already armed-gated, so the one that
        //  exists at login does not announce itself.
        //
        //  Changing device changes the volume and the mute state too, so
        //  all three handlers fire together and the last one to run decides
        //  what you actually see. That is why this used to show VOLUME
        //  instead of the device name. The volume that arrives with a new
        //  device is a consequence of the switch, not something you asked
        //  for, so it is suppressed for a moment afterwards.
        property string sink: Audio.sinkDescription
        property bool switching: false

        onSinkChanged: {
            if (watch.sink === "")
                return;
            watch.switching = true;
            switchGrace.restart();
            console.warn("audio output:", watch.sink);
            root.popup(watch.sink, 0, false);
        }

        onVolumeChanged: {
            if (watch.switching)
                return;
            root.popup(Audio.muted ? "muted" : "volume", Audio.volume, true);
        }

        onMutedChanged: {
            if (watch.switching)
                return;
            root.popup(Audio.muted ? "muted" : "volume", Audio.volume, true);
        }
        onMicMutedChanged: root.popup(Audio.micMuted ? "mic muted" : "mic on", Audio.micVolume, false)
        onBrightnessChanged: {
            if (Brightness.available)
                root.popup("brightness", Brightness.percent / 100, true);
        }
    }

    //  Long enough to cover the burst of property changes a device switch
    //  produces, short enough that the next real volume press is not eaten.
    Timer {
        id: switchGrace

        interval: 600

        onTriggered: watch.switching = false
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win

            required property var modelData
            screen: win.modelData

            visible: root.showing && root.targetScreen === win.modelData?.name
            mask: Region {}

            WlrLayershell.namespace: "mono-osd"
            WlrLayershell.layer: WlrLayer.Overlay

            anchors {
                bottom: true
            }

            margins {
                bottom: Config.osdMargin
            }

            //  Normal (with no zone of our own) means this sits below the
            //  bar instead of under it.
            exclusionMode: ExclusionMode.Normal
            color: "transparent"

            implicitWidth: Config.osdWidth
            implicitHeight: Config.osdHeight

            Rectangle {
                anchors.fill: parent
                color: Theme.bg
                border.color: Theme.border
                border.width: 1

                MonoText {
                    id: osdLabel

                    x: 14
                    y: root.showBar ? 12 : (parent.height - height) / 2
                    text: root.label
                    color: Theme.fgDim
                    font.family: Config.fontMono
                    font.pixelSize: Config.fontSmall
                    font.letterSpacing: 1
                }

                MonoText {
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    y: 12
                    text: root.showBar ? Math.round(root.value * 100) + "%" : ""
                    color: Theme.fg
                    font.family: Config.fontMono
                    font.pixelSize: Config.fontSmall
                }

                SegmentMeter {
                    x: 14
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 12
                    width: parent.width - 28
                    value: root.value
                    visible: root.showBar

                    //  popup() sets the value before it sets showing, so a
                    //  change that brings the OSD up lands with no
                    //  animation and one that arrives while it is already
                    //  up moves from where the bar actually is.
                    animate: win.visible && root.showBar
                }
            }
        }
    }
}
