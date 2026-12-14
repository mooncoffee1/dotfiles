pragma Singleton

//  mono :: colours
//
//  Reads the active colourscheme that `mono-theme` writes to
//  $XDG_STATE_HOME/mono/colors.json (default ~/.local/state/mono/colors.json)
//  and reloads it live when it changes - no shell restart on theme switch.

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/mono"
    readonly property string colorsPath: root.stateDir + "/colors.json"

    //  Used until the file loads, and for any key a scheme leaves out.
    readonly property var fallback: ({
            "name": "void",
            "bg": "#000000",
            "bgAlt": "#0a0a0a",
            "surface": "#161616",
            "border": "#353535",
            "borderActive": "#e8e8e8",
            "fg": "#d8d8d8",
            "fgDim": "#a0a0a0",
            "fgFaint": "#808080",
            "accent": "#ffffff",
            "urgent": "#ffffff",
            "urgentBg": "#252525",
            //  Without these, a scheme that omits them resolves good and
            //  bad to the string "undefined", which is not a colour.
            "good": "#d8d8d8",
            "bad": "#ffffff"
        })

    property var scheme: root.fallback

    readonly property string name: root.value("name")
    readonly property color bg: root.value("bg")
    readonly property color bgAlt: root.value("bgAlt")
    readonly property color surface: root.value("surface")
    readonly property color border: root.value("border")
    readonly property color borderActive: root.value("borderActive")
    readonly property color fg: root.value("fg")
    readonly property color fgDim: root.value("fgDim")
    readonly property color fgFaint: root.value("fgFaint")
    readonly property color accent: root.value("accent")
    readonly property color urgent: root.value("urgent")
    readonly property color urgentBg: root.value("urgentBg")
    //  Only used where a reading genuinely needs a good/bad signal, like
    //  the battery meter. The rest of the shell stays monochrome.
    readonly property color good: root.fg
    readonly property color bad: root.urgent

    function value(key: string): string {
        const s = root.scheme;
        if (s && s[key] !== undefined && s[key] !== null && s[key] !== "")
            return key === "name" ? String(s[key]) : root.gray(String(s[key]), key);
        return String(root.fallback[key]);
    }

    // Preserve light/dark theme choice, but never leak hue into Mono.
    function gray(value: string, key: string): string {
        const m = /^#([0-9a-f]{6})$/i.exec(value);
        if (!m) return String(root.fallback[key]);
        const n = parseInt(m[1], 16);
        const g = Math.round(0.2126 * ((n >> 16) & 255) + 0.7152 * ((n >> 8) & 255) + 0.0722 * (n & 255));
        const h = g.toString(16).padStart(2, "0");
        return "#" + h + h + h;
    }

    function load(): void {
        try {
            const parsed = JSON.parse(colorsFile.text());
            if (parsed && typeof parsed === "object")
                root.scheme = parsed.name === "void" ? Object.assign({}, parsed, {bg: "#000000", bgAlt: "#0a0a0a", surface: "#161616", border: "#353535", fg: "#d8d8d8", fgDim: "#a0a0a0", fgFaint: "#808080", borderActive: "#e8e8e8", urgentBg: "#252525"}) : parsed;
            else
                root.scheme = root.fallback;
        } catch (e) {
            root.scheme = root.fallback;
        }
    }

    //  Runs before any window is created, and blockLoading below makes the
    //  read synchronous, so the first frame is already the right colours.
    Component.onCompleted: root.load()

    FileView {
        id: colorsFile

        path: root.colorsPath
        //  Read synchronously at startup so the bar never paints unstyled.
        blockLoading: true
        printErrors: false
        watchChanges: true

        onLoaded: root.load()
        onFileChanged: {
            colorsFile.reload();
            root.load();
        }
        onLoadFailed: root.scheme = root.fallback
    }
}
