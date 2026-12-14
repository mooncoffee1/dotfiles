// mono :: shared launcher-style row
import QtQuick
import qs.config

Rectangle {
    id: root
    property bool selected: false
    property bool hovered: false
    property bool terminal: false
    readonly property int contentInset: root.terminal ? 30 : 14

    MonoText {
        x: 13
        anchors.verticalCenter: parent.verticalCenter
        visible: root.terminal && root.selected
        text: ">"
        color: root.ink
        font.family: Config.fontMono
        font.letterSpacing: 0
        font.pixelSize: Config.fontSmall
    }
    readonly property color ink: root.selected ? Theme.bg : Theme.fg
    readonly property color mutedInk: root.selected ? Theme.bg : Theme.fgDim
    readonly property color detailInk: root.selected ? Theme.bg : Theme.fgFaint
    implicitHeight: Config.launcherRowHeight
    height: implicitHeight
    radius: 0
    color: root.selected ? Theme.fg : root.hovered ? Theme.surface : "transparent"
}
