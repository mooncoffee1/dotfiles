//  mono :: notification indicator
//
//  Click opens the notification centre, right click toggles Do Not Disturb.
//  Shows the number of notifications you have not looked at yet.

import QtQuick
import qs.config
import qs.components
import qs.services

BarItem {
    id: root

    //  Set by the bar so the item can open the centre.
    property var centre: null

    active: Notifs.dnd

    //  Through Panel rather than straight at the centre: the settings
    //  panel shares the right edge, and opening this one has to close
    //  that one or they stack.
    onClicked: Panel.showNotifications()

    onRightClicked: Panel.show("notifications")

    //  Do not disturb moved off right click with everything else.
    onMiddleClicked: Notifs.toggleDnd()

    //  [--] quiet, [*1] [*2] [*3] one two three waiting, [!!] something
    //  critical, [zz] do not disturb. Four characters whatever the state,
    //  so the item holds its width and nothing either side of it moves
    //  when a notification lands.
    //
    //  Urgent stays ahead of the count because hasUrgent outlives unread -
    //  opening the centre zeroes unread, but a critical notice does not
    //  time out and is still sitting there, so testing the count first
    //  would quietly hide it behind [--].
    //
    //  Monospace: in Inter a bracket, a bang and a digit are all different
    //  widths, so the item would change size every time a notification
    //  arrived and shove the rest of the bar sideways.
    MonoText {
        text: {
            if (Notifs.dnd)
                return "[zz]";
            if (Notifs.hasUrgent)
                return "[!!]";
            if (Notifs.unread > 0)
                return "[*" + Notifs.unread + "]";
            return "[--]";
        }
        color: {
            if (root.active)
                return Theme.bg;
            if (Notifs.hasUrgent)
                return Theme.urgent;
            if (Notifs.unread > 0)
                return Theme.fg;
            return Theme.fgFaint;
        }
        font.family: Config.fontMono
        font.letterSpacing: 0
    }

    BarPopup {
        anchorItem: root
        shown: root.hoveredLong

        Column {
            spacing: 5

            MonoText {
                text: "notifications"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                font.letterSpacing: 1
            }

            MonoText {
                text: {
                    if (Notifs.unread === 0)
                        return "nothing waiting";
                    return Notifs.unread + " waiting";
                }
                color: Theme.fg
            }

            MonoText {
                text: "something critical is still on screen"
                color: Theme.urgent
                font.pixelSize: Config.fontSmall
                visible: Notifs.hasUrgent
            }

            MonoText {
                text: "do not disturb is on"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                visible: Notifs.dnd
            }

            MonoText {
                text: Notifs.history.length + " in history"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
                visible: Notifs.hasHistory
            }

            MonoText {
                text: "click the centre  ·  right settings  ·  middle dnd"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }
    }
}
