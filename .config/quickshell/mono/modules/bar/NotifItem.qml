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
    //  A fixed centred box, not the mono font: in Inter a bracket, a bang
    //  and a digit are all different widths, so the item would change size
    //  every time a notification arrived and shove the rest of the bar
    //  sideways. The box holds it still instead, and keeps the glyph on the
    //  same baseline as its neighbours - a different font family here would
    //  not be, because the Row that lays the bar out top-aligns children.
    //
    //  Math.max rather than a hard width so a three-digit count cannot
    //  clip; it grows, which only happens once and well past caring.
    MonoText {
        width: Math.max(26, implicitWidth)
        horizontalAlignment: Text.AlignHCenter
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
        //  Zeroed because Qt puts letter spacing after the last character
        //  too, which would shift the glyph off the centre of its box.
        font.letterSpacing: 0
    }
}
