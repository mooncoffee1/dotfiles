//  mono :: meter
//
//  Flat 0-1 bar, centred vertically in whatever height it is given, so it
//  can sit in a Row without anchors.
//
//  The animation belongs to the VALUE, not to the width in pixels. Animating
//  the fill rectangle's width directly means every layout change animates
//  too, and the OSD window hands its contents a width of zero until its
//  surface is mapped - so each time the OSD appeared the bar swept up from
//  empty rather than moving from the level it was already showing. Going
//  through a 0-1 proportion means a width change lands instantly and only a
//  real value change moves.

import QtQuick
import qs.config

Item {
    id: root

    property real value: 0
    property int thickness: 3
    property color fillColor: Theme.fg
    property color trackColor: Theme.border

    //  False to have the bar snap. The OSD switches this off while hidden,
    //  so the first frame after it appears is simply correct instead of
    //  animating up from nothing.
    property bool animate: true

    readonly property real clamped: Math.max(0, Math.min(1, root.value))

    property real shown: root.clamped

    Behavior on shown {
        enabled: root.animate

        NumberAnimation {
            duration: Config.animNormal
            easing.type: Easing.OutQuad
        }
    }

    implicitWidth: 30
    implicitHeight: root.thickness

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: root.thickness
        color: root.trackColor
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width * root.shown
        height: root.thickness
        color: root.fillColor
    }
}
