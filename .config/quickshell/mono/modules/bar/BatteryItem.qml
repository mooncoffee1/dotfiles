//  mono :: battery
//
//  "BAT 87" normally, "BAT +87" while charging. That is all this slot ever
//  shows: it is the last item in a right-anchored row, so anything that
//  changed its width would shift every other item in the bar.
//
//  Both indicators sit in front of it, profile then mug: "(-)" power saver,
//  "(+)" performance, and "[_]>" while the idle inhibitor is on. Balanced
//  shows nothing - an indicator is for the states worth noticing.
//
//  Left cycles the power profile, right toggles the idle inhibitor. Hover
//  for everything else.

import QtQuick
import qs.config
import qs.components
import qs.services
import Quickshell

BarItem {
    id: root

    //  The profile control lives here now, so the slot has to survive a
    //  machine with no battery.
    visible: Battery.available || Profiles.available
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
    readonly property int segments: Math.max(1, Config.batteryBarSegments)
    readonly property int filled: {
        if (Battery.percent <= 0)
            return 0;
        const whole = Math.floor(Battery.ratio * root.segments);
        return Math.max(1, Math.min(root.segments, whole));
    }

    onClicked: Profiles.cycle(false)
    onRightClicked: Caffeine.toggle()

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
        text: Profiles.isSaver ? "(-)" : (Profiles.isPerformance ? "(+)" : "")
        color: Theme.fgDim
        font.letterSpacing: 0
        visible: text !== ""
    }

    MonoText {
        text: Caffeine.active ? "[_]>" : ""
        color: Theme.fgDim
        font.letterSpacing: 0
        visible: text !== ""
    }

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
            width: 300
            spacing: 5

            MonoText {
                text: "POWER MANAGEMENT"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                font.letterSpacing: 1
            }

            //  Percentage and meter on one line. The two fonts have
            //  different line heights and a Row top-aligns, so both are
            //  centred in it.
            Row {
                spacing: 8
                visible: Battery.available

                MonoText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Battery.percent + "%"
                    color: Theme.fg
                }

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
                key: "Power profile"
                value: Profiles.available ? Profiles.label : "no daemon"
            }



            InfoRow {
                key: "Idle inhibitor"
                value: Caffeine.active ? "on" : "off"
            }

            Rectangle { width: parent.width; height: 1; color: Theme.border }

            InfoRow {
                key: "cpu"
                value: SysInfo.hasTemp ? SysInfo.tempC + "\u00b0C" : "no sensor"
            }

            MonoText {
                text: "click profile  ·  right caffeine"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }
    }
}
