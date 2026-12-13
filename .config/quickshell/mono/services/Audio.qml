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
    //  Streams that mark themselves as alert sounds (libcanberra sets
    //  media.role=event). Do Not Disturb mutes these; apps that play
    //  alerts through their normal output stream are not affected,
    //  because there is no way to tell those apart from real audio.
    property bool suppressEventSounds: false

    //  Apps listed in Config.dndMuteApps are muted wholesale while Do Not
    //  Disturb is on, because they give no way to tell their alert sound
    //  apart from anything else they play. Empty by default: adding
    //  Telegram here silences its ding and its video calls alike.
    function matchesApp(props, apps): bool {
        const list = apps ?? [];
        if (list.length === 0)
            return false;
        const name = String(props["application.name"] ?? "").toLowerCase();
        const binary = String(props["application.process.binary"] ?? "").toLowerCase();
        for (let i = 0; i < list.length; i++) {
            const want = String(list[i]).toLowerCase();
            if (want === "")
                continue;
            if (name.indexOf(want) >= 0 || binary.indexOf(want) >= 0)
                return true;
        }
        return false;
    }

    function matchesMutedApp(props): bool {
        return root.matchesApp(props, Config.dndMuteApps);
    }

    readonly property var eventNodes: {
        const out = [];
        const nodes = Pipewire.nodes?.values ?? [];
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (!n || !n.isStream)
                continue;
            const props = n.properties ?? {};

            //  Inverted mode. Nothing has to be recognised: every stream
            //  is silenced unless it is on the allow list, so an app that
            //  tags nothing and that nobody listed is still caught. This
            //  is the only mode that is actually global - the two below
            //  can only mute what they can identify.
            if (Config.dndSoundMode === "global") {
                if (!root.matchesApp(props, Config.dndAllowApps))
                    out.push(n);
                continue;
            }

            //  Compared lowercase on purpose. The PulseAudio convention,
            //  which libcanberra and paplay both follow, is a lowercase
            //  "event"; some senders use "Event" or "Notification". The
            //  original capital-E comparison matched almost nothing, which
            //  is why Do Not Disturb never silenced anything.
            const role = String(props["media.role"] ?? "").toLowerCase();
            const category = String(props["media.category"] ?? "").toLowerCase();
            if (role === "event" || role === "notification" || category === "event") {
                out.push(n);
                continue;
            }
            if (root.matchesMutedApp(props))
                out.push(n);
            continue;
        }
        return out;
    }

    //  Exactly the nodes this shell has muted, so turning Do Not Disturb
    //  off releases those and nothing else. Muting is not symmetrical with
    //  eventNodes: a stream can end while it is still muted.
    property var mutedNodes: []

    onEventNodesChanged: {
        if (root.suppressEventSounds)
            root.applyEventMute();
    }

    onSuppressEventSoundsChanged: {
        if (root.suppressEventSounds)
            root.applyEventMute();
        else
            root.releaseEventMute();
    }

    function applyEventMute(): void {
        const nodes = root.eventNodes;
        const held = root.mutedNodes.slice();
        let deferred = false;
        for (let i = 0; i < nodes.length; i++) {
            const node = nodes[i];
            const audio = node?.audio;
            if (!audio) {
                //  The tracker has not bound this node's audio yet.
                deferred = true;
                continue;
            }
            audio.muted = true;
            if (held.indexOf(node) < 0)
                held.push(node);
        }
        root.mutedNodes = held;
        //  An event stream starts playing the instant it appears, so retry
        //  once on the next tick rather than waiting for another change.
        if (deferred && root.suppressEventSounds)
            retryMute.restart();
    }

    function releaseEventMute(): void {
        const held = root.mutedNodes;
        for (let i = 0; i < held.length; i++) {
            const audio = held[i]?.audio;
            if (audio)
                audio.muted = false;
        }
        root.mutedNodes = [];
    }

    Timer {
        id: retryMute
        interval: 50
        repeat: false
        onTriggered: if (root.suppressEventSounds) root.applyEventMute()
    }

    //  While suppressing, bind every stream's audio up front. Matching a
    //  node only needs its properties, which the registry gives us for
    //  free, but MUTING one needs `audio`, and waiting for the tracker to
    //  bind that after the node appears is a race a half-second ding can
    //  win. Tracking them all for as long as DND is on removes that hop,
    //  and costs nothing the rest of the time.
    readonly property var trackedStreams: {
        if (!root.suppressEventSounds)
            return [];
        const out = [];
        const nodes = Pipewire.nodes?.values ?? [];
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (n && n.isStream)
                out.push(n);
        }
        return out;
    }

    //  Keeps the audio properties of the tracked nodes bound and updating.
    //  mutedNodes is included so a node can still be released after it has
    //  dropped out of eventNodes.
    PwObjectTracker {
        objects: [root.sink, root.source]
            .concat(root.trackedStreams)
            .concat(root.eventNodes)
            .concat(root.mutedNodes)
            .filter(n => n)
    }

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
