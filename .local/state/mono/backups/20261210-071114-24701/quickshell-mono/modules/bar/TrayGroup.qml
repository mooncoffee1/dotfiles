//  mono :: system tray
//
//  Left click activates, middle click is the secondary action, right click
//  opens the app's own menu.

import QtQuick
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.config
import qs.components

Row {
    id: root

    //  The bar window, needed as the anchor for tray menus.
    required property var barWindow

    height: Config.barHeight
    spacing: 2
    visible: (SystemTray.items?.values?.length ?? 0) > 0

    Repeater {
        model: SystemTray.items

        BarItem {
            id: item

            required property var modelData

            padding: Config.trayPadding

            //  Left click opens the app's own menu, which is what you
            //  usually want from a tray icon. Right click activates it.
            onClicked: {
                if (item.modelData.hasMenu)
                    item.showMenu(item.width / 2, Config.barHeight);
                else
                    item.modelData.activate();
            }

            onMiddleClicked: item.modelData.secondaryActivate()

            onRightClicked: {
                if (item.modelData.onlyMenu)
                    item.showMenu(item.width / 2, Config.barHeight);
                else
                    item.modelData.activate();
            }

            onScrolled: delta => item.modelData.scroll(delta > 0 ? -1 : 1, false)

            function showMenu(x: real, y: real): void {
                if (!item.modelData.hasMenu)
                    return;
                const p = item.mapToItem(null, x, y);
                item.modelData.display(root.barWindow, Math.round(p.x), Math.round(p.y));
            }

            IconImage {
                source: item.modelData?.icon ?? ""
                implicitSize: Config.trayIconSize
                width: Config.trayIconSize
                height: Config.trayIconSize
                asynchronous: true
            }
        }
    }
}
