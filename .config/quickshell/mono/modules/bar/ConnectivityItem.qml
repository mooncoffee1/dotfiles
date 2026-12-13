//  mono :: network and bluetooth
//
//  Left opens nmtui in a terminal, right opens the bluetooth manager.
//  Hover for the detail - no panel, nothing to click inside.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth
import qs.config
import qs.components
import qs.services

BarItem {
    id: root

    padding: 4

    readonly property bool nmAvailable: Networking.backend === NetworkBackendType.NetworkManager
    readonly property var wifi: Array.from(Networking.devices?.values ?? []).find(d => d.type === DeviceType.Wifi) || null
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool wifiOn: nmAvailable && Networking.wifiEnabled && Networking.wifiHardwareEnabled
    readonly property bool btOn: adapter?.enabled ?? false
    readonly property var networks: Array.from(wifi?.networks?.values ?? [])
    readonly property bool connected: networks.some(n => n.connected)

    //  Signal strength of the network actually in use, 0-100, or -1 when
    //  there is nothing to read.
    //
    //  signalStrength, not strength. The base Network type has no strength
    //  at all - it lives on WifiNetwork, which is what a Wifi device's
    //  networks model actually contains. Reading the wrong one returns
    //  undefined, which fails every comparison silently and leaves the
    //  meter permanently hidden rather than wrong. Both spellings are
    //  tried so a Quickshell version that renames it cannot break this
    //  the same quiet way twice.
    //  0 to 1, or -1 when there is nothing to read.
    //
    //  Quickshell reports a fraction: 0.84 where nmcli says 85. Clamping
    //  that into an int property truncated it to 0, which is why the meter
    //  read empty on a strong signal. Both scales are accepted so a
    //  version that switches to 0-100 cannot bring the bug back.
    readonly property real strength: {
        const n = root.networks.find(x => x.connected);
        const s = n?.signalStrength ?? n?.strength;
        if (typeof s !== "number")
            return -1;
        const ratio = s > 1 ? s / 100 : s;
        return Math.max(0, Math.min(1, ratio));
    }

    readonly property int strengthPercent: Math.round(root.strength * 100)

    readonly property color strengthColor: {
        if (!Config.meterColorCoded)
            return Theme.fg;
        if (root.strengthPercent >= 67)
            return Theme.good;
        if (root.strengthPercent >= 34)
            return Theme.fg;
        return Theme.bad;
    }

    //  name, not ssid. There is no ssid property on a WifiNetwork - that
    //  read returned undefined, so the popup has been quietly falling back
    //  to the word "connected" instead of showing the network.
    readonly property string ssid: {
        const n = root.networks.find(x => x.connected);
        return n ? String(n.name ?? n.ssid ?? "") : "";
    }

    readonly property var btDevices: Array.from(Bluetooth.devices?.values ?? [])
        .filter(d => d?.connected)

    //  execDetached fails silently when the binary is missing, so the hints
    //  below say what is missing rather than the click doing nothing.
    property bool hasBlueman: false

    Process {
        running: true
        command: ["sh", "-c", "command -v blueman-manager >/dev/null && echo bm; true"]

        stdout: StdioCollector {
            id: toolsOut

            onStreamFinished: root.hasBlueman = String(toolsOut.text).indexOf("bm") >= 0
        }
    }

    onClicked: Quickshell.execDetached([Config.terminal, "-e", "nmtui"])
    onRightClicked: {
        if (root.hasBlueman)
            Quickshell.execDetached(["blueman-manager"]);
    }

    MonoText {
        text: root.connected ? "NET" : root.wifiOn || root.btOn ? "NET~" : "NET-"
        color: root.connected || root.btOn ? Theme.fgDim : Theme.fgFaint
        font.pixelSize: Config.fontSmall
    }

    BarPopup {
        anchorItem: root
        shown: root.hoveredLong

        Column {
            width: Config.popupWidth
            spacing: 5

            MonoText {
                text: "network"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                font.letterSpacing: 1
            }

            MonoText {
                text: {
                    if (!root.nmAvailable)
                        return "NetworkManager not running";
                    if (root.connected)
                        return root.ssid !== "" ? root.ssid : "connected";
                    return root.wifiOn ? "wifi on, not connected" : "wifi off";
                }
                color: Theme.fg
                width: parent.width
                elide: Text.ElideRight
            }

            //  Only drawn when something is actually connected: a meter
            //  reading zero and a meter with nothing to measure look the
            //  same, and one of them is a lie.
            SegmentMeter {
                visible: root.strength >= 0
                value: root.strength
                label: root.strengthPercent + "%"
                widest: "100%"
                fill: root.strengthColor
            }

            //  Same rule as the rest of the popups: one line, full width,
            //  so the eye has a place to stop between the two halves.
            Rectangle { width: parent.width; height: 1; color: Theme.border }

            MonoText {
                text: root.btOn ? "bluetooth" : "bluetooth  ·  off"
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                font.letterSpacing: 1
            }

            MonoText {
                visible: root.btOn && root.btDevices.length === 0
                text: "nothing connected"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }

            Repeater {
                model: root.btDevices

                Column {
                    id: dev

                    required property var modelData

                    //  Headphones and controllers report a battery level;
                    //  a keyboard or a speaker often does not. Scale is
                    //  read rather than assumed - the wifi meter spent an
                    //  evening showing 0% because 0.84 was clamped into an
                    //  int. -1 means there is nothing to show.
                    readonly property real batt: {
                        const b = dev.modelData?.battery;
                        if (typeof b !== "number" || b < 0)
                            return -1;
                        const r = b > 1 ? b / 100 : b;
                        return Math.max(0, Math.min(1, r));
                    }

                    width: parent ? parent.width : 0
                    spacing: 4

                    MonoText {
                        text: String(dev.modelData?.name ?? "device")
                        width: parent.width
                        elide: Text.ElideRight
                        color: Theme.fg
                    }

                    SegmentMeter {
                        visible: dev.batt >= 0
                        value: dev.batt
                        label: Math.round(dev.batt * 100) + "%"
                        widest: "100%"
                        fill: !Config.meterColorCoded ? Theme.fg
                            : dev.batt <= 0.2 ? Theme.bad
                            : Theme.fg
                    }
                }
            }

            Rectangle { width: parent.width; height: 1; color: Theme.border }

            MonoText {
                text: root.hasBlueman
                    ? "click nmtui  ·  right bluetooth"
                    : "click nmtui  ·  right needs blueman"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }
    }
}
