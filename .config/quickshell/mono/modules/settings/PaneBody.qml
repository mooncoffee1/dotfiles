//  mono :: settings pane scaffold
//
//  A scrolling column. Panes are only instantiated while their section is
//  the open one, so the scaffold is deliberately thin.

import QtQuick
import qs.config

Flickable {
    id: root

    default property alias content: col.data

    contentWidth: width
    contentHeight: col.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    Column {
        id: col

        width: root.width
        spacing: 8
    }
}
