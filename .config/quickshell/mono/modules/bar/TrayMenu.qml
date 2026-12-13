//  mono :: tray menu
//
//  A tray icon's own menu, drawn here instead of by Qt.
//
//  The entries arrive over DBusMenu as plain data - labels, enabled
//  flags, separators, submenus. SystemTrayItem.display() hands that to a
//  platform menu, which Qt draws in its own widget style: rounded, padded
//  and nothing to do with the rest of the shell. QsMenuOpener gives the
//  same tree as a model, so it can be drawn like every other popup here.
//
//  Submenus open in place with a Back row rather than flying out, which
//  keeps the whole thing inside one window and one focus grab.

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import qs.config
import qs.components

Scope {
    id: root

    property var trayItem: null

    //  Where the icon sits, in screen coordinates. The bar spans the
    //  screen, so a position mapped into the bar window is already this.
    property real anchorX: 0

    property var screenRef: null
    readonly property bool isOpen: root.trayItem !== null

    //  The path from the top of the menu down to what is on screen. Each
    //  level gets its own opener below, because an opener owns its handle:
    //  pointing one opener at a submenu releases the parent, and releasing
    //  a handle takes the whole tree with it. A ladder of four covers any
    //  tray menu that exists in practice.
    property var stack: []

    readonly property int depth: root.stack.length

    readonly property var currentOpener: {
        if (root.depth <= 1) return o0;
        if (root.depth === 2) return o1;
        if (root.depth === 3) return o2;
        return o3;
    }

    property int selected: 0

    QsMenuOpener { id: o0; menu: root.stack.length > 0 ? root.stack[0] : null }
    QsMenuOpener { id: o1; menu: root.stack.length > 1 ? root.stack[1] : null }
    QsMenuOpener { id: o2; menu: root.stack.length > 2 ? root.stack[2] : null }
    QsMenuOpener { id: o3; menu: root.stack.length > 3 ? root.stack[3] : null }

    //  What the current level actually shows.
    //
    //  Two bits of tidying the protocol asks for and Qt does silently:
    //  labels carry access-key underscores ("_Quit"), and apps emit
    //  separators around entries they have hidden, which arrive here as
    //  separators with nothing between them.
    readonly property var entries: {
        const src = Array.from(root.currentOpener?.children?.values ?? []);
        const out = [];
        for (let i = 0; i < src.length; i++) {
            const e = src[i];
            if (!e) continue;
            if (e.isSeparator) {
                //  Never first, never two in a row. Trailing ones are
                //  dropped after the loop.
                if (out.length === 0) continue;
                if (out[out.length - 1].isSeparator) continue;
            }
            out.push(e);
        }
        while (out.length > 0 && out[out.length - 1].isSeparator)
            out.pop();
        return out;
    }

    function label(e): string {
        //  Strip the mnemonic marker, not every underscore: "_Quit" is a
        //  label with an access key, "my_file" is a name.
        return String(e?.text ?? "").replace(/_(?=[A-Za-z])/g, "");
    }

    function selectable(i: int): bool {
        const e = root.entries[i];
        return !!e && !e.isSeparator && e.enabled !== false;
    }

    function step(dir: int): void {
        const n = root.entries.length;
        if (n === 0) return;
        let i = root.selected;
        for (let k = 0; k < n; k++) {
            i = (i + dir + n) % n;
            if (root.selectable(i)) {
                root.selected = i;
                return;
            }
        }
    }

    function first(): void {
        root.selected = 0;
        if (!root.selectable(0))
            root.step(1);
    }

    function open(item, x: real, scr): void {
        if (!item?.hasMenu || !item.menu)
            return;
        root.trayItem = item;
        root.anchorX = x;
        root.screenRef = scr;
        root.stack = [item.menu];
        root.first();
        grab.active = true;
    }

    function close(): void {
        grab.active = false;
        root.trayItem = null;
        root.stack = [];
        root.selected = 0;
    }

    function descend(e): void {
        if (!e?.hasChildren) return;
        if (root.stack.length >= 4) return;
        root.stack = root.stack.concat([e]);
        root.first();
    }

    function back(): void {
        if (root.stack.length <= 1) {
            root.close();
            return;
        }
        root.stack = root.stack.slice(0, root.stack.length - 1);
        root.first();
    }

    function activate(e): void {
        if (!e || e.isSeparator || e.enabled === false)
            return;
        if (e.hasChildren) {
            root.descend(e);
            return;
        }
        e.triggered();
        root.close();
    }

    HyprlandFocusGrab {
        id: grab
        windows: [win]
        onCleared: root.close()
    }

    PanelWindow {
        id: win

        visible: root.isOpen
        screen: root.screenRef

        WlrLayershell.namespace: "mono-tray-menu"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"

        //  Without this the window starts below the bar's reserved strip,
        //  and the card is then pushed a further barHeight down by its own
        //  y - landing roughly two bars from the top. Ignore makes the
        //  coordinates true screen coordinates, as in every other
        //  full-screen overlay here.
        exclusionMode: ExclusionMode.Ignore

        //  Anywhere outside the card closes it.
        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }

        //  A PanelWindow is not an Item, so it has neither focus nor Keys.
        //  An Item filling it carries both - the same arrangement
        //  SessionMenu uses. No MouseArea here, so clicks fall through to
        //  the one below it and to the card above.
        Item {
            id: keys

            anchors.fill: parent
            focus: true

            Keys.onEscapePressed: root.back()
            Keys.onUpPressed: root.step(-1)
            Keys.onDownPressed: root.step(1)
            Keys.onLeftPressed: root.back()
            Keys.onRightPressed: root.descend(root.entries[root.selected])
            Keys.onReturnPressed: root.activate(root.entries[root.selected])
            Keys.onEnterPressed: root.activate(root.entries[root.selected])

            //  Same letters as the launcher.
            Keys.onPressed: event => {
                if (event.modifiers & Qt.ControlModifier) {
                    if (event.key === Qt.Key_J) { root.step(1); event.accepted = true; }
                    else if (event.key === Qt.Key_K) { root.step(-1); event.accepted = true; }
                }
            }
        }

        Rectangle {
            id: card

            //  Clamped so a menu opened under the rightmost icon does not
            //  run off the screen.
            x: Math.round(Math.max(Config.trayMenuMargin,
                   Math.min(root.anchorX,
                            win.width - card.width - Config.trayMenuMargin)))
            y: Config.barTop
                ? Config.barHeight + Config.trayMenuGap
                : win.height - Config.barHeight - Config.trayMenuGap - card.height

            width: Math.max(Config.trayMenuMinWidth, body.implicitWidth + Config.popupPadding * 2)
            height: Math.min(body.implicitHeight + Config.popupPadding * 2,
                             win.height * 0.8)

            color: Theme.bg
            border.width: 1
            border.color: Theme.border

            //  The card itself must not close the menu.
            MouseArea { anchors.fill: parent }

            Flickable {
                anchors.fill: parent
                anchors.margins: Config.popupPadding
                contentHeight: body.implicitHeight
                clip: true
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: body

                    width: parent.width
                    spacing: 0

                    //  Only shown inside a submenu. Escape and Left do the
                    //  same thing, but a visible row says the way out
                    //  exists without having to know that.
                    Rectangle {
                        visible: root.depth > 1
                        width: parent.width
                        height: Config.trayMenuRowHeight
                        color: "transparent"

                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.back()
                        }

                        MonoText {
                            x: Config.trayMenuPadding
                            anchors.verticalCenter: parent.verticalCenter
                            text: "←  back"
                            color: Theme.fgFaint
                            font.pixelSize: Config.fontSmall
                        }
                    }

                    Rectangle {
                        visible: root.depth > 1
                        width: parent.width
                        height: 1
                        color: Theme.border
                    }

                    Repeater {
                        model: root.entries

                        Item {
                            id: row

                            required property var modelData
                            required property int index

                            readonly property bool sep: row.modelData?.isSeparator ?? false
                            readonly property bool usable: !row.sep
                                && row.modelData?.enabled !== false

                            width: parent.width
                            height: row.sep ? Config.trayMenuSepHeight
                                            : Config.trayMenuRowHeight

                            Rectangle {
                                visible: row.sep
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: 1
                                color: Theme.border
                            }

                            Rectangle {
                                visible: !row.sep
                                anchors.fill: parent
                                color: row.index === root.selected && row.usable
                                    ? Theme.fg
                                    : "transparent"
                            }

                            MouseArea {
                                anchors.fill: parent
                                enabled: row.usable

                                //  Keyboard owns the selection; see Launcher.
                                onClicked: root.activate(row.modelData)
                            }

                            MonoText {
                                visible: !row.sep
                                x: Config.trayMenuPadding
                                width: parent.width - Config.trayMenuPadding * 2
                                    - (row.modelData?.hasChildren ? 16 : 0)
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideRight
                                text: root.label(row.modelData)
                                color: !row.usable ? Theme.fgFaint
                                    : row.index === root.selected ? Theme.bg
                                    : Theme.fg
                            }

                            MonoText {
                                visible: !row.sep && (row.modelData?.hasChildren ?? false)
                                anchors.right: parent.right
                                anchors.rightMargin: Config.trayMenuPadding
                                anchors.verticalCenter: parent.verticalCenter
                                text: "›"
                                color: row.index === root.selected ? Theme.bg : Theme.fgFaint
                            }
                        }
                    }

                    MonoText {
                        visible: root.entries.length === 0
                        width: parent.width
                        height: Config.trayMenuRowHeight
                        x: Config.trayMenuPadding
                        verticalAlignment: Text.AlignVCenter
                        text: "no entries"
                        color: Theme.fgFaint
                        font.pixelSize: Config.fontSmall
                    }
                }
            }
        }
    }
}
