//  mono :: workspaces
//
//  Shows the workspaces that exist on this screen. Active one is inverted,
//  urgent one is marked. Click to switch, scroll to step through, hover to
//  see what is on it.

import QtQuick
import Quickshell.Hyprland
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
            readonly property var titles: {
                const tops = item.modelData?.toplevels?.values ?? [];
                const out = [];
                for (let i = 0; i < tops.length; i++) {
                    const title = String(tops[i]?.title ?? "").trim();
                    out.push(title === "" ? "untitled" : title);
                }
                return out;
            }

            onClicked: {
                Attention.clear(item.modelData.id);
                Hyprland.dispatch('hl.dsp.focus({ workspace = ' + item.modelData.id + ' })');
            }
            onScrolled: delta => root.step(delta > 0)

            MonoText {
                text: item.modelData?.name || String(item.modelData?.id ?? "")
                color: item.active ? Theme.bg : (item.needsAttention ? Config.workspaceAttentionColor : Theme.fgDim)
                font.weight: item.needsAttention ? Font.Bold : Config.fontWeight
            }

            BarPopup {
                anchorItem: item
                shown: item.hoveredLong && item.titles.length > 0

                Column {
                    spacing: 5

                    MonoText {
                        text: "workspace " + (item.modelData?.name ?? "") + "  ·  " + item.titles.length + (item.titles.length === 1 ? " window" : " windows")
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
