//  mono :: notification popups
//
//  Stacked under the bar on whichever screen has focus. Click a card to
//  dismiss it, right click to clear all. Critical notifications do not
//  time out.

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

        //  Newest first, capped so a burst can't fill the screen.
        readonly property var shown: (Notifs.list?.values ?? []).slice(-Config.notifMaxVisible).reverse()

        visible: win.shown.length > 0 && win.isFocusedScreen && !Notifs.dnd

        WlrLayershell.namespace: "mono-notifications"
        WlrLayershell.layer: WlrLayer.Top

        anchors {
            top: true
            right: true
        }

        //  Normal (with no zone of our own) means this sits below the
            //  bar instead of under it.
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
