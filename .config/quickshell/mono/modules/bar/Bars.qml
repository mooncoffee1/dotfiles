//  mono :: one bar per screen
//
//  Variants creates a Bar for every screen and keeps the set in sync when
//  monitors come and go.

import Quickshell

Variants {
    id: bars

    //  The notification centre, so the bar's indicator can open it.
    property var centre: null
    property var settings: null

    model: Quickshell.screens

    Bar {
        centre: bars.centre
        settings: bars.settings
    }
}
