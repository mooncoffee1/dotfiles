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

        const named = Config.appNames[raw];
        if (named !== undefined)
            return String(named);

        let name = raw;
        //  Reverse-DNS ids: keep the last segment only.
        const dot = name.lastIndexOf(".");
        if (dot >= 0 && dot < name.length - 1 && name.indexOf(" ") < 0)
            name = name.slice(dot + 1);
        name = name.replace(/\.desktop$/i, "");

        const byShortName = Config.appNames[name];
        if (byShortName !== undefined)
            return String(byShortName);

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
