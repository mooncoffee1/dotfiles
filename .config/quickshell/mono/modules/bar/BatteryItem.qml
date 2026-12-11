//  mono :: battery
//
//  "BAT 87" normally, "BAT +87" while charging. Hover for the detail:
//  level meter, state, time left, draw in watts and battery health.

import QtQuick
import qs.config
import qs.components
import qs.services

BarItem {
    id: root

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
    readonly property int segments: Math.max(1, Config.batteryBarSegments)
    readonly property int filled: {
        if (Battery.percent <= 0)
            return 0;
        const whole = Math.floor(Battery.ratio * root.segments);
        return Math.max(1, Math.min(root.segments, whole));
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

    BarPopup {
        anchorItem: root
        shown: root.hoveredLong && Battery.available

        Column {
            spacing: 8

            //  Level meter. Four adjacent texts rather than one string, so
            //  the filled part can carry the colour while the brackets and
            //  the empty part stay quiet. letterSpacing is zeroed so the
            //  characters butt together into a bar.
            Row {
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
        }
    }
}
