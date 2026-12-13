//  mono :: tray menu
//
//  A tray icon's own menu, drawn here instead of by Qt.
//
//  The entries arrive over DBusMenu as plain data - labels, enabled
//  flags, separators, submenus. SystemTrayItem.display() hands that to a
//  platform menu, which Qt draws in its own widget style: rounded,
//  padded and nothing to do with the rest of the shell. QsMenuOpener
//  gives the same tree as a model, so it can be drawn here.
//
//  A PopupWindow, exactly like BarPopup, and that is the point. It was a
//  full-screen layer surface first, and no amount of animation rule made
//  it feel like part of the bar - because it was not. A popup hangs off
//  the bar's own surface, so the compositor places it against the icon,
//  flips it when it would run off-screen, and never animates it as a
//  window of its own.
//
//  The cost is keyboard focus. An xdg-popup takes keys from its parent
//  surface, and the bar does not have them. Clicking an icon is already
//  a mouse gesture, so this is the right side of that trade.
//
//  Submenus open in place with a Back row rather than flying out.

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import qs.config
import qs.components

PopupWindow {
    id: root

    property Item anchorItem: null

    //  The app's name, captured once when the menu opens.
    //
    //  Bound live it flickers: title can still be empty on the first
    //  frame and fill in a moment later, so the heading visibly changes
    //  under you just as the popup appears.
    property string heading: ""

    //  DBusMenu answers asynchronously, so the entries are not there on
    //  the frame the popup is created. Shown immediately, the card opens
    //  as a heading-sized sliver and then jumps to full height - which
    //  is the flicker. Wait for the first batch, with a short deadline so
    //  a genuinely empty menu still appears.
    property bool ready: false

    onEntriesChanged: if (root.entries.length > 0) root.ready = true

    Timer {
        id: settle
        interval: 140
        onTriggered: root.ready = true
    }

    property var trayItem: null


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

    function open(item, anchor: Item): void {
        if (!item?.hasMenu || !item.menu)
            return;
        root.anchorItem = anchor;
        root.trayItem = item;
        root.heading = String(item.title ?? item.id ?? "menu").toLowerCase();
        root.ready = false;
        root.stack = [item.menu];
        leave.stop();
        settle.restart();
    }

    function close(): void {
        leave.stop();
        settle.stop();
        root.ready = false;
        root.trayItem = null;
        root.anchorItem = null;
        root.stack = [];
    }

    function descend(e): void {
        if (!e?.hasChildren) return;
        if (root.stack.length >= 4) return;
        root.stack = root.stack.concat([e]);
    }

    function back(): void {
        if (root.stack.length <= 1) {
            root.close();
            return;
        }
        root.stack = root.stack.slice(0, root.stack.length - 1);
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

    //  No HyprlandFocusGrab here.
    //
    //  The grab is for layer surfaces. Aimed at an xdg-popup it takes
    //  input before the popup is mapped, and then nothing can receive it
    //  - the bar stops responding and the menu never appears.
    //
    //  So this closes the way the hover popups do: when the pointer has
    //  been off both the icon and the card for a moment. Generous enough
    //  that crossing the gap between them does not dismiss it.
    property bool cardHovered: false

    readonly property bool anchorHovered: root.anchorItem?.hovered ?? false

    onCardHoveredChanged: root.settle()
    onAnchorHoveredChanged: root.settle()

    function settle(): void {
        if (root.cardHovered || root.anchorHovered)
            leave.stop();
        else if (root.trayItem !== null)
            leave.restart();
    }

    Timer {
        id: leave
        interval: Config.trayMenuCloseDelay
        onTriggered: if (!root.cardHovered && !root.anchorHovered) root.close();
    }

    anchor.item: root.anchorItem
    anchor.edges: Config.barTop ? Edges.Bottom : Edges.Top
    anchor.gravity: Config.barTop ? Edges.Bottom : Edges.Top

    visible: root.trayItem !== null && root.anchorItem !== null && root.ready
    color: "transparent"

    //  A fixed width, not one measured from the rows.
    //
    //  Deriving it from body.implicitWidth is a layout loop: the popup
    //  sizes to its content, the Flickable fills the popup, the Column
    //  fills the Flickable and every row fills the Column - so the
    //  widest row depends on the width it is being asked to produce.
    //  Qt calls that "Column called polish() inside updatePolish()".
    //
    //  Every other popup here is a fixed width anyway, so this also stops
    //  tray menus being the one thing that changes size.
    implicitWidth: Config.trayMenuWidth
    //  Height is safe to measure: a row's height is a constant, so it
    //  cannot depend on the height being computed from it.
    implicitHeight: Math.min(body.implicitHeight + Config.popupPadding * 2 + 2,
                             Config.trayMenuMaxHeight)

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        border.width: 1
        border.color: Theme.border

        HoverHandler {
            id: cardHover
            onHoveredChanged: root.cardHovered = cardHover.hovered
        }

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

                //  The same heading every other popup opens with: small,
                //  dim, uppercase, letter-spaced. Says which app's menu
                //  this is, which the icon alone does not always.
                MonoText {
                    width: parent.width
                    height: Config.trayMenuRowHeight
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    text: root.heading
                    color: Theme.fgDim
                    font.pixelSize: Config.fontSmall
                    font.letterSpacing: 1
                }

                //  Same rule the battery popup uses between its blocks.
                //  Sits in its own padded row so the heading and the
                //  first entry are not pressed against it.
                Item {
                    width: parent.width
                    height: Config.trayMenuSepHeight

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 1
                        color: Theme.border
                    }
                }

                //  Only inside a submenu. A visible row says the way out
                //  exists without having to guess at a key.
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
                        text: "\u2190  back"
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

                        //  Theme.surface on hover, the way a bar item
                        //  does it. Inverting to Theme.fg is the
                        //  launcher's language, and made the menu read as
                        //  a different kind of thing.
                        Rectangle {
                            visible: !row.sep
                            anchors.fill: parent
                            color: hover.hovered && row.usable
                                ? Theme.surface
                                : "transparent"

                            Behavior on color {
                                ColorAnimation { duration: 90 }
                            }
                        }

                        HoverHandler { id: hover }

                        MouseArea {
                            anchors.fill: parent
                            enabled: row.usable
                            onClicked: root.activate(row.modelData)
                        }

                        //  Flush with the heading, like the content of
                        //  every other popup. The highlight is inset with
                        //  it rather than bleeding to the card edge.
                        MonoText {
                            visible: !row.sep
                            x: Config.trayMenuPadding
                            width: parent.width - Config.trayMenuPadding
                                - (row.modelData?.hasChildren ? 14 : 0)
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            text: root.label(row.modelData)
                            color: row.usable ? Theme.fg : Theme.fgFaint
                        }

                        MonoText {
                            visible: !row.sep && (row.modelData?.hasChildren ?? false)
                            anchors.right: parent.right
                            anchors.rightMargin: Config.trayMenuPadding
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\u203a"
                            color: hover.hovered ? Theme.fgDim : Theme.fgFaint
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
