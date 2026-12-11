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

    function entryFor(cls: string): var {
        const key = String(cls).toLowerCase().trim();
        if (key === "")
            return null;
        if (root.entryCache[key] !== undefined)
            return root.entryCache[key];

        let found = null;
        const entries = DesktopEntries.applications?.values ?? [];
        for (let i = 0; i < entries.length && !found; i++) {
            const e = entries[i];
            if (!e)
                continue;
            const id = String(e.id ?? "").toLowerCase().replace(/\.desktop$/, "");
            //  Exact id, then reverse-DNS (org.kde.dolphin for "dolphin"),
            //  then the display name.
            if (id === key || id.endsWith("." + key)
                || String(e.name ?? "").toLowerCase() === key)
                found = e;
        }
        root.entryCache[key] = found;
        return found;
    }

    //  "" when the icon cannot be resolved, which the delegate turns into
    //  a text label rather than an empty slot.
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

                    anchors.centerIn: parent
                    text: item.modelData?.name || String(item.modelData?.id ?? "")
                    color: item.active ? Theme.bg : (item.needsAttention ? Config.workspaceAttentionColor : Theme.fgDim)
                    font.weight: item.needsAttention ? Font.Bold : Config.fontWeight

                    opacity: item.peeking ? 0 : 1
                    visible: opacity > 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Config.animFast
                        }
                    }
                }

                Grid {
                    id: marks

                    anchors.centerIn: parent
                    //  Two columns gives exactly the shapes asked for: one
                    //  alone, two side by side, three as two-over-one, four
                    //  as a square.
                    columns: item.peekWindows.length > 1 ? 2 : 1
                    spacing: 2

                    //  One mark fills the square; more than one and they
                    //  halve to fit it.
                    readonly property int cell: item.peekWindows.length > 1
                        ? Math.floor((Config.workspacePeekSize - spacing) / 2)
                        : Config.workspacePeekSize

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
