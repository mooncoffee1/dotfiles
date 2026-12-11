// Text-only MRU window switcher; no thumbnails or idle polling.
import QtQuick
import QtQml
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.config
import qs.components

Scope {
    id: root
    property bool allowed: true
    property bool isOpen: false
    property var entries: []
    property var history: []
    property int selected: 0
    property string screenName: ""
    property string pendingAddress: ""

    function addr(t): string {
        const a = String(t.address ?? "");
        if (/^(0x)?[0-9a-fA-F]+$/.test(a)) return a.startsWith("0x") ? a : "0x" + a;
        return "";
    }
    function windows(): var {
        const result = [];
        for (const w of (Hyprland.workspaces?.values ?? [])) {
            if (w.id <= 0) continue;
            for (const t of (w.toplevels?.values ?? [])) {
                const a = addr(t);
                if (!a) continue;
                const info = t.lastIpcObject ?? {};
                result.push({ address: a, title: String(t.title || info.title || info.class || "Untitled"), app: String(t.handle?.appId || t.wayland?.appId || info.class || "Window"), workspace: String(w.name || w.id), active: !!(t.activated || t === Hyprland.activeToplevel), rank: Number(info.focusHistoryID ?? 999999) });
            }
        }
        return result;
    }
    function remember(): void {
        const items = windows();
        const active = items.find(x => x.active);
        if (!active) return;
        const live = new Set(items.map(x => x.address));
        root.history = [active.address, ...root.history.filter(a => a !== active.address && live.has(a))];
    }
    Connections {
        target: Hyprland
        function onActiveToplevelChanged() { Qt.callLater(root.remember); }
    }
    Component.onCompleted: Qt.callLater(root.remember)
    onAllowedChanged: if (!allowed) cancel()

    function cycle(reverse: bool): void {
        if (!allowed) return;
        if (!isOpen) {
            root.remember();
            const items = windows();
            const order = root.history;
            function rank(x) { const i = order.indexOf(x.address); return i < 0 ? 1000000 + x.rank : i; }
            items.sort((a, b) => Number(b.active) - Number(a.active) || rank(a) - rank(b));
            if (items.length < 2) return;
            root.entries = items;
            const current = items.findIndex(x => x.active);
            root.selected = current < 0 ? (reverse ? items.length - 1 : 0) : (current + (reverse ? -1 : 1) + items.length) % items.length;
            root.screenName = Hyprland.focusedMonitor?.name || Quickshell.screens[0]?.name || "";
            root.isOpen = true;
        } else {
            root.selected = (root.selected + (reverse ? -1 : 1) + root.entries.length) % root.entries.length;
        }
        watchdog.restart();
    }
    function cancel(): void {
        root.isOpen = false;
        root.pendingAddress = "";
        watchdog.stop();
        activateTimer.stop();
    }
    function accept(): void {
        if (!root.isOpen || !root.allowed) return;
        const item = root.entries[root.selected];
        root.isOpen = false;
        watchdog.stop();
        if (item) {
            root.pendingAddress = item.address;
            activateTimer.restart();
        }
    }
    // Let the layer surface release exclusive keyboard focus before dispatch.
    Timer {
        id: activateTimer
        interval: 100
        onTriggered: {
            const a = root.pendingAddress;
            root.pendingAddress = "";
            if (root.allowed && /^(0x)[0-9a-fA-F]+$/.test(a) && root.windows().some(x => x.address === a)) {
                Hyprland.dispatch('hl.dsp.focus({ window = "address:' + a + '" })');
                Hyprland.dispatch('hl.dsp.window.alter_zorder({ mode = "top" })');
            }
        }
    }
    // Escape hatch if a compositor fails to deliver the Alt release event.
    Timer { id: watchdog; interval: 8000; onTriggered: root.cancel() }

    PanelWindow {
        id: win
        screen: Quickshell.screens.find(s => s.name === root.screenName) || Quickshell.screens[0] || null
        visible: root.isOpen
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "mono-switcher"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        onVisibleChanged: if (visible) keys.forceActiveFocus()

        MouseArea { anchors.fill: parent; onClicked: root.cancel() }
        Item {
            id: keys
            anchors.fill: parent
            focus: true
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) root.cancel();
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.accept();
                else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) root.cycle(event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier) !== 0);
                else if (event.key === Qt.Key_Up) root.cycle(true);
                else if (event.key === Qt.Key_Down) root.cycle(false);
                else return;
                event.accepted = true;
            }
            Keys.onReleased: event => {
                if (event.key === Qt.Key_Alt) { root.accept(); event.accepted = true; }
            }
            Rectangle {
                anchors.centerIn: parent
                width: Math.min(520, Math.max(240, parent.width - 32))
                height: 36 + list.height + 12
                color: Theme.bg
                border.width: 1
                border.color: Theme.border
                MouseArea { anchors.fill: parent }
                MonoText {
                    x: 14; y: 10
                    text: "WINDOWS  /  " + root.entries.length
                    font.pixelSize: Config.fontSmall
                    color: Theme.fgDim
                }
                ListView {
                    id: list
                    x: 8; y: 36; width: parent.width - 16
                    height: Math.min(root.entries.length * 48, Math.max(48, Math.min(384, keys.height - 90)))
                    model: root.entries
                    currentIndex: root.selected
                    clip: true
                    onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        width: list.width; height: 48
                        color: index === root.selected ? Theme.fg : Theme.bg
                        MonoText {
                            x: 10; y: 7; width: parent.width - 80
                            text: row.modelData.title
                            elide: Text.ElideRight
                            color: row.index === root.selected ? Theme.bg : Theme.fg
                        }
                        MonoText {
                            x: 10; y: 25; width: parent.width - 80
                            text: row.modelData.app
                            elide: Text.ElideRight
                            font.pixelSize: Config.fontSmall
                            color: row.index === root.selected ? Theme.bg : Theme.fgDim
                        }
                        MonoText {
                            anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                            text: "WS " + row.modelData.workspace
                            color: row.index === root.selected ? Theme.bg : Theme.fgDim
                            font.pixelSize: Config.fontSmall
                        }
                        MouseArea { anchors.fill: parent; onClicked: { root.selected = row.index; root.accept(); } }
                    }
                }
            }
        }
    }
}
