//  mono :: workspaces
//
//  Shows the workspaces that exist on this screen. Active one is inverted,
//  urgent one is marked. Click to switch, scroll to step through, hover to
//  see what is on it.
//
//  Hold the peek key and every workspace shows its contents at once: the
//  number shrinks into the top-left corner and the windows take its place.
//  Nothing is built until the key goes down, and it is all torn down when
//  the key comes up.

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

Row {
    id: root

    property string screenName: ""

    height: Config.barHeight
    spacing: 2

    readonly property var list: {
        const all = Hyprland.workspaces?.values ?? [];
        const mine = all.filter(w => {
            //  Negative ids are special workspaces (the scratchpad) - hidden.
            if (!w || w.id <= 0)
                return false;
            if (root.screenName === "")
                return true;
            return (w.monitor?.name ?? "") === root.screenName;
        });
        return mine.sort((a, b) => a.id - b.id);
    }

    //  Resolving a window class to a desktop entry is a scan of every
    //  installed application, so the answer is kept. Classes do not change
    //  and the set of installed apps barely does.
    property var entryCache: ({})

    //  Window classes and desktop-entry ids agree far less often than you
    //  would hope: Firefox is "firefox" both sides, but Telegram reports
    //  org.telegram.Desktop while its entry is telegramdesktop. So the
    //  lookup goes from strictest to loosest and stops at the first hit.
    function simplify(raw: string): string {
        let name = String(raw).toLowerCase().trim().replace(/\.desktop$/, "");
        const generic = ["desktop", "app", "client", "gui", "bin", "linux"];
        const parts = name.split(".");
        if (parts.length > 1 && name.indexOf(" ") < 0) {
            let idx = parts.length - 1;
            while (idx > 0 && generic.indexOf(parts[idx]) >= 0)
                idx -= 1;
            name = parts[idx];
        }
        //  telegram-desktop and telegramdesktop are the same application.
        return name.replace(/[-_ ]/g, "");
    }

    function entryFor(cls: string): var {
        const key = String(cls).toLowerCase().trim();
        if (key === "")
            return null;
        if (root.entryCache[key] !== undefined)
            return root.entryCache[key];

        const entries = DesktopEntries.applications?.values ?? [];
        const short = root.simplify(key);
        let found = null;

        //  1. The id as given, and 2. StartupWMClass, which is the field
        //  that exists precisely to answer this question.
        for (let i = 0; i < entries.length && !found; i++) {
            const e = entries[i];
            if (!e)
                continue;
            const id = String(e.id ?? "").toLowerCase().replace(/\.desktop$/, "");
            if (id === key)
                found = e;
            else if (String(e.startupClass ?? "").toLowerCase() === key)
                found = e;
        }

        //  3. Either side being reverse-DNS: org.kde.dolphin vs dolphin.
        for (let i = 0; i < entries.length && !found; i++) {
            const e = entries[i];
            if (!e)
                continue;
            const id = String(e.id ?? "").toLowerCase().replace(/\.desktop$/, "");
            if (id.endsWith("." + key) || key.endsWith("." + id))
                found = e;
        }

        //  4. Both sides reduced to a bare name with punctuation removed.
        if (!found && short.length >= 3) {
            for (let i = 0; i < entries.length && !found; i++) {
                const e = entries[i];
                if (!e)
                    continue;
                const id = String(e.id ?? "").toLowerCase().replace(/\.desktop$/, "");
                if (root.simplify(id) === short
                    || root.simplify(String(e.startupClass ?? "")) === short
                    || root.simplify(String(e.name ?? "")) === short)
                    found = e;
            }
        }

        //  5. Last resort: one name contains the other. Four characters
        //  minimum, or "code" starts matching things like "codium".
        if (!found && short.length >= 4) {
            for (let i = 0; i < entries.length && !found; i++) {
                const e = entries[i];
                if (!e)
                    continue;
                const id = root.simplify(String(e.id ?? ""));
                if (id.length >= 4
                    && (id.indexOf(short) >= 0 || short.indexOf(id) >= 0))
                    found = e;
            }
        }

        root.entryCache[key] = found;
        return found;
    }

    //  "" when the icon cannot be resolved, which the delegate turns into
    //  a plain square rather than an empty slot.
    function iconFor(cls: string): string {
        if (!Config.workspacePeekIcons)
            return "";
        const entry = root.entryFor(cls);
        const name = String(entry?.icon ?? "").trim();
        if (name === "")
            return "";
        try {
            return Quickshell.iconPath(name, true);
        } catch (e) {
            return "";
        }
    }

    function shortName(cls: string): string {
        const raw = String(cls).trim();
        if (raw === "")
            return "?";
        //  org.kde.dolphin -> dolphin
        const tail = raw.split(".").pop();
        return tail.slice(0, 3).toUpperCase();
    }

    function step(up: bool): void {
        Hyprland.dispatch(up ? 'hl.dsp.focus({ workspace = "e-1" })' : 'hl.dsp.focus({ workspace = "e+1" })');
    }

    Repeater {
        model: root.list

        BarItem {
            id: item

            required property var modelData

            padding: 8
            active: item.modelData?.focused ?? false
            readonly property bool needsAttention: !item.active && ((item.modelData?.urgent ?? false) || (Attention.pending[item.modelData?.id] ?? false))

            //  Titles of the windows on this workspace.
            //  Only built while the popup is actually up: window titles
            //  change constantly (browser tabs), and rebuilding this list
            //  for every workspace on every title change was the most
            //  frequent avoidable work in the bar.
            readonly property var titles: {
                if (!item.hoveredLong)
                    return [];
                const tops = item.modelData?.toplevels?.values ?? [];
                const out = [];
                for (let i = 0; i < tops.length; i++) {
                    const title = String(tops[i]?.title ?? "").trim();
                    out.push(title === "" ? "untitled" : title);
                }
                return out;
            }

            //  Cheap: just the count, for the popup's "n windows" line and
            //  to decide whether a popup is worth showing at all.
            readonly property int windowCount: item.modelData?.toplevels?.values?.length ?? 0

            //  One mark per window, capped at four - this is a glance, not
            //  a list. Built only while the key is held.
            readonly property var peekWindows: {
                if (!Peek.active)
                    return [];
                const tops = item.modelData?.toplevels?.values ?? [];
                const out = [];
                for (let i = 0; i < tops.length
                        && out.length < Config.workspacePeekMax; i++) {
                    const top = tops[i];
                    const cls = String(top?.wayland?.appId
                        ?? top?.lastIpcObject?.class ?? "").trim();
                    out.push({
                        "icon": root.iconFor(cls),
                        "label": root.shortName(cls).slice(0, 1)
                    });
                }
                return out;
            }

            readonly property bool peeking: Peek.active && item.windowCount > 0

            onClicked: {
                Attention.clear(item.modelData.id);
                Hyprland.dispatch('hl.dsp.focus({ workspace = ' + item.modelData.id + ' })');
            }
            onScrolled: delta => root.step(delta > 0)

            //  The cell is exactly as wide as its number, as it always
            //  was. The marks are laid out in a square drawn centred over
            //  that cell, overflowing into the padding rather than pushing
            //  it wider - so nothing in the bar moves when you peek.
            Item {
                id: face

                implicitWidth: number.implicitWidth
                implicitHeight: Config.barHeight

                MonoText {
                    id: number

                    text: item.modelData?.name || String(item.modelData?.id ?? "")
                    color: {
                        if (item.active)
                            return Theme.bg;
                        if (item.needsAttention)
                            return Config.workspaceAttentionColor;
                        //  Over the marks it has to stay readable, so it
                        //  brightens rather than staying dim.
                        return item.peeking ? Theme.fg : Theme.fgDim;
                    }
                    font.weight: item.needsAttention ? Font.Bold : Config.fontWeight

                    //  Positioned by hand rather than anchored, because the
                    //  two states want different origins and mixing anchors
                    //  with scale fights itself.
                    //
                    //  Centred at full size; tucked into the bottom-right
                    //  of the mark grid when peeking. The grid is centred
                    //  and wider than the cell, so its right edge sits past
                    //  the number's own box - which is what lets the badge
                    //  move without the cell changing width.
                    //
                    //  The origin is the top-left corner, so a scaled item
                    //  occupies width*scale from x: placing its right edge
                    //  means subtracting that, not the unscaled width.
                    transformOrigin: Item.TopLeft
                    scale: item.peeking ? Config.workspacePeekBadgeScale : 1
                    z: 2

                    //  The bottom-right cell of the board, aligned to its
                    //  right and bottom edges so a two-digit number grows
                    //  leftwards into its own cell instead of outwards.
                    x: item.peeking
                        ? Math.round(marks.x + marks.width
                            - number.width * Config.workspacePeekBadgeScale)
                        : Math.round((face.width - width) / 2)
                    y: item.peeking
                        ? Math.round(marks.y + marks.height
                            - number.height * Config.workspacePeekBadgeScale)
                        : Math.round((face.height - height) / 2)

                    Behavior on scale {
                        NumberAnimation {
                            duration: Config.animFast
                            easing.type: Easing.OutQuad
                        }
                    }
                }

                //  A fixed 2x2 board, not a grid that shrinks to its
                //  contents: the cells have to stay put so that one mark
                //  sits top-left and the number always has the bottom-right
                //  corner to itself.
                Item {
                    id: marks

                    anchors.centerIn: parent
                    width: Config.workspacePeekSize
                    height: Config.workspacePeekSize

                    readonly property int gap: 2
                    readonly property int cell:
                        Math.floor((Config.workspacePeekSize - marks.gap) / 2)

                    //  Row-major: 0 top-left, 1 top-right, 2 bottom-left,
                    //  3 bottom-right.
                    function cellX(i: int): int {
                        return (i % 2) * (marks.cell + marks.gap);
                    }

                    function cellY(i: int): int {
                        return Math.floor(i / 2) * (marks.cell + marks.gap);
                    }

                    visible: item.peeking
                    opacity: item.peeking ? 1 : 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Config.animFast
                        }
                    }

                    Repeater {
                        model: item.peeking ? item.peekWindows : []

                        Item {
                            required property var modelData
                            required property int index

                            x: marks.cellX(index)
                            y: marks.cellY(index)
                            width: marks.cell
                            height: marks.cell

                            IconImage {
                                anchors.fill: parent
                                source: parent.modelData.icon
                                visible: parent.modelData.icon !== ""
                                asynchronous: true
                            }

                            //  No icon resolved, or icons switched off: a
                            //  filled square still says "a window is here",
                            //  which is most of the point.
                            Rectangle {
                                anchors.fill: parent
                                visible: parent.modelData.icon === ""
                                color: item.active ? Theme.bg : Theme.fgDim
                            }
                        }
                    }
                }
            }

            BarPopup {
                anchorItem: item
                shown: item.hoveredLong && item.windowCount > 0

                Column {
                    spacing: 5

                    MonoText {
                        text: "workspace " + (item.modelData?.name ?? "") + "  ·  " + item.windowCount + (item.windowCount === 1 ? " window" : " windows")
                        color: Theme.fgFaint
                        font.pixelSize: Config.fontSmall
                        font.letterSpacing: 1
                    }

                    Repeater {
                        model: item.titles

                        MonoText {
                            required property var modelData

                            width: Math.min(implicitWidth, 320)
                            text: modelData
                            color: Theme.fg
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}
