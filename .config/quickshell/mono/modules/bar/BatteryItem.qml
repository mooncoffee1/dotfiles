//  mono :: battery
//
//  "BAT 87" normally, "BAT +87" while charging. That is all this slot ever
//  shows: it is the last item in a right-anchored row, so anything that
//  changed its width would shift every other item in the bar.
//
//  Click for POWER MANAGEMENT: the level meter, what the battery is doing,
//  the readings sysfs has that UPower does not, and the controls - power
//  profile, charge threshold, refresh rate, idle inhibitor.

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

    //  Left opens the panel, like VOL and BRI. Right still cycles the
    //  profile, because that was worth keeping as a one-press action even
    //  with the picker now living in the panel.
    //
    //  Both services poll only while the panel is open, so every reading
    //  behind it costs nothing whenever nobody is looking.
    onClicked: popup.toggle()
    onRightClicked: Profiles.cycle(false)

    Binding {
        target: SysInfo
        property: "active"
        value: popup.visible
    }

    Binding {
        target: PowerExtra
        property: "active"
        value: popup.visible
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

    //  label left, value right - the shape every reading in here uses.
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

    component Header: MonoText {
        color: Theme.fgDim
        font.pixelSize: Config.fontSmall
        font.letterSpacing: 1
    }

    component Divider: Rectangle {
        width: parent ? parent.width : 0
        height: 1
        color: Theme.border
    }

    ControlPopup {
        id: popup

        anchorItem: root
        panelWidth: 300
        title: "POWER MANAGEMENT"

        //  Percentage and meter on one line. The two fonts have different
        //  line heights, and a Row top-aligns, so both are centred in it.
        Row {
            spacing: 8
            visible: Battery.available

            MonoText {
                anchors.verticalCenter: parent.verticalCenter
                text: Battery.percent + "%"
                color: Theme.fg
            }

            //  Four adjacent texts rather than one string, so the filled
            //  part carries the colour while the brackets and the empty
            //  part stay quiet. letterSpacing zeroed so they butt together.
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

        Divider {}

        InfoRow {
            key: "Consumption"
            value: Math.abs(PowerExtra.powerW > 0 ? PowerExtra.powerW
                : Battery.changeRate).toFixed(1) + " W"
        }

        InfoRow {
            key: "Battery health"
            value: PowerExtra.healthPercent > 0
                ? PowerExtra.healthPercent.toFixed(1) + "%"
                : "unknown"
        }

        InfoRow {
            key: "Capacity"
            value: PowerExtra.energyFullWh > 0
                ? PowerExtra.energyFullWh.toFixed(1) + " Wh"
                : "unknown"
        }

        InfoRow {
            key: "Cycle count"
            value: PowerExtra.cycleCount >= 0
                ? String(PowerExtra.cycleCount)
                : "unknown"
        }

        Divider {}

        Header { text: "POWER PROFILE" }

        SegmentRow {
            label: Profiles.available ? "Profile" : "no PowerProfiles daemon"
            enabled: Profiles.available
            options: Profiles.performanceAvailable
                ? [{ "text": "SAV", "value": "power-saver" },
                   { "text": "BAL", "value": "balanced" },
                   { "text": "PER", "value": "performance" }]
                : [{ "text": "SAV", "value": "power-saver" },
                   { "text": "BAL", "value": "balanced" }]
            current: Profiles.isSaver ? "power-saver"
                : (Profiles.isPerformance ? "performance" : "balanced")

            onPicked: value => { Profiles.setNamed(value); popup.refocus(); }
        }

        Divider {}

        Header { text: "BATTERY PROTECTION" }

        SegmentRow {
            //  The threshold is root-owned until a udev rule hands it over,
            //  so say so rather than offering a control that cannot work.
            label: PowerExtra.limitWritable ? "Charging limit" : "needs the udev rule"
            enabled: PowerExtra.limitWritable
            options: Config.chargeLimitOptions.map(v => ({ "text": v + "%", "value": v }))
            current: PowerExtra.chargeLimit

            onPicked: value => { PowerExtra.setChargeLimit(value); popup.refocus(); }
        }

        Divider {}

        Header { text: "DISPLAY & POWER" }

        SegmentRow {
            label: "Refresh rate"
            enabled: RefreshRate.rate > 0
            options: Config.refreshRates.map(v => ({ "text": v + " Hz", "value": v }))
            current: RefreshRate.rate

            //  mono-hz toggles between the two modes, so picking the one
            //  that is not current is the same thing as toggling.
            onPicked: value => {
                if (value !== RefreshRate.rate)
                    RefreshRate.toggle();
                popup.refocus();
            }
        }

        Divider {}

        Header { text: "IDLE INHIBITOR" }

        ControlRow {
            label: "Idle inhibitor"
            detail: Caffeine.active ? "[ON]" : "[OFF]"
            selected: Caffeine.active

            onClicked: { Caffeine.toggle(); popup.refocus(); }
        }

        Divider {}

        Header { text: "SYSTEM" }

        Repeater {
            model: root.readings

            InfoRow {
                required property var modelData

                key: modelData.key
                value: modelData.value + (modelData.extra !== "" ? "  " + modelData.extra : "")
            }
        }
    }
}
