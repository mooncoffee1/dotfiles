//  mono :: one notification popup
//
//  Counts itself down with a thin bar along the bottom. Hovering pauses the
//  countdown so you can finish reading. Critical notifications never expire.

import QtQuick
import Quickshell.Services.Notifications
import qs.config
import qs.components
import qs.services

Rectangle {
    id: root

    required property var modelData

    readonly property bool critical: (root.modelData?.urgency ?? NotificationUrgency.Normal) === NotificationUrgency.Critical
    readonly property bool paused: Config.notifPauseOnHover && hover.containsMouse
    readonly property int timeout: Config.notifTimeout

    property real elapsed: 0

    width: Config.notifWidth
    implicitHeight: body.implicitHeight + 24 + (progressTrack.visible ? 2 : 0)
    height: implicitHeight

    color: root.critical ? Theme.urgentBg : Theme.bg
    border.color: root.critical ? Theme.urgent : Theme.border
    border.width: 1


    //  Countdown. Critical notifications stay until dismissed.
    Timer {
        interval: 250
        repeat: true
        running: !root.critical && !root.paused

        onTriggered: {
            root.elapsed += 250;
            if (root.elapsed >= root.timeout)
                root.modelData?.expire();
        }
    }

    MouseArea {
        id: hover

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        onClicked: event => {
            if (event.button === Qt.RightButton)
                Notifs.dismissAll();
            else
                root.modelData?.dismiss();
        }
    }

    Column {
        id: body

        x: 12
        y: 12
        width: parent.width - 24
        spacing: 4

        MonoText {
            width: parent.width
            text: (root.modelData?.appName ?? "").toUpperCase()
            color: Theme.fgFaint
            font.pixelSize: Config.fontSmall
            font.letterSpacing: 1
            elide: Text.ElideRight
            visible: text !== ""
        }

        MonoText {
            width: parent.width
            text: root.modelData?.summary ?? ""
            color: root.critical ? Theme.urgent : Theme.fg
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            visible: text !== ""
        }

        MonoText {
            width: parent.width
            text: root.modelData?.body ?? ""
            color: Theme.fgDim
            font.pixelSize: Config.fontSmall
            wrapMode: Text.Wrap
            maximumLineCount: 4
            elide: Text.ElideRight
            textFormat: Text.StyledText
            visible: text !== ""
        }

    }

    //  Time remaining.
    Item {
        id: progressTrack

        anchors.bottom: parent.bottom
        anchors.bottomMargin: 1
        x: 1
        width: parent.width - 2
        height: 2
        visible: Config.notifShowProgress && !root.critical

        Rectangle {
            width: parent.width * Math.max(0, 1 - root.elapsed / root.timeout)
            height: parent.height
            color: root.paused ? Theme.fgDim : Theme.fgFaint
        }
    }
}
