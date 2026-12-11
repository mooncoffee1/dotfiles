import QtQuick
import qs.config

Rectangle {
    id: root
    property string label: ""
    property string detail: ""
    property bool selected: false
    //  The one row in a panel that commits something, rather than listing
    //  or toggling. Filled rather than tinted: in a monochrome shell a
    //  block of foreground is the only thing that reads as a button.
    property bool primary: false
    signal clicked()
    width: parent ? parent.width : 260
    implicitHeight: 28
    height: implicitHeight
    color: {
        if (root.primary)
            //  Disabled it is an outline, so you can see the button is
            //  there and that it is not ready for you yet.
            return root.enabled
                ? (mouse.containsMouse ? Theme.fg : Theme.fgDim)
                : "transparent";
        if (root.selected || (mouse.containsMouse && root.enabled))
            return Theme.surface;
        return "transparent";
    }
    border.width: root.selected || (root.primary && !root.enabled) ? 1 : 0
    border.color: root.primary ? Theme.border : Theme.fgDim
    MonoText {
        id: status
        anchors.right: parent.right
        anchors.rightMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        text: root.detail
        color: root.primary && root.enabled ? Theme.bg : Theme.fgDim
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
        color: {
            if (root.primary)
                return root.enabled ? Theme.bg : Theme.fgFaint;
            return root.enabled ? Theme.fg : Theme.fgFaint;
        }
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
