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
    readonly property int strength: {
        const n = root.networks.find(x => x.connected);
        const s = n?.signalStrength ?? n?.strength;
        return typeof s === "number" ? Math.max(0, Math.min(100, s)) : -1;
    }

    readonly property color strengthColor: {
        if (!Config.meterColorCoded)
            return Theme.fg;
        if (root.strength >= 67)
            return Theme.good;
        if (root.strength >= 34)
            return Theme.fg;
        return Theme.bad;
    }

    readonly property string ssid: {
        const n = root.networks.find(x => x.connected);
        return n ? String(n.ssid ?? "") : "";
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
                text: "CONNECTIVITY"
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
            }

            //  Only drawn when something is actually connected: a meter
            //  reading zero and a meter with nothing to measure look the
            //  same, and one of them is a lie.
            SegmentMeter {
                visible: root.strength >= 0
                value: root.strength / 100
                label: root.strength + "%"
                widest: "100%"
                fill: root.strengthColor
            }

            MonoText {
                text: "bluetooth " + (root.btOn ? "on" : "off")
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
            }

            Repeater {
                model: root.btDevices

                MonoText {
                    required property var modelData

                    text: "  " + String(modelData?.name ?? "device")
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }
            }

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
