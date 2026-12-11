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

            //  One entry per distinct application on this workspace, built
            //  only while the key is held. Two windows of the same app are
            //  one slot with a count, which is what you actually want to
            //  know at a glance.
            readonly property var apps: {
                if (!Peek.active)
                    return [];
                const tops = item.modelData?.toplevels?.values ?? [];
                const out = [];
                const index = ({});
                for (let i = 0; i < tops.length; i++) {
                    const top = tops[i];
                    const cls = String(top?.wayland?.appId
                        ?? top?.lastIpcObject?.class ?? "").trim();
                    const key = cls.toLowerCase() || ("?" + i);
                    if (index[key] !== undefined) {
                        out[index[key]].count += 1;
                        continue;
                    }
                    if (out.length >= Config.workspacePeekMax) {
                        //  Everything past the cap collapses into a tail
                        //  count rather than widening the bar without end.
                        continue;
                    }
                    index[key] = out.length;
                    out.push({
                        "cls": cls,
                        "icon": root.iconFor(cls),
                        "label": root.shortName(cls),
                        "count": 1
                    });
                }
                return out;
            }

            readonly property int overflow: {
                if (!Peek.active)
                    return 0;
                const tops = item.modelData?.toplevels?.values ?? [];
                const shown = item.apps.reduce((n, a) => n + a.count, 0);
                return Math.max(0, tops.length - shown);
            }

            readonly property bool peeking: Peek.active && item.windowCount > 0

            onClicked: {
                Attention.clear(item.modelData.id);
                Hyprland.dispatch('hl.dsp.focus({ workspace = ' + item.modelData.id + ' })');
            }
            onScrolled: delta => root.step(delta > 0)

            //  Two states in one box: the number, and the windows. The box
            //  owns its own width so the bar grows and shrinks smoothly
            //  rather than snapping when the key goes down.
            Item {
                id: face

                implicitWidth: item.peeking
                    ? Math.max(number.implicitWidth, apps.implicitWidth)
                    : number.implicitWidth
                implicitHeight: Config.barHeight

                Behavior on implicitWidth {
                    NumberAnimation {
                        duration: Config.animNormal
                        easing.type: Easing.OutQuad
                    }
                }

                MonoText {
                    id: number

                    text: item.modelData?.name || String(item.modelData?.id ?? "")
                    color: item.active ? Theme.bg : (item.needsAttention ? Config.workspaceAttentionColor : Theme.fgDim)
                    font.weight: item.needsAttention ? Font.Bold : Config.fontWeight

                    //  Scale rather than font size: a transform costs
                    //  nothing per frame, a relayout does.
                    transformOrigin: Item.TopLeft
                    scale: item.peeking ? Config.workspacePeekScale : 1
                    x: item.peeking ? 0 : (face.width - width) / 2
                    y: item.peeking ? 0 : (face.height - height) / 2
                    opacity: item.peeking ? 0.75 : 1

                    Behavior on scale { NumberAnimation { duration: Config.animNormal; easing.type: Easing.OutQuad } }
                    Behavior on x { NumberAnimation { duration: Config.animNormal; easing.type: Easing.OutQuad } }
                    Behavior on y { NumberAnimation { duration: Config.animNormal; easing.type: Easing.OutQuad } }
                    Behavior on opacity { NumberAnimation { duration: Config.animFast } }
                }

                Row {
                    id: apps

                    anchors.centerIn: parent
                    spacing: 4
                    //  Nothing is instantiated until the key goes down, and
                    //  the delegates are destroyed when it comes up.
                    visible: item.peeking
                    opacity: item.peeking ? 1 : 0

                    Behavior on opacity { NumberAnimation { duration: Config.animNormal } }

                    Repeater {
                        model: item.peeking ? item.apps : []

                        Item {
                            required property var modelData

                            width: Config.workspacePeekIconSize
                            height: Config.workspacePeekIconSize
                            anchors.verticalCenter: parent.verticalCenter

                            IconImage {
                                anchors.fill: parent
                                source: parent.modelData.icon
                                visible: parent.modelData.icon !== ""
                                asynchronous: true
                            }

                            //  No icon resolved, or icons switched off: the
                            //  app still has to be identifiable.
                            MonoText {
                                anchors.centerIn: parent
                                visible: parent.modelData.icon === ""
                                text: parent.modelData.label
                                color: item.active ? Theme.bg : Theme.fg
                                font.pixelSize: Config.fontSmall - 1
                            }

                            //  Two windows of the same app.
                            MonoText {
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                visible: parent.modelData.count > 1
                                text: String(parent.modelData.count)
                                color: item.active ? Theme.bg : Theme.fgDim
                                font.pixelSize: Config.fontSmall - 2
                            }
                        }
                    }

                    MonoText {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: item.overflow > 0
                        text: "+" + item.overflow
                        color: item.active ? Theme.bg : Theme.fgFaint
                        font.pixelSize: Config.fontSmall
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
