// mono :: shared launcher-style row
import QtQuick
import qs.config

Rectangle {
    id: root
    property bool selected: false
    property bool hovered: false
    property bool available: true
    property bool terminal: false
    readonly property int contentInset: root.terminal ? Config.focusInset : Config.rowInset

    MonoText {
        x: 13
        anchors.verticalCenter: parent.verticalCenter
        visible: root.terminal && root.selected && root.available
        text: Config.markFocus
        color: root.ink
        font.family: Config.fontMono
        font.letterSpacing: 0
        font.pixelSize: Config.fontSmall
    }
    readonly property color ink: root.selected && root.available ? Theme.bg : root.available ? Theme.fg : Theme.fgFaint
    readonly property color mutedInk: root.selected && root.available ? Theme.bg : Theme.fgDim
    readonly property color detailInk: root.selected && root.available ? Theme.bg : Theme.fgFaint
    implicitHeight: Config.launcherRowHeight
    height: implicitHeight
    radius: 0
    color: root.selected && root.available ? Theme.fg : root.hovered && root.available ? Theme.surface : "transparent"
}
