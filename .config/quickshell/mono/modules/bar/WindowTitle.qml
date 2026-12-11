//  mono :: active window
//
//  Shows the application rather than the window title: a short uppercase
//  word, the same shape as everything in the status cluster, instead of a
//  sentence that elides. The full title is still there on hover.
//
//  Set Config.barTitleAppOnly to false for the old full-title behaviour.

import QtQuick
import Quickshell.Hyprland
import qs.config
import qs.components

BarItem {
    id: root

    readonly property string title: Hyprland.activeToplevel?.title ?? ""

    //  Hyprland reports the app id on the Wayland toplevel; the raw IPC
    //  object carries `class` as a fallback for anything that does not.
    readonly property string appId: {
        const top = Hyprland.activeToplevel;
        if (!top)
            return "";
        const wayland = String(top.wayland?.appId ?? "").trim();
        if (wayland !== "")
            return wayland;
        return String(top.lastIpcObject?.class ?? "").trim();
    }

    //  org.kde.dolphin -> DOLPHIN, code-url-handler -> VS CODE if you add
    //  it to Config.appNames, otherwise CODE-URL-HANDLER.
    readonly property string appName: {
        const raw = root.appId;
        if (raw === "")
            return "";

        //  Case-insensitively: Telegram reports org.telegram.Desktop on
        //  some builds and org.telegram.desktop on others, and an exact
        //  match on one of them silently falls through to the generic
        //  path on the other.
        const lower = raw.toLowerCase();
        const keys = Object.keys(Config.appNames);
        for (let i = 0; i < keys.length; i++) {
            if (keys[i] !== "" && keys[i].toLowerCase() === lower)
                return String(Config.appNames[keys[i]]);
        }

        let name = raw.replace(/\.desktop$/i, "");

        //  Reverse-DNS ids: the last segment is the name, unless the last
        //  segment is a generic word - org.telegram.Desktop is Telegram,
        //  not Desktop, which is where "DES" came from.
        const generic = ["desktop", "app", "client", "gui", "bin", "linux",
                         "gtk", "qt", "ui"];
        const parts = name.split(".");
        if (parts.length > 1 && name.indexOf(" ") < 0) {
            let idx = parts.length - 1;
            while (idx > 0 && generic.indexOf(parts[idx].toLowerCase()) >= 0)
                idx -= 1;
            name = parts[idx];
        }

        const short = name.toLowerCase();
        for (let i = 0; i < keys.length; i++) {
            if (keys[i] !== "" && keys[i].toLowerCase() === short)
                return String(Config.appNames[keys[i]]);
        }

        return name.toUpperCase();
    }

    //  Only used for the hover popup now, but kept codepoint-safe and lazy:
    //  it still re-evaluates on every title change.
    readonly property string shortTitle: {
        const title = root.title;
        if (title.length <= 80)
            return title;
        const chars = Array.from(title);
        return chars.length > 80 ? chars.slice(0, 79).join("") + "…" : title;
    }

    readonly property string label: Config.barTitleAppOnly ? root.appName : root.title

    property int titleLimit: Config.barTitleWidth

    hoverEnabled: Config.barTitleAppOnly
    padding: 4

    MonoText {
        text: root.label
        color: Theme.fgDim
        elide: Text.ElideRight
        width: Math.min(implicitWidth, Config.barTitleWidth, root.titleLimit)
    }

    BarPopup {
        anchorItem: root
        shown: root.hoveredLong && root.title !== ""

        Column {
            spacing: 5

            MonoText {
                text: root.shortTitle
                color: Theme.fg
            }

            MonoText {
                text: root.appId
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
                visible: root.appId !== ""
            }
        }
    }
}
