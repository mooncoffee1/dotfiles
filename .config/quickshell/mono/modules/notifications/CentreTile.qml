// mono :: quick setting row; state is not focus.
import QtQuick
import qs.config
import qs.components

MonoListRow {
    id: tile
    property string caption: ""
    property string state_: ""
    property string hint: ""
    property string symbol: ""
    property bool on: false
    property bool warn: false
    property bool keyboardSelected: false
    property bool pointerSelectionAllowed: true
    property color tone: Theme.fg
    signal clicked
    signal rightClicked
    selected: tile.keyboardSelected
    hovered: tile.pointerSelectionAllowed && press.containsMouse && !details.hovered
    height: Config.launcherRowHeight
    MonoText {
        id: icon
        x: 8; width: 40
        anchors.verticalCenter: parent.verticalCenter
        font.family: Config.fontMono; font.letterSpacing: 0
        text: tile.symbol !== "" ? tile.symbol : tile.warn ? Config.markWarn : tile.on ? Config.markEnabled : Config.markDisabled
        color: tile.on || tile.warn ? tile.ink : tile.detailInk
    }
    MonoText {
        id: label
        anchors.left: icon.right; anchors.verticalCenter: parent.verticalCenter
        text: tile.caption; color: tile.ink
    }
    MonoText {
        anchors.left: label.right; anchors.leftMargin: 10
        anchors.right: details.left; anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: Text.AlignRight; elide: Text.ElideRight
        text: tile.on || tile.warn ? tile.state_ : "off"
        color: tile.mutedInk; font.pixelSize: Config.fontSmall
    }
    MouseArea {
        id: press
        anchors.fill: parent; hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => { if (mouse.button === Qt.RightButton) tile.rightClicked(); else tile.clicked(); }
    }
    Action {
        id: details
        anchors.right: parent.right; anchors.rightMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        label: ">"; onActivated: tile.rightClicked()
        // Inverted row has its own foreground; do not paint dark-on-dark.
        parentInverted: tile.selected
    }
}
