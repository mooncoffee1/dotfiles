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

    onRightClicked: Panel.show("power")
    onMiddleClicked: Panel.show("power")

    //  SysInfo polls only while something is watching, and this popup is
    //  the only thing in the bar that reads it.
    onHoveredLongChanged: {
        if (root.hoveredLong) {
            SysInfo.watch();
            PowerExtra.watch();
        } else {
            SysInfo.unwatch();
            PowerExtra.unwatch();
        }
    }

    Component.onDestruction: {
        if (root.hoveredLong) {
            SysInfo.unwatch();
            PowerExtra.unwatch();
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
            width: Config.popupWidth
            spacing: 5

            MonoText {
                text: "power management"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                font.letterSpacing: 1
            }

            SegmentMeter {
                visible: Battery.available
                value: Battery.ratio
                label: Battery.percent + "%"
                fill: root.levelColor
            }

            MonoText {
                text: {
                    const state = Battery.stateText;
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
                //  sysfs power_now is a magnitude, not a signed flow: it
                //  reads the same 16 W whether that is going into the
                //  battery or out of it. The direction is only in the
                //  state, so the label has to carry it - "Consumption"
                //  while charging was describing the opposite of what was
                //  happening.
                key: Battery.charging ? "charging at"
                    : Battery.onBattery ? "consumption"
                    : "battery flow"
                value: Math.abs(PowerExtra.powerW > 0 ? PowerExtra.powerW
                    : Battery.changeRate).toFixed(1) + " W"
            }

            InfoRow {
                key: "battery health"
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
