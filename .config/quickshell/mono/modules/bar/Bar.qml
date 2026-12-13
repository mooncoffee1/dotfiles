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
    property var settings: null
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
        //  Two eliding strings sit in this row now, so they need more air
        //  between them than the status cluster does.
        spacing: Config.barLeftSpacing

        Workspaces {
            id: workspaceGroup
            screenName: root.modelData?.name ?? ""
        }

        Separator {
            visible: Config.barShowTitle && windowTitle.visible
        }

        WindowTitle {
            id: windowTitle

            //  The media item and the animation marker take their share of
            //  the left section first, so the title gives way to them rather
            //  than the other way round. Either can appear while the title
            //  is already long, so both are subtracted here.
            titleLimit: Math.max(0, centreSection.x - leftSection.x - workspaceGroup.width - 28
                                    - (media.visible ? media.width + 12 : 0)
                                    - (anim.visible ? anim.width + 12 : 0))
            visible: Config.barShowTitle && windowTitle.label !== "" && titleLimit > 20
        }

        Separator {
            visible: media.visible
        }

        MediaItem {
            id: media
        }

        Separator {
            visible: anim.visible
        }

        AnimItem {
            id: anim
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
        //  No margin: the sliver at the end of this row has to reach the
        //  screen edge, or throwing the pointer into the corner misses it.
        anchors.rightMargin: 0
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

        BrightnessItem {}

        ConnectivityItem {}

        ProfileItem {}

        BatteryItem {}

        SettingsPeek {
            settings: root.settings
        }
    }
}
