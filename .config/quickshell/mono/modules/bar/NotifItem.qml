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

    //  [-] quiet, [!] one waiting, [3] three waiting, [!+] something
    //  critical, [x] do not disturb.
    //
    //  Monospace: in Inter a bracket, a bang and a digit are all different
    //  widths, so the item would change size every time a notification
    //  arrived and shove the rest of the bar sideways.
    MonoText {
        text: {
            if (Notifs.dnd)
                return "[x]";
            if (Notifs.hasUrgent)
                return "[!+]";
            if (Notifs.unread > 1)
                return "[" + Notifs.unread + "]";
            if (Notifs.unread === 1)
                return "[!]";
            return "[-]";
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
