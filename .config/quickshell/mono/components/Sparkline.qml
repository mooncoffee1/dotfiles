//  mono :: a reading over time, in characters
//
//  Keeps the last N samples and draws them as one monospace string from
//  a ramp of characters. No canvas, no paint loop, no texture - it is a
//  Text that changes when a sample lands, which on a two-second poll is
//  thirty redraws a minute of one short string.

import QtQuick
import qs.config

Item {
    id: spark

    //  0..1
    property real value: 0
    property int samples: 32

    //  Low to high. Kept to characters a monospace face certainly has,
    //  so this does not turn into a row of boxes on a different font.
    property string ramp: "_.-=+*#"

    property color fill: Theme.fg

    property var history: []

    //  Called by whoever owns the polling, so this never samples on its
    //  own - a chart that keeps drawing behind a closed panel is exactly
    //  the kind of thing nobody notices.
    function push(v: real): void {
        const next = spark.history.slice();
        next.push(Math.max(0, Math.min(1, v)));
        while (next.length > spark.samples)
            next.shift();
        spark.history = next;
    }

    function clear(): void {
        spark.history = [];
    }

    //  Always `samples` characters wide, padded on the left with the
    //  lowest mark in the ramp. A chart that grows from nothing to full
    //  width over its first minute reads as a rendering fault; a flat
    //  baseline filling up from the right reads as a chart with no data
    //  yet, which is what it is.
    readonly property string line: {
        const n = spark.ramp.length;
        const floor = spark.ramp.charAt(0);
        let out = "";
        for (let i = 0; i < spark.samples - spark.history.length; i++)
            out += floor;
        for (let i = 0; i < spark.history.length; i++) {
            const idx = Math.min(n - 1, Math.floor(spark.history[i] * n));
            out += spark.ramp.charAt(idx);
        }
        return out;
    }

    //  Dim until there is something to show, so the baseline does not
    //  read as a reading of zero.
    readonly property bool hasData: spark.history.length > 0

    width: parent ? parent.width : 0
    implicitHeight: text.implicitHeight
    height: implicitHeight
    clip: true

    MonoText {
        id: text

        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: spark.line
        color: spark.fill
        opacity: spark.hasData ? 1 : 0.35
        font.family: Config.fontMono
        font.letterSpacing: 1
    }
}
