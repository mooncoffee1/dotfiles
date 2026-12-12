// Click-open popup. Unlike the existing hover tooltips, it accepts input.
import QtQuick
import Quickshell
import qs.config

PopupWindow {
    id: root
    required property Item anchorItem
    property int panelWidth: 260
    //  Shown at the top of the panel. Empty leaves the row out entirely.
    property string title: ""
    default property alias content: column.data
    anchor.item: anchorItem
    anchor.edges: Config.barTop ? Edges.Bottom : Edges.Top
    anchor.gravity: Config.barTop ? Edges.Bottom : Edges.Top
    grabFocus: true
    visible: false
    color: "transparent"
    implicitWidth: panelWidth + 2 * Config.popupPadding + 2
    implicitHeight: outer.implicitHeight + 2 * Config.popupPadding + 2

    function toggle(): void { root.visible = !root.visible; }
    function close(): void { root.visible = false; }
    //  Anything in a panel that acts on the outside world can cost this
    //  window its keyboard focus, and grabFocus closes on focus loss.
    //  Controls call this after acting so a press does not dismiss it.
    function refocus(): void {
        Qt.callLater(() => { if (root.visible) keyScope.forceActiveFocus(); });
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        border.color: Theme.border
        border.width: 1
        FocusScope {
            id: keyScope
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: root.close()
            Column {
                id: outer

                x: Config.popupPadding + 1
                y: Config.popupPadding + 1
                width: root.panelWidth
                spacing: 6

                MonoText {
                    visible: root.title !== ""
                    text: root.title
                    color: Theme.fgDim
                    font.pixelSize: Config.fontSmall
                    font.letterSpacing: 1
                }

                Column {
                    id: column

                    width: parent.width
                    spacing: 6
                }
            }
        }
    }
    onVisibleChanged: if (visible) Qt.callLater(() => { if (root.visible) keyScope.forceActiveFocus(); })
}
