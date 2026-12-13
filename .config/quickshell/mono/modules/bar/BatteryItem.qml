//  mono :: battery
//
//  "BAT 87" normally, "BAT +87" while charging. That is all this slot ever
//  shows: it is the last item in a right-anchored row, so anything that
//  changed its width would shift every other item in the bar.
//
//  The reading and nothing else. The power profile and the idle inhibitor
//  have modules of their own now, so this one has no clicks at all - hover
//  it for the detail.

import QtQuick
import qs.config
import qs.components
import qs.services
import Quickshell

BarItem {
    id: root

    //  The profile has a module of its own again, so this slot is back to
    //  meaning exactly one thing: a battery that exists.
    visible: Battery.available
    active: Battery.critical

    //  Green when comfortable, red when it is not. The only place in the
    //  shell that uses colour, and it can be turned off in Config.
    readonly property color levelColor: {
        if (!Config.batteryColorCoded)
            return Theme.fg;
        if (Battery.charging)
            return Theme.good;
        if (root.warning)
            return Theme.bad;
        if (Battery.percent <= 35)
            return Theme.fgDim;
        return Theme.good;
    }

    //  Running down and low enough to care about. Charging never warns:
    //  20% on the way up is good news.
    readonly property bool warning: Config.batteryColorCoded
        && !Battery.charging
        && Battery.percent <= Config.batteryWarnPercent

    //  A meter made of characters: [=====] full, [-----] empty.
    //
    //  Floor, not round: full should mean full, so 99% keeps one segment
    //  open rather than rounding up to a lie. The floor is then raised to
    //  one segment while any charge remains, so the bar never reads empty
    //  on a battery that still has 19% in it. Every value in the 20% table
    //  lands exactly on its own step.
    //  How wide the popup's content is, and the gap between the reading
    //  and the meter. The meter is sized from both, so they cannot drift.
    readonly property int popupWidth: 300
    readonly property int meterGap: 8

    //  One monospace character, and the widest reading the percentage can
    //  ever be. Measured rather than assumed: the meter has to fill
    //  whatever is left over, and "left over" depends on both fonts.
    TextMetrics {
        id: cell
        font.family: Config.fontMono
        font.pixelSize: Config.fontSize
        font.weight: Config.fontWeight
        font.letterSpacing: 0
        text: "="
    }

    TextMetrics {
        id: label
        font.family: Config.fontFamily
        font.pixelSize: Config.fontSize
        font.weight: Config.fontWeight
        font.letterSpacing: Config.fontSpacing
        text: "100%"
    }

    readonly property int labelWidth: Math.ceil(label.advanceWidth)

    //  Take the popup, subtract the reading and the gap, divide what is
    //  left by one character and keep two back for the brackets. So the
    //  pair reaches both edges whatever the font, the size or the popup
    //  width happen to be. Config.batteryBarSegments covers the frame or
    //  two before the fonts have loaded and advanceWidth is still 0.
    readonly property int segments: {
        if (cell.advanceWidth <= 0)
            return Math.max(1, Config.batteryBarSegments);
        const avail = root.popupWidth - root.labelWidth - root.meterGap;
        return Math.max(1, Math.floor(avail / cell.advanceWidth) - 2);
    }
    readonly property int filled: {
        if (Battery.percent <= 0)
            return 0;
        const whole = Math.floor(Battery.ratio * root.segments);
        return Math.max(1, Math.min(root.segments, whole));
    }

    //  Both services read only while the popup is up, so every figure
    //  behind it costs nothing whenever nobody is looking.
    Binding {
        target: SysInfo
        property: "active"
        value: root.hoveredLong
    }

    Binding {
        target: PowerExtra
        property: "active"
        value: root.hoveredLong
    }

    //  Collapses when there is nothing to say. These change only when you
    //  press something, so the width change cannot surprise you the way an
    //  arriving notification could.


    MonoText {
        text: "BAT " + (Battery.charging ? "+" : "") + Battery.percent
        color: {
            //  Critical inverts the whole item, so the text takes the
            //  background colour to stay legible against it.
            if (root.active)
                return Theme.bg;
            if (root.warning)
                return Theme.bad;
            return Theme.fg;
        }
    }

    component InfoRow: Item {
        property string key: ""
        property string value: ""

        width: parent ? parent.width : 0
        implicitHeight: 15
        height: implicitHeight

        MonoText {
            anchors.left: parent.left
            text: parent.key
            color: Theme.fgFaint
            font.pixelSize: Config.fontSmall
        }

        MonoText {
            anchors.right: parent.right
            text: parent.value
            color: Theme.fgDim
            font.pixelSize: Config.fontSmall
        }
    }

    BarPopup {
        anchorItem: root
        shown: root.hoveredLong

        Column {
            id: panel

            //  A hover popup sizes to its content, and InfoRow takes its
            //  width from this - so it needs one of its own.
            width: root.popupWidth
            spacing: 5

            MonoText {
                text: "POWER MANAGEMENT"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                font.letterSpacing: 1
            }

            //  Reading and meter on one line, the pair spanning the popup.
            //
            //  Clipped to that width on purpose: Qt rounds each Text to
            //  whole pixels, so several of them in a row can land a pixel
            //  or two over. Unclipped, that would widen the popup, which
            //  would widen the meter, which would widen the popup. The
            //  clip makes the width one-directional.
            Item {
                width: parent.width
                implicitHeight: line.implicitHeight
                height: implicitHeight
                clip: true
                visible: Battery.available

                Row {
                    id: line
                    spacing: root.meterGap

                    //  Held at the width of the widest reading, so the
                    //  meter starts in the same place at 9%, 48% and 100%.
                    //  Left to size itself, the bar would gain and lose a
                    //  segment as the battery crossed 10% and 100%.
                    MonoText {
                        anchors.verticalCenter: parent.verticalCenter
                        width: root.labelWidth
                        text: Battery.percent + "%"
                        color: Theme.fg
                    }

                    //  The two fonts have different line heights and a Row
                    //  top-aligns, so both are centred in it.
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 0

                        MonoText {
                            text: "["
                            color: Theme.fgFaint
                            font.family: Config.fontMono
                            font.letterSpacing: 0
                        }

                        MonoText {
                            text: "=".repeat(root.filled)
                            color: root.levelColor
                            font.family: Config.fontMono
                            font.letterSpacing: 0
                        }

                        MonoText {
                            text: "-".repeat(root.segments - root.filled)
                            color: Theme.fgFaint
                            font.family: Config.fontMono
                            font.letterSpacing: 0
                        }

                        MonoText {
                            text: "]"
                            color: Theme.fgFaint
                            font.family: Config.fontMono
                            font.letterSpacing: 0
                        }
                    }
                }
            }

            MonoText {
                text: {
                    const state = Battery.stateText.charAt(0).toUpperCase()
                        + Battery.stateText.slice(1);
                    if (Battery.remaining === "")
                        return state;
                    return state + " / " + Battery.remaining
                        + (Battery.charging ? " until full" : " remaining");
                }
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
            }

            Rectangle { width: parent.width; height: 1; color: Theme.border }

            InfoRow {
                key: "Consumption"
                value: Math.abs(PowerExtra.powerW > 0 ? PowerExtra.powerW
                    : Battery.changeRate).toFixed(1) + " W"
            }

            InfoRow {
                key: "Battery health"
                value: PowerExtra.healthPercent > 0
                    ? PowerExtra.healthPercent.toFixed(1) + "%" : "unknown"
            }



            Rectangle { width: parent.width; height: 1; color: Theme.border }

            InfoRow {
                key: "cpu"
                value: SysInfo.hasTemp ? SysInfo.tempC + "\u00b0C" : "no sensor"
            }

        }
    }
}
