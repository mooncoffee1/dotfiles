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
        anchors.fill: parent
        contentHeight: body.implicitHeight + 56
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: body

            x: 28
            y: 28
            width: parent.width - 56
            spacing: 20

            //  ---- battery ---------------------------------------------
            MonoText {
                text: "battery"
                color: Theme.fgDim
                font.letterSpacing: 1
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
                            ? Battery.health.toFixed(1) + "%" : "unknown"
                }

                InfoRow {
                    key: "charge cycles"
                    value: PowerExtra.cycleCount >= 0 ? String(PowerExtra.cycleCount) : "unknown"
                }

                InfoRow {
                    key: "capacity"
                    value: PowerExtra.energyFullWh > 0
                        ? PowerExtra.energyFullWh.toFixed(1) + " Wh of "
                          + PowerExtra.energyDesignWh.toFixed(1) + " Wh"
                        : "unknown"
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
            MonoText {
                text: "display"
                color: Theme.fgDim
                font.letterSpacing: 1
            }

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
                implicitHeight: 38

                MonoText {
                    id: stepCap

                    anchors.top: parent.top
                    text: "brightness step"
                    color: Theme.fgDim
                }

                MonoText {
                    anchors.top: stepCap.bottom
                    text: "how far one press of the brightness key moves it"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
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
}
