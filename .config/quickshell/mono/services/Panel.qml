pragma Singleton

//  mono :: a way to ask for the settings panel
//
//  The bar items are several components deep inside Bars, and the panel
//  is a sibling of Bars in shell.qml. Passing a reference down through
//  Bars and Bar to every item that might want it is a property on three
//  files for something that is one verb.
//
//  shell.qml connects this to the panel. Nothing here knows the panel
//  exists, which is the point: the bar asks, the shell decides.

import QtQuick
import Quickshell

Singleton {
    id: root

    signal requested(string page)
    signal notificationsRequested

    function show(page: string): void {
        root.requested(page);
    }

    //  The notification centre shares the right edge with the settings
    //  panel, so it goes through the same place - otherwise opening it
    //  from the bar would leave settings underneath it.
    function showNotifications(): void {
        root.notificationsRequested();
    }
}
