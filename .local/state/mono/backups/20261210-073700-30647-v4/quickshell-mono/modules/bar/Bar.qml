//  mono :: the bar
//
//  Left:   workspaces, active window title
//  Centre: clock
//  Right:  tray, mic, volume, brightness, battery

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.components
import qs.services

PanelWindow {
    id: root

    //  Set by Variants, one instance per screen.
    required property var modelData
    //  Notification centre, opened by the indicator on the right.
    property var centre: null
    screen: root.modelData

    WlrLayershell.namespace: "mono-bar"
    WlrLayershell.layer: WlrLayer.Top

    anchors {
        top: Config.barTop
        bottom: !Config.barTop
        left: true
        right: true
    }

    implicitHeight: Config.barHeight
    color: Theme.bg

    IdleInhibitor {
        window: root
        enabled: Caffeine.active
    }

    //  Hairline on the inner edge of the bar.
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: Config.barTop ? undefined : parent.top
        anchors.bottom: Config.barTop ? parent.bottom : undefined
        height: 1
        color: Theme.border
        visible: Config.barSeparator
    }

    Row {
        id: leftSection

        anchors.left: parent.left
        anchors.leftMargin: Config.barPadding - 4
        anchors.top: parent.top
        height: Config.barHeight
        spacing: 4

        Workspaces {
            id: workspaceGroup
            screenName: root.modelData?.name ?? ""
        }

        Separator {
            visible: Config.barShowTitle && windowTitle.visible
        }

        WindowTitle {
            id: windowTitle

            titleLimit: Math.max(0, centreSection.x - leftSection.x - workspaceGroup.width - 28)
            visible: Config.barShowTitle && windowTitle.title !== "" && titleLimit > 20
        }
    }

    Row {
        id: centreSection

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        height: Config.barHeight

        ClockItem {}
    }

    Row {
        id: rightSection

        anchors.right: parent.right
        anchors.rightMargin: Config.barPadding - 4
        anchors.top: parent.top
        height: Config.barHeight
        spacing: 2

        TrayGroup {
            id: tray

            barWindow: root
        }

        Separator {
            visible: tray.visible
        }

        ConnectItem { visible: Config.kdeConnectShortcut }

        NotifItem {
            centre: root.centre
        }

        CaffeineItem {}

        MicItem {}

        VolumeItem {}

        RefreshRateItem {}

        BrightnessItem {}

        ConnectivityItem {}

        ProfileItem {}

        BatteryItem {}
    }
}
