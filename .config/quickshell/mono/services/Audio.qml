pragma Singleton

//  mono :: audio
//
//  Thin wrapper over the default Pipewire sink/source. Volume changes made
//  anywhere (wpctl, media keys, pavucontrol) show up here, which is what
//  drives the OSD.

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.config

Singleton {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource

    readonly property bool ready: root.sink?.ready ?? false
    readonly property real volume: root.sink?.audio?.volume ?? 0
    readonly property bool muted: root.sink?.audio?.muted ?? false

    //  Bluetooth output, so the bar can say BT instead of VOL. The node
    //  name is checked as well as the property: device.api is not always
    //  populated the instant a sink appears, and a label that flickers
    //  between BT and VOL on connect would be worse than no label.
    readonly property bool sinkIsBluetooth: {
        const props = root.sink?.properties ?? {};
        if (String(props["device.api"] ?? "") === "bluez5")
            return true;
        const bus = String(props["device.bus"] ?? "");
        if (bus === "bluetooth")
            return true;
        return String(root.sink?.name ?? "").indexOf("bluez") >= 0;
    }

    //  What to call the output on the bar.
    readonly property string sinkLabel: root.sinkIsBluetooth ? "BT" : "VOL"

    //  The human name of the current output, for the OSD that fires when
    //  it changes. Capped: PipeWire descriptions run to things like
    //  "Family 17h/19h HD Audio Controller Analog Stereo", and an OSD as
    //  wide as the screen is worse than one that trails off.
    readonly property string sinkDescription: {
        const d = String(root.sink?.description ?? "").trim();
        const name = d !== "" ? d : String(root.sink?.name ?? "").trim();
        if (name.length <= 32)
            return name;
        return name.slice(0, 31) + "\u2026";
    }
    readonly property int percent: Math.round(root.volume * 100)

    readonly property bool micReady: root.source?.ready ?? false
    readonly property real micVolume: root.source?.audio?.volume ?? 0
    readonly property bool micMuted: root.source?.audio?.muted ?? false
    readonly property int micPercent: Math.round(root.micVolume * 100)

    //  ---- event sounds -------------------------------------------------
    //  Best-effort external alert suppression. MONO-owned sounds are
    //  stopped at their source by NotificationSound, not by this filter.
    property bool suppressEventSounds: false
    property var mutedNodes: []

    function matchesMutedApp(node): bool {
        const props = node.properties ?? {};
        const names = [node.name, props["node.name"], props["application.name"],
            props["application.process.binary"], props["application.id"]]
            .map(value => String(value ?? "").toLowerCase());
        return (Config.dndMuteApps ?? []).some(app => {
            const want = String(app).trim().toLowerCase();
            return want !== "" && names.some(name => name.includes(want));
        });
    }

    // Bind first, inspect properties second. Never track capture streams
    // for muting (isSink=true means the node accepts audio input).
    readonly property var trackedStreams: {
        if (!root.suppressEventSounds) return [];
        return (Pipewire.nodes?.values ?? []).filter(n =>
            n && n.isStream && !n.isSink && n.audio);
    }

    readonly property var eventNodes: {
        const out = [];
        for (const n of root.trackedStreams) {
            if (!n.ready) continue;
            const props = n.properties ?? {};
            const role = String(props["media.role"] ?? "").toLowerCase();
            const category = String(props["media.category"] ?? "").toLowerCase();
            if (role === "event" || role === "notification" || category === "event"
                || category === "notification" || root.matchesMutedApp(n))
                out.push(n);
        }
        return out;
    }

    onEventNodesChanged: Qt.callLater(root.syncEventMute)
    onSuppressEventSoundsChanged: Qt.callLater(root.syncEventMute)

    function syncEventMute(): void {
        if (!root.suppressEventSounds) {
            root.releaseEventMute();
            return;
        }
        // Release nodes that no longer qualify. Skip vanished objects.
        const held = [];
        for (const node of root.mutedNodes) {
            if (!node) continue;
            if (root.eventNodes.includes(node)) held.push(node);
            else if (node.ready && node.audio) node.audio.muted = false;
        }
        for (const node of root.eventNodes) {
            if (!node.ready || !node.audio) continue;
            // Remember only nodes we actually muted; preserve pre-muted
            // applications when leaving DND.
            if (!node.audio.muted) {
                if (!held.includes(node)) held.push(node);
                node.audio.muted = true;
            }
        }
        root.mutedNodes = held;
    }

    function releaseEventMute(): void {
        for (const node of root.mutedNodes) {
            if (node && node.ready && node.audio) node.audio.muted = false;
        }
        root.mutedNodes = [];
    }

    PwObjectTracker {
        objects: [root.sink, root.source]
            .concat(root.trackedStreams)
            .concat(root.mutedNodes)
            .filter(n => n)
    }

    // Best effort when the configuration is unloaded during DND.
    Component.onDestruction: root.releaseEventMute()

    function setVolume(v: real): void {
        if (!root.sink?.audio)
            return;
        root.sink.audio.volume = Math.max(0, Math.min(1, v));
    }

    function addVolume(delta: real): void {
        root.setVolume(root.volume + delta);
    }

    function toggleMute(): void {
        if (root.sink?.audio)
            root.sink.audio.muted = !root.sink.audio.muted;
    }

    function setMicVolume(v: real): void {
        if (!root.source?.audio)
            return;
        root.source.audio.volume = Math.max(0, Math.min(1, v));
    }

    function toggleMicMute(): void {
        if (root.source?.audio)
            root.source.audio.muted = !root.source.audio.muted;
    }
}
