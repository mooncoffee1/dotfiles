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

    //  Tracking is what makes description and volume readable, and it is
    //  the expensive part - hence the gate.
    PwObjectTracker {
        objects: root.active ? root.sinks.concat(root.sources) : []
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
