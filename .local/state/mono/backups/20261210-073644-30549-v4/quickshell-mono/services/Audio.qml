pragma Singleton

//  mono :: audio
//
//  Thin wrapper over the default Pipewire sink/source. Volume changes made
//  anywhere (wpctl, media keys, pavucontrol) show up here, which is what
//  drives the OSD.

import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource

    readonly property bool ready: root.sink?.ready ?? false
    readonly property real volume: root.sink?.audio?.volume ?? 0
    readonly property bool muted: root.sink?.audio?.muted ?? false
    readonly property int percent: Math.round(root.volume * 100)

    readonly property bool micReady: root.source?.ready ?? false
    readonly property real micVolume: root.source?.audio?.volume ?? 0
    readonly property bool micMuted: root.source?.audio?.muted ?? false
    readonly property int micPercent: Math.round(root.micVolume * 100)

    //  ---- event sounds -------------------------------------------------
    //  Streams that mark themselves as alert sounds (libcanberra sets
    //  media.role=Event). Do Not Disturb mutes these; apps that play
    //  alerts through their normal output stream are not affected,
    //  because there is no way to tell those apart from real audio.
    property bool suppressEventSounds: false

    readonly property var eventNodes: {
        const out = [];
        const nodes = Pipewire.nodes?.values ?? [];
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (!n || !n.isStream)
                continue;
            const props = n.properties ?? {};
            const role = String(props["media.role"] ?? "");
            const category = String(props["media.category"] ?? "");
            if (role === "Event" || role === "Notification" || category === "Event")
                out.push(n);
        }
        return out;
    }

    onEventNodesChanged: {
        if (root.suppressEventSounds)
            root.applyEventMute();
    }

    onSuppressEventSoundsChanged: root.applyEventMute()

    function applyEventMute(): void {
        const nodes = root.eventNodes;
        for (let i = 0; i < nodes.length; i++) {
            const audio = nodes[i]?.audio;
            if (audio)
                audio.muted = root.suppressEventSounds;
        }
    }

    //  Keeps the audio properties of the tracked nodes bound and updating.
    PwObjectTracker {
        objects: [root.sink, root.source].concat(root.eventNodes).filter(n => n)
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
