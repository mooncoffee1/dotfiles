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
        readonly property var shown: (Notifs.list?.values ?? []).slice(-Config.notifMaxVisible)

        visible: win.shown.length > 0 && win.isFocusedScreen && !Notifs.dnd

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

        //  The surface has to shrink on exactly the same curve as the cards
        //  move, or the two fight.
        //
        //  This window is anchored to the bottom, so its height is what
        //  decides where its top edge is. Remove a card from the top of the
        //  stack and the column height drops instantly, which yanks the top
        //  edge down in one frame - while the cards inside are still sliding
        //  to their new positions over 180ms. The card nearest the bottom
        //  ends up being redrawn at a position the surface no longer has
        //  room for, which is the morphing you saw.
        //
        //  Same duration, same easing: the card's upward slide and the
        //  surface's shrink cancel exactly, so the remaining cards hold
        //  still on screen and only the gap closes.
        Behavior on implicitHeight {
            NumberAnimation {
                duration: Config.notifAnim
                easing.type: Easing.OutCubic
            }
        }

        Column {
            id: column

            x: Config.notifMargin
            y: Config.notifMargin
            width: Config.notifWidth
            spacing: Config.notifSpacing

            //  Hyprland animates the layer *surface*, so its slide only
            //  ever applies to the first card: everything after it arrives
            //  inside a surface that already exists, and the compositor has
            //  nothing left to animate. These do the cards themselves.
            //
            //  `add` is the slide in. `move` is the one that was missing -
            //  it carries the cards that are already up as the stack grows
            //  and shrinks, including when one is dismissed and the rest
            //  close the gap. Without it they jump.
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

            move: Transition {
                NumberAnimation {
                    properties: "y"
                    duration: Config.notifAnim
                    easing.type: Easing.OutCubic
                }
            }

            Repeater {
                model: ScriptModel {
                    values: win.isFocusedScreen && !Notifs.dnd ? win.shown : []
                    objectProp: "id"
                }

                NotificationCard {}
            }
        }
    }
}
