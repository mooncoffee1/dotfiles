//  mono :: control centre, one arrived notification
//
//  A click - either button - drops the row. Nothing here runs the
//  notification's own action: reaching for a card to clear it and
//  getting a browser window instead is a worse trade than losing a
//  shortcut you never asked for.

import QtQuick
import Quickshell.Services.Notifications
import qs.config
import qs.components
import qs.services

Item {
    id: entry

    required property var modelData

    readonly property bool critical: (entry.modelData?.urgency ?? NotificationUrgency.Normal)
        === NotificationUrgency.Critical
    width: parent ? parent.width : 0
    height: body.implicitHeight + 18

    Rectangle {
        anchors.fill: parent
        color: press.containsMouse ? Theme.surface : "transparent"
    }

    Column {
        id: body

        y: 8
        width: parent.width
        spacing: 2

        Item {
            width: parent.width
            height: appLabel.implicitHeight

            MonoText {
                id: appLabel

                width: parent.width - 60
                elide: Text.ElideRight
                text: (entry.critical ? "[!] " : "") + (entry.modelData?.appName ?? "").toLowerCase()
                color: entry.critical ? Theme.urgent : Theme.fgFaint
                font.pixelSize: Config.fontSmall
                font.letterSpacing: 1
            }

            MonoText {
                anchors.right: parent.right
                text: Qt.formatDateTime(new Date(entry.modelData?.time ?? 0), "HH:mm")
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }

        MonoText {
            width: parent.width
            text: entry.modelData?.summary ?? ""
            color: Theme.fg
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            visible: text !== ""
        }

        MonoText {
            width: parent.width
            text: entry.modelData?.body ?? ""
            color: Theme.fgDim
            font.pixelSize: Config.fontSmall
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            textFormat: Text.StyledText
            visible: text !== ""
        }
    }

    MonoDivider {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: Theme.border
    }

    MouseArea {
        id: press

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor

        onClicked: {
            Notifs.forget(entry.modelData?.key);
        }
    }
}
