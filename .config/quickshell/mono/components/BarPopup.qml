//  mono :: bar popup
//
//  Hangs under (or over) a bar item and shows whatever you put inside it.
//  Used for the calendar, the battery detail and the workspace preview.
//
//      BarItem {
//          id: item
//          BarPopup { anchorItem: item; shown: item.hovered; Column { ... } }
//      }

import QtQuick
import Quickshell
import qs.config

PopupWindow {
    id: root

    required property Item anchorItem
    property bool shown: false
    property int padding: Config.popupPadding

    default property alias content: inner.data

    anchor.item: root.anchorItem
    //  Anchor to the bottom edge of the item and grow downwards, or the
    //  other way round when the bar is at the bottom of the screen.
    anchor.edges: Config.barTop ? Edges.Bottom : Edges.Top
    anchor.gravity: Config.barTop ? Edges.Bottom : Edges.Top

    visible: root.shown && Config.barPopups
    color: "transparent"

    implicitWidth: inner.implicitWidth + root.padding * 2 + 2
    implicitHeight: inner.implicitHeight + root.padding * 2 + 2

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        border.width: 1
        border.color: Theme.border

        Item {
            id: inner

            x: root.padding + 1
            y: root.padding + 1
            implicitWidth: childrenRect.width
            implicitHeight: childrenRect.height
            width: implicitWidth
            height: implicitHeight
        }
    }
}
