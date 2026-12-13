//  mono :: control centre, the artwork square
//
//  A monochrome text shell has nowhere to put album art, so the square
//  beside the track gets a beamed pair of notes drawn in text. It is
//  symmetric and sits with equal padding on both sides, which a single
//  note never manages.
//
//  While something is playing the pair floats up and down a row. The
//  timer runs only while `running` is true, and the centre ties that to
//  being open AND playing, so a closed panel costs nothing: no timer, no
//  wakeups, no frames drawn for a window nobody can see. Paused, it
//  settles in the middle and dims.

import QtQuick
import qs.config
import qs.components

Rectangle {
    id: root

    property bool running: false

    //  Five rows of art floating inside seven, so there is a row of
    //  travel above and below the resting position.
    readonly property var note: [
        "  ______  ",
        " |      | ",
        " |      | ",
        " |      | ",
        "(o)    (o)"
    ]
    readonly property int rows: 7
    readonly property string blank: "          "

    property real phase: 0
    property var lines: []

    implicitWidth: art.implicitWidth + 20
    implicitHeight: art.implicitHeight + 16
    color: "transparent"
    border.width: 1
    border.color: Theme.border

    function step(): void {
        const drift = root.running ? Math.round(1 + Math.sin(root.phase)) : 1;
        const out = [];
        for (let r = 0; r < root.rows; r++) {
            const i = r - drift;
            out.push(i >= 0 && i < root.note.length ? root.note[i] : root.blank);
        }
        root.lines = out;
    }

    onRunningChanged: root.step()
    Component.onCompleted: root.step()

    Column {
        id: art

        anchors.centerIn: parent
        spacing: 1

        Repeater {
            model: root.rows

            MonoText {
                required property int index

                text: root.lines[index] ?? root.blank
                color: root.running ? Theme.fg : Theme.fgDim
                font.family: Config.fontMono
                font.pixelSize: Config.fontSmall
                font.letterSpacing: 0
            }
        }
    }

    Timer {
        running: root.running
        interval: 160
        repeat: true

        onTriggered: {
            root.phase += 0.25;
            root.step();
        }
    }
}
