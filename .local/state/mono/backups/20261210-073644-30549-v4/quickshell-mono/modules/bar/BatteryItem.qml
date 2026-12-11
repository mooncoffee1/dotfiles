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
        if (Battery.percent <= 15)
            return Theme.bad;
        if (Battery.percent <= 35)
            return Theme.fgDim;
        return Theme.good;
    }

    MonoText {
        text: "BAT " + (Battery.charging ? "+" : "") + Battery.percent
        color: {
            if (root.active)
                return Theme.bg;
            if (Battery.low)
                return Theme.urgent;
            return Theme.fg;
        }
    }

    BarPopup {
        anchorItem: root
        shown: root.hoveredLong && Battery.available

        Column {
            spacing: 8

            //  Level meter
            Item {
                width: 180
                height: 10

                Rectangle {
                    anchors.fill: parent
                    color: "transparent"
                    border.width: 1
                    border.color: Theme.border
                }

                Rectangle {
                    x: 2
                    y: 2
                    width: Math.max(0, (parent.width - 4) * Battery.ratio)
                    height: parent.height - 4
                    color: root.levelColor

                    Behavior on width {
                        NumberAnimation {
                            duration: Config.animNormal
                        }
                    }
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
                text: Math.abs(Battery.changeRate).toFixed(1) + " W " + (Battery.charging ? "in" : "draw")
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
