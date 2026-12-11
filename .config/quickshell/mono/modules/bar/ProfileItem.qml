//  mono :: power profile
//
//  The bar carries one glyph: [.] saver, [:] balanced, [!] performance.
//  Everything you only want occasionally - the profile's full name, CPU
//  temperature, memory, load, uptime - lives in the hover popup, and the
//  readings behind it are not collected at all until the pointer rests
//  here. Battery has its own item next door; no need to say it twice.

import QtQuick
import qs.config
import qs.components
import qs.services

BarItem {
    id: root

    onClicked: Profiles.cycle(false)
    onRightClicked: Profiles.cycle(true)

    //  SysInfo polls only while this is true, so with the popup shut there
    //  is no timer and no reads at all.
    onHoveredLongChanged: SysInfo.active = root.hoveredLong

    //  Rebuilt as the readings change, which only happens while the popup
    //  is open. Entries with no value are left out rather than shown empty,
    //  so a machine with no temperature sensor simply has no cpu line.
    readonly property var readings: {
        const out = [];

        if (SysInfo.hasTemp)
            out.push({
                "key": "cpu",
                "value": SysInfo.tempC + "°C",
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

    //  Monospace: a slash and a dot are different widths in Inter, so the
    //  item would resize every time the profile changed.
    MonoText {
        text: Profiles.shortLabel
        color: Profiles.isPerformance ? Theme.fg : Theme.fgDim
        font.family: Config.fontMono
        font.letterSpacing: 0
    }

    BarPopup {
        anchorItem: root
        shown: root.hoveredLong

        Column {
            spacing: 6

            MonoText {
                text: Profiles.label
                color: Theme.fg
            }

            Repeater {
                model: root.readings

                //  A fixed label column, so the values line up down the
                //  popup instead of wandering with the word beside them.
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
                    ? "click to cycle  ·  right click to go back"
                    : "enable a PowerProfiles D-Bus provider"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }
    }
}
