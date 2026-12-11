import QtQuick
import qs.config

Rectangle {
    id: root
    property string label: ""
    property string detail: ""
    property bool selected: false
    signal clicked()
    width: parent ? parent.width : 260
    implicitHeight: 28
    height: implicitHeight
    color: selected ? Theme.surface : (mouse.containsMouse && enabled ? Theme.surface : "transparent")
    border.width: selected ? 1 : 0
    border.color: Theme.fgDim
    MonoText {
        id: status
        anchors.right: parent.right
        anchors.rightMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        text: root.detail
        color: Theme.fgDim
        font.pixelSize: Config.fontSmall
    }
    MonoText {
        anchors.left: parent.left
        anchors.leftMargin: 6
        anchors.right: status.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        text: root.label
        elide: Text.ElideRight
        color: root.enabled ? Theme.fg : Theme.fgFaint
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
