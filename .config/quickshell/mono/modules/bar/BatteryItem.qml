//  mono :: battery
//
//  "BAT 87" normally, "BAT +87" while charging.
//
//  One slot, two jobs: put the pointer on it and the battery reading gives
//  way to the power profile, which is also when clicking changes it. Take
//  the pointer away and the battery comes back. The two never need to be
//  read at the same time, so they do not need two slots.
//
//  Hover for the detail: level meter, state, time left, watts, health, and
//  what the machine is doing right now.

import QtQuick
import qs.config
import qs.components
import qs.services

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

    //  Rebuilt as the readings change, which only happens while the popup
    //  is open. An entry with no value is left out rather than shown empty,
    //  so a machine with no temperature sensor simply has no cpu line.
    readonly property var readings: {
        const out = [];

        if (SysInfo.hasTemp)
            out.push({
                "key": "cpu",
                "value": SysInfo.tempC + "\u00b0C",
                "extra": "load " + SysInfo.load1.toFixed(2)
            });
        else if (SysInfo.load1 > 0)
            out.push({
                "key": "cpu",
                "value": "load " + SysInfo.load1.toFixed(2),
                "extra": ""
            });

        if (SysInfo.memTotalKb > 0)
            out.push({
                "key": "memory",
                "value": SysInfo.human(SysInfo.memUsedKb) + " / "
                    + SysInfo.human(SysInfo.memTotalKb),
                "extra": SysInfo.memPercent + "%"
            });

        if (SysInfo.uptimeText !== "")
            out.push({
                "key": "uptime",
                "value": SysInfo.uptimeText,
                "extra": ""
            });

        return out;
    }

    onClicked: Profiles.cycle(false)
    onRightClicked: Profiles.cycle(true)

    //  SysInfo polls only while this is true, so the readings behind the
    //  popup cost nothing when nobody is looking at them.
    onHoveredLongChanged: SysInfo.active = root.hoveredLong

    //  The battery reading sets the width and the profile glyph is centred
    //  in it, so swapping between them cannot resize the item. This is the
    //  last thing in a right-anchored row: a width change here would shift
    //  every item in the bar.
    Item {
        implicitWidth: level.implicitWidth
        implicitHeight: Config.barHeight

        MonoText {
            id: level

            anchors.centerIn: parent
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

            opacity: root.hovered ? 0 : 1
            visible: opacity > 0

            Behavior on opacity {
                NumberAnimation {
                    duration: Config.animFast
                }
            }
        }

        MonoText {
            anchors.centerIn: parent
            text: Profiles.shortLabel
            color: root.active ? Theme.bg
                : (Profiles.isPerformance ? Theme.fg : Theme.fgDim)
            //  Words now, not glyphs, so they take the bar's own font like
            //  VOL and BRI do. The box is sized by the battery text, so the
            //  three labels being slightly different widths cannot resize
            //  anything - they just centre.

            opacity: root.hovered ? 1 : 0
            visible: opacity > 0

            Behavior on opacity {
                NumberAnimation {
                    duration: Config.animFast
                }
            }
        }
    }

    BarPopup {
        anchorItem: root
        shown: root.hoveredLong

        Column {
            spacing: 8

            //  Level meter. Four adjacent texts rather than one string, so
            //  the filled part can carry the colour while the brackets and
            //  the empty part stay quiet. letterSpacing is zeroed so the
            //  characters butt together into a bar.
            Row {
                spacing: 0
                visible: Battery.available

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

                    Behavior on color {
                        ColorAnimation {
                            duration: Config.animNormal
                        }
                    }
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

            MonoText {
                text: Battery.percent + "%  " + Battery.stateText
                color: Theme.fg
                visible: Battery.available
            }

            MonoText {
                text: Battery.remaining !== "" ? (Battery.charging ? Battery.remaining + " until full" : Battery.remaining + " left") : "estimating"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
            }

            MonoText {
                text: Math.abs(Battery.changeRate).toFixed(1) + " W "
                    + (Battery.charging ? "in" : "draw")
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                visible: Math.abs(Battery.changeRate) > 0.05
            }

            MonoText {
                text: "health " + Math.round(Battery.health) + "%"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
                visible: Battery.healthSupported && Battery.health > 0
            }

            //  What the machine is doing, below what the battery is doing.
            //  Same popup because they are the same question.
            Rectangle {
                width: parent.width
                height: 1
                color: Theme.border
            }

            MonoText {
                text: Profiles.label
                color: Theme.fg
            }

            Repeater {
                model: root.readings

                Row {
                    required property var modelData

                    spacing: 8

                    MonoText {
                        width: 52
                        text: parent.modelData.key
                        color: Theme.fgFaint
                        font.pixelSize: Config.fontSmall
                    }

                    MonoText {
                        text: parent.modelData.value
                        color: Theme.fgDim
                        font.pixelSize: Config.fontSmall
                    }

                    MonoText {
                        text: parent.modelData.extra
                        color: Theme.fgFaint
                        font.pixelSize: Config.fontSmall
                        visible: text !== ""
                    }
                }
            }

            MonoText {
                text: Profiles.available
                    ? "click to cycle  \u00b7  right click to go back"
                    : "enable a PowerProfiles D-Bus provider"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }
    }
}
