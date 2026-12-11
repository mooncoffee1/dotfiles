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
            "border": "#242424",
            "borderActive": "#e8e8e8",
            "fg": "#e8e8e8",
            "fgDim": "#8a8a8a",
            "fgFaint": "#4a4a4a",
            "accent": "#ffffff",
            "urgent": "#ffffff",
            "urgentBg": "#3a0f0f",
            //  Without these, a scheme that omits them resolves good and
            //  bad to the string "undefined", which is not a colour.
            "good": "#7bb87b",
            "bad": "#d46a6a"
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
    readonly property color good: root.value("good")
    readonly property color bad: root.value("bad")

    function value(key: string): string {
        const s = root.scheme;
        if (s && s[key] !== undefined && s[key] !== null && s[key] !== "")
            return String(s[key]);
        return String(root.fallback[key]);
    }

    function load(): void {
        try {
            const parsed = JSON.parse(colorsFile.text());
            if (parsed && typeof parsed === "object")
                root.scheme = parsed;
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
