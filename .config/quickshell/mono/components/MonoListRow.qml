// mono :: shared launcher-style row
import QtQuick
import qs.config

Rectangle {
    id: root
    property bool selected: false
    property bool hovered: false
    readonly property color ink: root.selected ? Theme.bg : Theme.fg
    readonly property color mutedInk: root.selected ? Theme.bg : Theme.fgDim
    readonly property color detailInk: root.selected ? Theme.bg : Theme.fgFaint
    implicitHeight: Config.launcherRowHeight
    height: implicitHeight
    radius: 0
    color: root.selected ? Theme.fg : root.hovered ? Theme.surface : "transparent"
}
