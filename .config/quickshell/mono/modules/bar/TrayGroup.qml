//  mono :: system tray
//
//  Folded down to a single chevron, the way the Windows overflow works:
//  click it and the icons unfold inline in the bar. The tray sits at the
//  left end of the right-hand section, and that section is anchored to the
//  right edge, so the group grows leftwards as it opens - which is why the
//  glyph is "<" to open and ">" to close rather than an up arrow.
//
//  Left click on an icon opens the app's own menu, middle click is the
//  secondary action, right click activates.

import QtQuick
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.config
import qs.components

Row {
    id: root

    //  The bar window, needed as the anchor for tray menus.
    required property var barWindow

    readonly property int count: SystemTray.items?.values?.length ?? 0

    property bool expanded: !Config.trayCollapsed

    //  Scope, not an Item, so the Row does not try to lay it out.
    TrayMenu {
        id: trayMenu
    }

    //  A tray menu is a window of its own, so opening one takes the pointer
    //  out of the bar - which would fold the tray up from under the menu
    //  that is still open. Cleared when the pointer comes back, so
    //  auto-collapse picks up again after you are done with the menu.
    readonly property bool menuOpened: trayMenu.isOpen
    onMenuOpenedChanged: {
        if (root.menuOpened) collapse.stop();
        else if (Config.trayAutoCollapse && root.expanded && !groupHover.hovered) collapse.restart();
    }

    height: Config.barHeight
    spacing: 2
    visible: root.count > 0

    function toggle(): void {
        if (root.expanded) trayMenu.close();
        root.expanded = !root.expanded;
    }

    //  Nothing left to unfold: go back to the configured resting state
    //  rather than leaving a chevron that opens onto nothing.
    onCountChanged: if (root.count === 0) {
        trayMenu.close();
        root.expanded = !Config.trayCollapsed;
    }

    //  A handler rather than a MouseArea: this only needs to know where the
    //  pointer is, and it must not take clicks away from the icons.
    HoverHandler {
        id: groupHover

        onHoveredChanged: {
            if (groupHover.hovered) {
                collapse.stop();
            } else if (Config.trayAutoCollapse && root.expanded && !root.menuOpened) {
                collapse.restart();
            }
        }
    }

    Timer {
        id: collapse

        interval: Config.trayCollapseDelay

        onTriggered: if (!groupHover.hovered && !root.menuOpened)
            root.expanded = false;
    }

    BarItem {
        id: chevron

        padding: Config.trayPadding + 1

        onClicked: root.toggle()

        //  The glyph flip already says which way this goes, so the state
        //  does not also need a filled block: open is just brighter. The
        //  filled treatment is reserved for states that persist, the way
        //  DND does on the notification item.
        MonoText {
            text: root.expanded ? Config.trayCollapse : Config.trayExpand
            font.family: Config.fontMono
            font.letterSpacing: 0
            color: root.expanded ? Theme.fg : Theme.fgFaint
            font.pixelSize: Config.fontSmall

            Behavior on color {
                ColorAnimation {
                    duration: Config.animFast
                }
            }
        }
    }

    Item {
        id: overflow

        width: root.expanded ? items.implicitWidth : 0
        height: Config.barHeight

        //  Folded away costs nothing to draw; the invisible Row is
        //  left out of the layout. The
        //  icons are only instantiated while unfolded.
        visible: overflow.width > 0

        //  Only pay for the scissor while something is actually cut off.
        clip: overflow.width < items.implicitWidth


        Row {
            id: items

            height: Config.barHeight
            spacing: 2

            Repeater {
                model: root.expanded ? SystemTray.items : null

                BarItem {
                    id: item

                    required property var modelData

                    padding: Config.trayPadding
                    property bool suppressTooltip: false
                    Component.onDestruction: if (trayMenu && trayMenu.anchorItem === item) trayMenu.close()
                    Connections {
                        target: item
                        function onHoveredChanged(): void {
                            if (!item.hovered) item.suppressTooltip = false;
                        }
                    }

                    //  Left click opens the app's own menu, which is what you
                    //  usually want from a tray icon. Right click activates it.
                    onClicked: {
                        if (item.modelData.hasMenu)
                            item.showMenu(item.width / 2, Config.barHeight);
                        else
                            item.modelData.activate();
                    }

                    onMiddleClicked: item.modelData.secondaryActivate()

                    onRightClicked: {
                        if (item.modelData.onlyMenu)
                            item.showMenu(item.width / 2, Config.barHeight);
                        else
                            item.modelData.activate();
                    }

                    onScrolled: delta => item.modelData.scroll(delta > 0 ? -1 : 1, false)

                    //  Was modelData.display(), which hands the menu to
                    //  Qt and gets a stock widget menu back: rounded,
                    //  padded, and nothing like the rest of the shell.
                    //  TrayMenu draws the same DBusMenu tree itself.
                    function showMenu(x: real, y: real): void {
                        if (!item.modelData.hasMenu)
                            return;
                        item.suppressTooltip = true;
                        //  Same icon again closes it, the way a toggle
                        //  should - otherwise the only way out is to move
                        //  the pointer off and wait.
                        if (trayMenu.trayItem === item.modelData) {
                            trayMenu.close();
                            return;
                        }
                        trayMenu.open(item.modelData, item);
                    }

                    //  What every other bar item does on hover, and the
                    //  tray was the only thing without it: an icon alone
                    //  does not say which app it is, or what it is doing.
                    //
                    //  Hidden while the menu is open - a popup and a menu
                    //  hanging off the same icon at once is just clutter.
                    BarPopup {
                        anchorItem: item
                        shown: root.expanded && item.hoveredLong && !trayMenu.isOpen && !item.suppressTooltip

                        Column {
                            spacing: 4

                            MonoText {
                                text: String(item.modelData?.title
                                    ?? item.modelData?.id ?? "tray item")
                                color: Theme.fg
                            }

                            //  The SNI tooltip, when the app sets one.
                            //  Many do not, so both lines hide themselves
                            //  rather than leaving an empty gap.
                            MonoText {
                                text: String(item.modelData?.tooltipTitle ?? "")
                                color: Theme.fgDim
                                font.pixelSize: Config.fontSmall
                                visible: text !== ""
                            }

                            MonoText {
                                text: String(item.modelData?.tooltipDescription ?? "")
                                color: Theme.fgFaint
                                font.pixelSize: Config.fontSmall
                                visible: text !== ""
                            }

                            MonoText {
                                text: item.modelData?.hasMenu
                                    ? "click menu  ·  right open  ·  middle secondary"
                                    : "click open  ·  middle secondary"
                                color: Theme.fgFaint
                                font.pixelSize: Config.fontSmall
                            }
                        }
                    }

                    IconImage {
                        source: item.modelData?.icon ?? ""
                        implicitSize: Config.trayIconSize
                        width: Config.trayIconSize
                        height: Config.trayIconSize
                        asynchronous: true
                    }
                }
            }
        }
    }
}
