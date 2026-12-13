//  mono :: the settings edge
//
//  A sliver at the far right of the bar, past the battery, the way the
//  show-desktop strip sits past the clock on Windows. Nothing is drawn
//  in it until you touch it - the bar is already a dense row of readings
//  and a twelfth label would be one too many.
//
//  Full bar height on purpose: the top right corner of the screen is a
//  place you can throw the pointer at without aiming, and losing that
//  would make this harder to hit than the keybind it exists beside.

import QtQuick
import qs.config
import qs.components
import qs.services

Rectangle {
    id: root

    //  Set by the bar so the sliver can open the panel.
    property var settings: null

    readonly property bool open: root.settings?.isOpen ?? false

    implicitWidth: Config.barPeekWidth
    implicitHeight: Config.barHeight

    //  Lit while the panel is up, so the sliver reads as the thing
    //  holding it open rather than as a rendering artefact.
    color: root.open ? Theme.fg
        : (mouse.containsMouse ? Theme.surface : "transparent")

    Behavior on color {
        ColorAnimation {
            duration: Config.animFast
        }
    }

    //  A hairline, only once you are on it or it is open. Recording is
    //  the one thing worth interrupting that for.
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        anchors.horizontalCenter: parent.horizontalCenter
        width: 1
        height: Config.barHeight - 10
        visible: mouse.containsMouse || root.open || Recorder.recording
        color: Recorder.recording ? Theme.urgent
            : root.open ? Theme.bg : Theme.fgFaint
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        onClicked: mouse => {
            if (!root.settings)
                return;
            if (mouse.button === Qt.RightButton) {
                root.settings.page = "system";
                root.settings.open();
                return;
            }
            root.settings.toggle();
        }
    }
}
