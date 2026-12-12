pragma Singleton

//  mono :: audio devices
//
//  The sink and source lists, for the settings window's output and input
//  pickers. Audio.qml deliberately only knows about the *default* device,
//  because that is all the bar ever needs - tracking every node has a cost
//  and the bar should not pay it.
//
//  So this is separate and gated: nothing is tracked until `active`.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

Singleton {
    id: root

    property bool active: false

    readonly property var sinks: {
        if (!root.active)
            return [];
        const out = [];
        const nodes = Pipewire.nodes?.values ?? [];
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (n && n.isSink && !n.isStream)
                out.push(n);
        }
        return out;
    }

    readonly property var sources: {
        if (!root.active)
            return [];
        const out = [];
        const nodes = Pipewire.nodes?.values ?? [];
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (n && !n.isSink && !n.isStream && n.audio)
                out.push(n);
        }
        return out;
    }

    //  Playback streams - one per application making noise - for the
    //  per-app volume list.
    //
    //  Identified by media.class rather than isSink, which describes
    //  devices rather than the direction of a stream. "Stream/Output/Audio"
    //  is PipeWire's own label and is unambiguous.
    readonly property var streams: {
        if (!root.active)
            return [];
        const out = [];
        const nodes = Pipewire.nodes?.values ?? [];
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (!n || !n.isStream)
                continue;
            const cls = String((n.properties ?? {})["media.class"] ?? "");
            if (cls === "Stream/Output/Audio")
                out.push(n);
        }
        return out;
    }

    function appNameFor(node: var): string {
        if (!node)
            return "";
        const props = node.properties ?? {};
        const app = String(props["application.name"] ?? "").trim();
        if (app !== "")
            return app;
        return root.labelFor(node);
    }

    function setStreamVolume(node: var, value: real): void {
        if (node?.audio)
            node.audio.volume = Math.max(0, Math.min(1, value));
    }

    function toggleStreamMute(node: var): void {
        if (node?.audio)
            node.audio.muted = !node.audio.muted;
    }

    //  Tracking is what makes description and volume readable, and it is
    //  the expensive part - hence the gate.
    PwObjectTracker {
        objects: root.active
            ? root.sinks.concat(root.sources).concat(root.streams)
            : []
    }

    function labelFor(node: var): string {
        if (!node)
            return "";
        const d = String(node.description ?? "").trim();
        return d !== "" ? d : String(node.name ?? "unknown");
    }

    //  wpctl rather than writing Pipewire.preferredDefaultAudioSink: the
    //  wireplumber command is the same one that survives a reboot, so the
    //  choice made here is the choice the session keeps.
    function makeDefault(node: var): void {
        if (!node || node.id === undefined)
            return;
        setter.command = ["wpctl", "set-default", String(node.id)];
        setter.running = true;
    }

    Process {
        id: setter

        stderr: SplitParser { onRead: line => console.warn("wpctl:", line) }
    }
}
