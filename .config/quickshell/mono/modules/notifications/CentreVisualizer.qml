//  mono :: control centre, the artwork square
//
//  A monochrome text shell has nowhere to put album art, so the square
//  beside the track gets something of its own: columns that move while
//  the music plays.
//
//  It is not listening to the audio. Nothing in this shell taps the
//  stream and a real spectrum would mean decoding one, so each column is
//  two sine waves at frequencies that do not divide evenly - near enough
//  to motion, and it never settles into a loop you can see.
//
//  The timer runs only while `running` is true. The centre ties that to
//  being open AND something playing, so a closed panel costs nothing:
//  no timer, no wakeups, no frames drawn for a window nobody can see.

import QtQuick
import qs.config
import qs.components

Rectangle {
    id: root

    property bool running: false

    readonly property int columns: 5
    readonly property int rows: 5

    property real phase: 0
    property var lines: []

    implicitWidth: art.implicitWidth + 20
    implicitHeight: art.implicitHeight + 16
    color: "transparent"
    border.width: 1
    border.color: Theme.border

    //  One frame: a height per column, then the rows drawn top-down. A
    //  column of height h fills the bottom h rows, so a row is lit when
    //  the height reaches that far up.
    function step(): void {
        const heights = [];
        for (let i = 0; i < root.columns; i++) {
            const a = Math.sin(root.phase * 0.9 + i * 1.1);
            const b = Math.sin(root.phase * 1.7 + i * 2.3);
            const v = (a * 0.6 + b * 0.4 + 1) / 2;
            heights.push(Math.max(1, Math.min(root.rows, Math.round(v * root.rows))));
        }

        const out = [];
        for (let r = 0; r < root.rows; r++) {
            const cells = [];
            for (let i = 0; i < root.columns; i++)
                cells.push(heights[i] >= root.rows - r ? "##" : "  ");
            out.push(cells.join(" "));
        }
        root.lines = out;
    }

    Component.onCompleted: root.step()

    Column {
        id: art

        anchors.centerIn: parent
        spacing: 1

        Repeater {
            model: root.rows

            MonoText {
                required property int index

                text: root.lines[index] ?? ""

                //  The bottom of a column is where it is loudest, so the
                //  lower rows carry the green the card already uses for
                //  "playing". Enough to lift it off the black, not
                //  enough to stop being a monochrome shell.
                color: !root.running ? Theme.fgDim
                    : index >= root.rows - 2 ? Theme.good : Theme.fg
                font.family: Config.fontMono
                font.pixelSize: Config.fontSmall
                font.letterSpacing: 0
            }
        }
    }

    Timer {
        running: root.running
        interval: 90
        repeat: true

        onTriggered: {
            root.phase += 0.12;
            root.step();
        }
    }
}
