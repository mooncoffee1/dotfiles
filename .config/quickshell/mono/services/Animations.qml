pragma Singleton

//  mono :: animations
//
//  Hyprland's animation master switch, flipped at runtime.
//
//  0.57 dropped `hyprctl keyword` entirely - it refuses every option and
//  answers "keyword can't work with non-legacy parsers. Use eval." - so
//  the way in is a Lua call into the live config state. eval is less
//  helpful than it looks: it accepts inert code and still replies "ok",
//  so only a real hl.* call does anything. hl.config() is that call, and
//  each invocation updates just the keys it is given.
//
//  This is an override, not an edit. SUPER+SHIFT+R re-runs settings.lua
//  and puts that file back in charge, which is why the state is re-read
//  on configreloaded instead of assumed to have survived.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Singleton {
    id: root

    property bool enabled: true
    property bool pending: false

    //  Which spelling getoption wants changed somewhere in the Lua
    //  migration and is not worth guessing at: try the old one, fall back
    //  to the new one, keep whichever answers. If neither does, the
    //  shell's own notion stands - nothing else is toggling this.
    readonly property var spellings: ["animations:enabled", "animations.enabled"]
    property int spelling: 0
    property bool probed: false

    function apply(on: bool): void {
        root.enabled = on;
        Quickshell.execDetached(["hyprctl", "eval",
            "hl.config({ animations = { enabled = "
                + (on ? "true" : "false") + " } })"]);
    }

    function toggle(): void {
        root.apply(!root.enabled);
    }

    function refresh(): void {
        if (probe.running) {
            root.pending = true;
            return;
        }
        root.spelling = 0;
        root.probed = false;
        probe.running = true;
    }

    //  Never restarted from inside onExited directly: the process is
    //  still tearing down at that point.
    function retry(): void {
        probe.running = true;
    }

    Process {
        id: probe
        command: ["hyprctl", "getoption", "-j", root.spellings[root.spelling]]
        running: true

        stdout: StdioCollector {
            id: answer

            onStreamFinished: {
                let value;
                try {
                    const o = JSON.parse(answer.text);
                    //  A bool option has come back as int, as bool and as
                    //  value across versions. Take whichever is present
                    //  rather than betting on one.
                    if (typeof o.bool === "boolean")
                        value = o.bool;
                    else if (typeof o.int === "number")
                        value = o.int !== 0;
                    else if (typeof o.value === "boolean")
                        value = o.value;
                    else if (typeof o.value === "number")
                        value = o.value !== 0;
                } catch (e) {
                    //  Not JSON - an error line, or no compositor to ask.
                }

                if (value === undefined)
                    return;

                root.probed = true;
                root.enabled = value;
            }
        }

        onExited: {
            if (!root.probed && root.spelling < root.spellings.length - 1) {
                root.spelling += 1;
                Qt.callLater(root.retry);
                return;
            }
            if (root.pending) {
                root.pending = false;
                Qt.callLater(root.refresh);
            }
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded")
                root.refresh();
        }
    }
}
