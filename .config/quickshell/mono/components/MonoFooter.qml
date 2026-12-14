// mono :: shared keyboard hint strip
import QtQuick
import qs.config

Item {
    id: root
    property string hints: ""
    implicitHeight: Config.footerHeight
    height: implicitHeight
    MonoDivider { width: parent.width }
    MonoText {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Config.rowInset
        anchors.verticalCenter: parent.verticalCenter
        text: root.hints
        color: Theme.fgDim
        font.pixelSize: Config.fontSmall
        font.family: Config.fontMono
        font.letterSpacing: 0
        elide: Text.ElideRight
    }
}
