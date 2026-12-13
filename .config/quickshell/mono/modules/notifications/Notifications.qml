//  mono :: notification popups
//
//  Stacked in the bottom right of whichever screen has focus. Click a card
//  to dismiss it, right click to clear all. Critical notifications do not
//  time out.
//
//  Bottom right rather than top right: the top of the screen is where the
//  bar already is, so a notification there lands in the strip you glance at
//  for the clock and the battery. Down here it is out of the way of both
//  that and the window title.
//
//  To put them back at the top, swap `bottom` for `top` in the anchors and
//  restore the .reverse() on `shown`.

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import qs.services

Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win

        required property var modelData
        screen: win.modelData

        //  Only the focused monitor shows popups, so they don't appear twice.
        readonly property bool isFocusedScreen: {
            const focused = Hyprland.focusedMonitor?.name ?? "";
            if (focused === "")
                return (Quickshell.screens[0]?.name ?? "") === (win.modelData?.name ?? "");
            return focused === (win.modelData?.name ?? "");
        }

        //  Oldest first, capped so a burst can't fill the screen. Not
        //  reversed, unlike the top-anchored version: stacking downward
        //  from the top and upward from the bottom both want the newest
        //  card nearest the screen edge, which is opposite ends of the
        //  column. Older ones get pushed away from the corner.
        readonly property var shown: (Notifs.popups ?? []).slice(-Config.notifMaxVisible)

        //  Not while either right-edge panel is open. They cover this
        //  corner, and the centre already lists the notification anyway.
        visible: win.shown.length > 0 && win.isFocusedScreen && !Notifs.dnd
            && !Notifs.centreOpen && !Notifs.panelOpen

        WlrLayershell.namespace: "mono-notifications"
        WlrLayershell.layer: WlrLayer.Top

        anchors {
            bottom: true
            right: true
        }

        //  Normal (with no zone of our own) means this respects any
        //  exclusive zone rather than sliding under it.
        exclusionMode: ExclusionMode.Normal
        color: "transparent"

        implicitWidth: Config.notifWidth + Config.notifMargin * 2
        implicitHeight: Math.max(1, column.implicitHeight + Config.notifMargin * 2)

        Column {
            id: column

            x: Config.notifMargin
            y: Config.notifMargin
            width: Config.notifWidth
            spacing: Config.notifSpacing

            //  Hyprland animates the layer *surface*, so its slide only
            //  ever applies to the first card: everything after it arrives
            //  inside a surface that already exists. This animates cards.
            //
            //  The surface itself is never animated. It is anchored to the
            //  bottom of the screen, so its height decides where its top
            //  edge is, and animating that means a resize and a compositor
            //  reconfigure on every frame - which is what made them dance.
            //  The surface resizes in one step; what moves is this column
            //  inside it, which costs the compositor nothing.
            //
            //  Where the cards end up:
            //
            //    screenY = screenBottom - (columnHeight + 2m) + column.y + item.y
            //
            //  Remove a card and columnHeight and item.y both drop by the
            //  same amount, so the terms cancel and the remaining cards are
            //  already in the right place. Nothing should move, which is
            //  why there is no `move` transition: adding one made the cards
            //  animate away from where they already belonged.
            //
            //  Add a card and only columnHeight changes, so everything
            //  above it jumps up by the new card's height. That one is
            //  worth smoothing: start the column lower by exactly that
            //  much and glide it back.
            property real lastHeight: 0

            onImplicitHeightChanged: {
                const delta = column.implicitHeight - column.lastHeight;
                column.lastHeight = column.implicitHeight;
                if (delta <= 0)
                    return;
                settle.stop();
                column.y = Config.notifMargin + delta;
                settle.start();
            }

            NumberAnimation {
                id: settle

                target: column
                property: "y"
                to: Config.notifMargin
                duration: Config.notifAnim
                easing.type: Easing.OutCubic
            }

            add: Transition {
                NumberAnimation {
                    property: "x"
                    from: Config.notifWidth
                    duration: Config.notifAnim
                    easing.type: Easing.OutCubic
                }

                NumberAnimation {
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: Config.notifAnim
                }
            }

            Repeater {
                model: ScriptModel {
                    values: win.isFocusedScreen && !Notifs.dnd && !Notifs.centreOpen
                        && !Notifs.panelOpen ? win.shown : []
                    objectProp: "id"
                }

                NotificationCard {}
            }
        }
    }
}
