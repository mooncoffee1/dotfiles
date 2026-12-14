//  mono :: segment meter
//
//  [==========------------] with a reading in front of it, filling the
//  width it is given.
//
//  Not to be confused with Meter, which is the OSD's graphical fill bar.
//  This one is made of characters and lives in the hover popups.
//
//  The segment count is measured, not fixed: ask the monospace face how
//  wide one character is, take off the reading and the gap, divide what
//  is left, and keep two back for the brackets. So it reaches both edges
//  whatever the font, the size or the popup width happen to be.
//
//  Clipped on purpose. Qt rounds each Text to whole pixels, so several in
//  a row can land a pixel or two over. Unclipped, that would widen the
//  popup, which would widen the meter, which would widen the popup.

import QtQuick
import qs.config

Item {
    id: root

    //  0..1, clamped. A caller that divides by zero cannot overrun this.
    property real value: 0

    //  The reading on the left. "" gives the bar the whole width.
    property string label: ""

    //  The widest the reading can ever be. The label is held at this
    //  width so the bar starts in the same place at "9%" and "100%" -
    //  left to size itself it would gain and lose a segment as digits
    //  come and go, and the brackets would drift while you watched.
    property string widest: "100%"

    property color fill: Theme.fg
    property color track: Theme.fgFaint
    property color ink: Theme.fg
    property color brackets: Theme.fgFaint
    property int gap: Config.spaceNormal

    //  Covers the frame or two before the fonts have loaded and
    //  advanceWidth is still 0.
    property int fallbackSegments: 28

    //  Off by default, and deliberately. A meter you are dragging has to
    //  track the pointer exactly - animating the volume would put the
    //  bar behind your own hand. A meter fed by a two-second poll is the
    //  opposite case: without this the cpu reading jumps in steps and
    //  reads as a glitch rather than as a measurement.
    property bool animate: false

    Behavior on value {
        enabled: root.animate

        NumberAnimation {
            duration: 420
            easing.type: Easing.OutCubic
        }
    }

    width: parent ? parent.width : Config.popupWidth
    implicitHeight: line.implicitHeight
    height: implicitHeight
    clip: true

    readonly property real ratio: Math.max(0, Math.min(1, root.value))

    readonly property int labelWidth: root.label === ""
        ? 0
        : Math.ceil(widestText.advanceWidth)

    readonly property int segments: {
        if (cell.advanceWidth <= 0)
            return Math.max(1, root.fallbackSegments);
        const avail = root.width - root.labelWidth - (root.label === "" ? 0 : root.gap);
        return Math.max(1, Math.floor(avail / cell.advanceWidth) - 2);
    }

    //  Anything above zero gets at least one segment, so a quiet-but-not-
    //  silent reading never looks like nothing at all.
    //  Where the bar itself starts and how wide it is. The label is held
    //  at a fixed width and the brackets are one character each, so this
    //  is arithmetic rather than measurement - but it has to live here,
    //  because only this file knows what those widths are.
    readonly property real barX: root.label === "" ? 0 : root.labelWidth + root.gap

    //  The value a click at `x` is asking for. The opening bracket is
    //  skipped: clicking it means zero, not "one segment in".
    function valueAt(x: real): real {
        if (cell.advanceWidth <= 0)
            return root.ratio;
        const inner = root.barX + cell.advanceWidth;
        const span = root.segments * cell.advanceWidth;
        if (span <= 0)
            return root.ratio;
        return Math.max(0, Math.min(1, (x - inner) / span));
    }

    readonly property int filled: {
        if (root.ratio <= 0)
            return 0;
        const whole = Math.floor(root.ratio * root.segments);
        return Math.max(1, Math.min(root.segments, whole));
    }

    TextMetrics {
        id: cell
        font.family: Config.fontMono
        font.pixelSize: Config.fontSize
        font.weight: Config.fontWeight
        font.letterSpacing: 0
        text: "="
    }

    TextMetrics {
        id: widestText
        font.family: Config.fontFamily
        font.pixelSize: Config.fontSize
        font.weight: Config.fontWeight
        font.letterSpacing: Config.fontSpacing
        text: root.widest
    }

    Row {
        id: line
        spacing: root.label === "" ? 0 : root.gap

        MonoText {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.label !== ""
            width: root.labelWidth
            text: root.label
            horizontalAlignment: Text.AlignRight
            color: root.ink
        }

        //  The two fonts have different line heights and a Row top-aligns,
        //  so both are centred in it.
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            MonoText {
                text: "["
                color: root.brackets
                font.family: Config.fontMono
                font.letterSpacing: 0
            }

            MonoText {
                text: Config.meterFull.repeat(root.filled)
                color: root.fill
                font.family: Config.fontMono
                font.letterSpacing: 0
            }

            MonoText {
                text: Config.meterEmpty.repeat(root.segments - root.filled)
                color: root.track
                font.family: Config.fontMono
                font.letterSpacing: 0
            }

            MonoText {
                text: "]"
                color: root.brackets
                font.family: Config.fontMono
                font.letterSpacing: 0
            }
        }
    }
}
