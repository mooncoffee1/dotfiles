// mono :: launcher-style page header
import QtQuick
import qs.config

Item {
    id: root
    property string title: ""
    property string detail: ""
    property bool backVisible: true
    signal back
    implicitHeight: Config.headerHeight
    height: implicitHeight
    MonoText {
        id: label
        x: 14
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, Math.max(0, status.x - x - 10))
        text: root.title
        color: Theme.fgDim
        elide: Text.ElideRight
    }
    MonoText {
        id: status
        anchors.right: backButton.visible ? backButton.left : parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, Math.max(0, root.width * 0.52))
        text: root.detail
        color: Theme.fgFaint
        font.pixelSize: Config.fontSmall
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideRight
    }
    Action {
        id: backButton
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        visible: root.backVisible
        label: "<"
        onActivated: root.back()
    }
}
