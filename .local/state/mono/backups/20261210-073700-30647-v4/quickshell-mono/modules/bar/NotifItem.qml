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

    MonoText {
        text: {
            if (Notifs.dnd)
                return "DND";
            if (Notifs.unread > 0)
                return "*/ " + Notifs.unread;
            return "*/";
        }
        color: {
            if (root.active)
                return Theme.bg;
            if (Notifs.unread > 0)
                return Theme.fg;
            return Theme.fgFaint;
        }
    }
}
