pragma Singleton

//  mono :: Hyprland options
//
//  Reads the compositor's current input and monitor settings and writes
//  them back. `hyprctl getoption -j` is the only honest source: binds.lua
//  says what was configured at startup, not what is in effect now.
//
//  Nothing is read while `active` is false, so this costs exactly nothing
//  until the settings window is open.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool active: false

    //  Input options worth exposing, in the order they are shown.
    readonly property var inputKeys: [
        { "key": "input:touchpad:natural_scroll", "label": "Natural scrolling", "type": "bool" },
        { "key": "input:touchpad:tap-to-click", "label": "Tap to click", "type": "bool" },
        { "key": "input:touchpad:disable_while_typing", "label": "Disable while typing", "type": "bool" },
        { "key": "input:repeat_delay", "label": "Key repeat delay", "type": "int", "unit": "ms" },
        { "key": "input:repeat_rate", "label": "Key repeat rate", "type": "int", "unit": "/s" },
        { "key": "input:accel_profile", "label": "Pointer acceleration", "type": "str" }
    ]

    //  key -> current value
    property var values: ({})

    property string monName: ""
    property int monWidth: 0
    property int monHeight: 0
    property real monScale: 1
    property int monRefresh: 0
    property bool monVrr: false

    function refresh(): void {
        if (!root.active)
            return;
        reader.running = true;
        monitors.running = true;
    }

    onActiveChanged: if (root.active)
        root.refresh()

    //  One sh call for every option, rather than a Process each: six
    //  round trips to a compositor socket to draw one pane is wasteful.
    Process {
        id: reader

        command: {
            const parts = [];
            for (let i = 0; i < root.inputKeys.length; i++) {
                const k = root.inputKeys[i].key;
                parts.push('printf "%s=" ' + JSON.stringify(k)
                    + '; hyprctl getoption -j ' + k
                    + ' | tr -d "\\n"; echo');
            }
            return ["sh", "-c", parts.join("; ")];
        }

        stdout: StdioCollector {
            id: optOut

            onStreamFinished: root.parseOptions(String(optOut.text))
        }
    }

    //  getoption returns {"int": n} or {"str": "..."} depending on the
    //  option's type, so take whichever field is present rather than
    //  assuming one.
    function parseOptions(text: string): void {
        const out = {};
        const lines = text.split("\n");
        for (let i = 0; i < lines.length; i++) {
            const eq = lines[i].indexOf("=");
            if (eq < 0)
                continue;
            const key = lines[i].slice(0, eq);
            const raw = lines[i].slice(eq + 1).trim();
            if (raw === "")
                continue;
            let parsed = null;
            try {
                parsed = JSON.parse(raw);
            } catch (e) {
                continue;
            }
            if (parsed === null)
                continue;
            if (parsed.int !== undefined)
                out[key] = parsed.int;
            else if (parsed.str !== undefined)
                out[key] = parsed.str;
            else if (parsed.float !== undefined)
                out[key] = parsed.float;
        }
        root.values = out;
    }

    function boolOf(key: string): bool {
        const v = root.values[key];
        return v === 1 || v === true || v === "true";
    }

    function intOf(key: string, fallback: int): int {
        const v = root.values[key];
        return typeof v === "number" ? v : fallback;
    }

    function setOption(key: string, value: var): void {
        writer.command = ["hyprctl", "keyword", key, String(value)];
        writer.running = true;
    }

    Process {
        id: writer

        stderr: SplitParser { onRead: line => console.warn("hyprctl keyword:", line) }

        onExited: (code, status) => reader.running = true
    }

    Process {
        id: monitors

        command: ["hyprctl", "-j", "monitors"]

        stdout: StdioCollector {
            id: monOut

            onStreamFinished: root.parseMonitors(String(monOut.text))
        }
    }

    function parseMonitors(text: string): void {
        let list = [];
        try {
            list = JSON.parse(text);
        } catch (e) {
            return;
        }
        if (!list || list.length === 0)
            return;
        let m = list[0];
        for (let i = 0; i < list.length; i++) {
            if (list[i].focused) {
                m = list[i];
                break;
            }
        }
        root.monName = String(m.name ?? "");
        root.monWidth = m.width ?? 0;
        root.monHeight = m.height ?? 0;
        root.monScale = m.scale ?? 1;
        root.monRefresh = Math.round(m.refreshRate ?? 0);
        root.monVrr = (m.vrr ?? false) === true;
    }
}
