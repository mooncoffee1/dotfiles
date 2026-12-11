//  mono :: notification indicator
//
//  Click opens the notification centre, right click toggles Do Not Disturb.
//  Shows the number of notifications you have not looked at yet.

import qs.config
import qs.components
import qs.services

BarItem {
    id: root

    //  Set by the bar so the item can open the centre.
    property var centre: null

    active: Notifs.dnd

    onClicked: {
        if (root.centre)
            root.centre.toggle();
    }

    onRightClicked: Notifs.toggleDnd()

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
}
