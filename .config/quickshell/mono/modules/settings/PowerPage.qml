//  mono :: settings / power
//
//  Battery, profile, and the things that keep the machine awake or dim
//  it. All of this acts on the system directly - nothing here is stored,
//  because none of it is a preference: it is the state of the hardware.

import QtQuick
import qs.config
import qs.components
import qs.services

Item {
    id: page

    //  Both of these poll, and both only poll while watched.
    Component.onCompleted: {
        PowerExtra.watch();
        SysInfo.watch();
    }

    Component.onDestruction: {
        PowerExtra.unwatch();
        SysInfo.unwatch();
    }

    readonly property real wattage: Math.abs(PowerExtra.powerW > 0
        ? PowerExtra.powerW : Battery.changeRate)

    Flickable {
        id: flick

        anchors.fill: parent
        contentHeight: body.implicitHeight + 48
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: body

            x: 16
            y: 16
            width: parent.width - 36
            spacing: 20

            //  ---- battery ---------------------------------------------
            SectionHead {
                text: "battery"
                visible: Battery.available
            }

            SegmentMeter {
                width: parent.width
                visible: Battery.available
                value: Battery.ratio
                label: Battery.percent + "%"
                widest: "100%"
                fill: !Config.meterColorCoded ? Theme.fg
                    : Battery.critical ? Theme.bad
                    : Battery.low ? Theme.urgent
                    : Battery.charging ? Theme.good : Theme.fg
            }

            Column {
                width: parent.width
                spacing: 2
                visible: Battery.available

                InfoRow {
                    key: "state"
                    value: Battery.stateText + (Battery.remaining === "" ? ""
                        : " / " + Battery.remaining
                          + (Battery.charging ? " until full" : " remaining"))
                }

                InfoRow {
                    key: Battery.charging ? "charging at"
                        : Battery.onBattery ? "consumption" : "battery flow"
                    value: page.wattage.toFixed(1) + " W"
                }

                InfoRow {
                    key: "health"
                    value: PowerExtra.healthPercent > 0
                        ? PowerExtra.healthPercent.toFixed(1) + "%"
                        : Battery.healthSupported && Battery.health > 0
                            ? Battery.health.toFixed(1) + "%" : "not reported"
                    valueColor: {
                        const h = PowerExtra.healthPercent > 0 ? PowerExtra.healthPercent
                            : (Battery.healthSupported ? Battery.health : 0);
                        if (h <= 0 || !Config.meterColorCoded)
                            return Theme.fgDim;
                        return h >= 85 ? Theme.good : h >= 70 ? Theme.fg : Theme.bad;
                    }
                }

                InfoRow {
                    key: "charge cycles"
                    value: PowerExtra.cycleCount >= 0 ? String(PowerExtra.cycleCount) : "not reported"
                }

                InfoRow {
                    key: "capacity"
                    value: PowerExtra.energyFullWh > 0
                        ? PowerExtra.energyFullWh.toFixed(1) + " Wh of "
                          + PowerExtra.energyDesignWh.toFixed(1) + " Wh"
                        : "not reported"
                }

                //  "unknown" five times over says nothing about why. This
                //  does: either no battery node was found at all, or one
                //  was and its firmware does not publish these files.
                MonoText {
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: PowerExtra.found
                        ? "this battery publishes " + PowerExtra.keysRead
                          + " of the values in /sys/class/power_supply/" + PowerExtra.batName
                        : "no battery found under /sys/class/power_supply"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                    visible: PowerExtra.energyFullWh <= 0 || PowerExtra.cycleCount < 0
                }
            }

            MonoText {
                text: "no battery"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
                visible: !Battery.available
            }

            Rectangle { width: parent.width; height: 1; color: Theme.border }

            //  ---- profile ---------------------------------------------
            Item {
                width: parent.width
                height: 26
                visible: Profiles.available

                MonoText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "power profile"
                    color: Theme.fgDim
                    font.letterSpacing: 1
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Action {
                        label: "saver"
                        lit: Profiles.isSaver
                        accent: Config.meterColorCoded ? Theme.good : Theme.fg
                        onActivated: Profiles.setNamed("power-saver")
                    }

                    Action {
                        label: "balanced"
                        lit: !Profiles.isSaver && !Profiles.isPerformance
                        onActivated: Profiles.setNamed("balanced")
                    }

                    Action {
                        label: "performance"
                        lit: Profiles.isPerformance
                        dim: !Profiles.performanceAvailable
                        accent: Config.meterColorCoded ? Theme.bad : Theme.fg
                        onActivated: Profiles.setNamed("performance")
                    }
                }
            }

            MonoText {
                text: "power profiles are not available on this machine"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
                visible: !Profiles.available
            }

            Rectangle { width: parent.width; height: 1; color: Theme.border }

            //  ---- display ---------------------------------------------
            SectionHead { text: "display" }

            VolumeControl {
                width: parent.width
                visible: Brightness.available
                value: Brightness.percent / 100
                label: Brightness.percent + "%"
                step: Config.brightnessStep / 100
                fill: NightLight.active && Config.meterColorCoded ? "#d6b58d" : Theme.fg

                //  Click sets, like every other meter. There is nothing to
                //  mute here, so a click on the reading does nothing.
                onAdjusted: v => Brightness.set(Math.round(v * 100))
            }

            Item {
                width: parent.width
                height: 26

                MonoText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "night light"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Action {
                        label: NightLight.active ? "on" : "off"
                        lit: NightLight.active
                        onActivated: NightLight.toggle()
                    }

                    Action {
                        label: RefreshRate.rate > 0 ? RefreshRate.rate + " hz" : "hz"
                        onActivated: RefreshRate.toggle()
                    }
                }
            }

            //  Night light is only useful if you can say how warm.
            Item {
                width: parent.width
                height: 28
                visible: NightLight.active

                MonoText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "warmth"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Action {
                        label: "-"
                        onActivated: NightLight.setTemperature(
                            Math.max(1800, NightLight.temperature - 250))
                    }

                    Rectangle {
                        width: 66
                        height: 22
                        color: "transparent"
                        border.width: 1
                        border.color: Theme.border

                        MonoText {
                            anchors.centerIn: parent
                            text: NightLight.temperature + "k"
                            color: Theme.fg
                            font.pixelSize: Config.fontSmall
                        }
                    }

                    Action {
                        label: "+"
                        onActivated: NightLight.setTemperature(
                            Math.min(6500, NightLight.temperature + 250))
                    }
                }
            }

            Item {
                width: parent.width
                height: 26

                MonoText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "keep awake"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }

                Action {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    label: Caffeine.active ? "on" : "off"
                    lit: Caffeine.active
                    onActivated: Caffeine.toggle()
                }
            }

            Rectangle { width: parent.width; height: 1; color: Theme.border }

            //  ---- brightness step --------------------------------------
            Item {
                width: parent.width
                implicitHeight: 48

                MonoText {
                    id: stepCap

                    anchors.top: parent.top
                    anchors.topMargin: 3
                    text: "brightness step"
                    color: Theme.fgDim
                }

                //  Below both the caption and the buttons, not level with
                //  the buttons - at 400px it ran straight under them.
                MonoText {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: stepCap.bottom
                    anchors.topMargin: 6
                    wrapMode: Text.Wrap
                    text: "how far one press of the brightness key moves it"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }

                Row {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    spacing: 6

                    Action {
                        label: "-"
                        onActivated: Prefs.set("brightnessStep",
                            Math.max(1, Config.brightnessStep - 1))
                    }

                    Rectangle {
                        width: 60
                        height: 22
                        color: "transparent"
                        border.width: 1
                        border.color: Theme.border

                        MonoText {
                            anchors.centerIn: parent
                            text: Config.brightnessStep + "%"
                            color: Theme.fg
                            font.pixelSize: Config.fontSmall
                        }
                    }

                    Action {
                        label: "+"
                        onActivated: Prefs.set("brightnessStep",
                            Math.min(25, Config.brightnessStep + 1))
                    }

                    Action {
                        label: "reset"
                        dim: !Prefs.has("brightnessStep")
                        onActivated: Prefs.clear("brightnessStep")
                    }
                }
            }
        }
    }

    ScrollRail {
        anchors.right: parent.right
        anchors.rightMargin: 4
        anchors.top: parent.top
        anchors.topMargin: 8
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        target: flick
    }
}
