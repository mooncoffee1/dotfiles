//  mono :: settings / network
//
//  Reads state from Quickshell's NetworkManager and Bluetooth bindings,
//  but changes it through nmcli and bluetoothctl. Those are the same
//  commands that work from a terminal, so when something here does not
//  take you can reproduce it by hand and see the error.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth
import qs.config
import qs.components

PaneBody {
    id: pane

    readonly property bool nmAvailable: Networking.backend === NetworkBackendType.NetworkManager
    readonly property var wifi: Array.from(Networking.devices?.values ?? [])
        .find(d => d.type === DeviceType.Wifi) || null
    readonly property var networks: Array.from(pane.wifi?.networks?.values ?? [])
    readonly property bool wifiOn: pane.nmAvailable && Networking.wifiEnabled
        && Networking.wifiHardwareEnabled
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool btOn: pane.adapter?.enabled ?? false
    readonly property var btDevices: Array.from(Bluetooth.devices?.values ?? [])

    //  Strongest first, connected pinned to the top, and capped: a list of
    //  forty access points is not a setting, it is a wall of text.
    readonly property var visibleNetworks: {
        const list = pane.networks.slice();
        list.sort((a, b) => {
            if ((a.connected ?? false) !== (b.connected ?? false))
                return a.connected ? -1 : 1;
            return Number(b.strength ?? 0) - Number(a.strength ?? 0);
        });
        return list.slice(0, 8);
    }

    function run(cmd: var): void {
        runner.command = cmd;
        runner.running = true;
    }

    Process {
        id: runner

        stderr: SplitParser { onRead: line => console.warn("network:", line) }
    }

    PaneHeader { text: "WI-FI" }

    ControlRow {
        label: "Wi-Fi"
        detail: {
            if (!pane.nmAvailable)
                return "NetworkManager not running";
            if (!Networking.wifiHardwareEnabled)
                return "blocked by hardware switch";
            return pane.wifiOn ? "[ON]" : "[OFF]";
        }
        selected: pane.wifiOn
        enabled: pane.nmAvailable && Networking.wifiHardwareEnabled

        onClicked: pane.run(["nmcli", "radio", "wifi", pane.wifiOn ? "off" : "on"])
    }

    Repeater {
        model: pane.visibleNetworks

        ControlRow {
            required property var modelData

            label: String(modelData?.ssid ?? "hidden network")
            detail: (modelData?.connected ?? false)
                ? "[connected]"
                : Math.round(Number(modelData?.strength ?? 0)) + "%"
            selected: modelData?.connected ?? false
            enabled: false
        }
    }

    PaneNote {
        text: pane.wifiOn && pane.visibleNetworks.length === 0
            ? "scanning..." : ""
        visible: text !== ""
    }

    ControlRow {
        label: "Connect to a network"
        detail: "nmtui >"
        primary: true

        onClicked: Quickshell.execDetached([Config.terminal, "-e", "nmtui"])
    }

    PaneHeader { text: "BLUETOOTH" }

    ControlRow {
        label: "Bluetooth"
        detail: pane.adapter ? (pane.btOn ? "[ON]" : "[OFF]") : "no adapter"
        selected: pane.btOn
        enabled: pane.adapter !== null

        onClicked: pane.run(["bluetoothctl", "power", pane.btOn ? "off" : "on"])
    }

    Repeater {
        model: pane.btDevices

        ControlRow {
            required property var modelData

            label: String(modelData?.name ?? modelData?.address ?? "device")
            detail: (modelData?.connected ?? false) ? "[connected]" : "disconnect"
            selected: modelData?.connected ?? false
            visible: (modelData?.connected ?? false) || (modelData?.paired ?? false)

            onClicked: pane.run(["bluetoothctl",
                (modelData?.connected ?? false) ? "disconnect" : "connect",
                String(modelData?.address ?? "")])
        }
    }

    ControlRow {
        label: "Pair a device"
        detail: "blueman >"
        primary: true

        onClicked: Quickshell.execDetached(["blueman-manager"])
    }
}
