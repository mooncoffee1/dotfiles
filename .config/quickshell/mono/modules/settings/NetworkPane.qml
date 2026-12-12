//  mono :: settings / network
//
//  Connecting to a network, with the password prompt, rather than handing
//  you to nmtui. The connect logic is the one that used to live in the bar
//  popup: it was proven there, so it is lifted rather than rewritten.
//
//  Scanning only runs while this pane is the open one. A wireless scan is
//  not free, and a settings window nobody has opened should not be doing
//  one every few seconds.

import QtQuick
import Quickshell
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
    readonly property var btAll: Array.from(pane.adapter?.devices?.values ?? [])
    readonly property var btPaired: pane.btAll.filter(d => d && (d.paired || d.connected))
    readonly property var btNearby: pane.btAll.filter(d => d && !d.paired && !d.connected
        && String(d.name ?? "") !== "")

    //  Connected first, then strongest. Without a stable order the list
    //  reshuffles under the pointer on every scan.
    readonly property var sortedNetworks: {
        const list = pane.networks.slice();
        list.sort((a, b) => {
            if ((a.connected ?? false) !== (b.connected ?? false))
                return a.connected ? -1 : 1;
            return Number(b.signalStrength ?? 0) - Number(a.signalStrength ?? 0);
        });
        return list;
    }

    //  The SSID, not the network object: a scan replaces every object in
    //  the list, so a held reference goes stale and silently stops being
    //  the thing on screen. Looking it up by name each time means a rescan
    //  cannot lose your place mid-password.
    property string pendingName: ""
    property bool showPassword: false
    property string message: ""

    readonly property var pending: pane.pendingName === "" ? null
        : (pane.networks.find(n => n && n.name === pane.pendingName) || null)

    //  No scan while the pane is not on screen.
    Binding {
        target: Networking
        property: "scannerEnabled"
        value: pane.visible
    }

    function pskSupported(n): bool {
        return n && [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk,
                     WifiSecurityType.Sae].includes(n.security);
    }

    function selectNetwork(n): void {
        pane.pendingName = String(n?.name ?? "");
        pane.showPassword = false;
        password.text = "";
        pane.message = "";
        if (n.connected) {
            n.disconnect();
            return;
        }
        if (n.known || n.security === WifiSecurityType.Open
            || n.security === WifiSecurityType.Owe) {
            n.connect();
        } else if (pane.pskSupported(n)) {
            pane.showPassword = true;
            password.forceActiveFocus();
        } else {
            pane.message = "This security type needs nm-connection-editor.";
        }
    }

    function submitPassword(): void {
        if (!pane.pending || !pane.pskSupported(pane.pending) || !password.text.length)
            return;
        const secret = password.text;
        password.text = "";
        pane.showPassword = false;
        pane.message = "Connecting...";
        pane.pending.connectWithPsk(secret);
    }

    Connections {
        target: pane.pending

        function onConnectionFailed(reason) {
            pane.message = "Failed: " + ConnectionFailReason.toString(reason);
            if (reason === ConnectionFailReason.NoSecrets
                && pane.pskSupported(pane.pending)) {
                pane.showPassword = true;
                password.forceActiveFocus();
            }
        }

        function onConnectedChanged() {
            if (pane.pending?.connected) {
                pane.message = "Connected";
                pane.showPassword = false;
                password.text = "";
            }
        }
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

        onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
    }

    Repeater {
        model: pane.wifiOn ? pane.sortedNetworks : []

        ControlRow {
            required property var modelData

            label: String(modelData.name || "Hidden network")
            selected: modelData.connected ?? false
            detail: {
                if (modelData.connected)
                    return "[connected]";
                if (modelData.stateChanging)
                    return "...";
                const pct = Math.round(Number(modelData.signalStrength ?? 0) * 100);
                return (modelData.known ? "saved  " : "") + pct + "%";
            }
            enabled: !modelData.stateChanging && !!modelData.name

            onClicked: pane.selectNetwork(modelData)
        }
    }

    PaneNote {
        text: "Searching for networks..."
        visible: pane.wifiOn && pane.networks.length === 0
    }

    Rectangle {
        visible: pane.showPassword && pane.pendingName !== ""
        width: parent.width
        height: 30
        color: Theme.surface
        border.color: Theme.border
        border.width: 1

        TextInput {
            id: password

            anchors.fill: parent
            anchors.margins: 6
            color: Theme.fg
            font.family: Config.fontFamily
            font.pixelSize: Config.fontSize
            echoMode: TextInput.Password
            passwordCharacter: "*"
            clip: true
            inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData
                | Qt.ImhNoPredictiveText
            cursorDelegate: TextCursor { active: password.activeFocus }

            onAccepted: pane.submitPassword()
        }
    }

    ControlRow {
        visible: pane.showPassword && pane.pendingName !== ""
        primary: true
        label: "Connect to " + (pane.pendingName || "network")
        detail: pane.pending === null ? "out of range"
            : (password.text.length > 0 ? "↵" : "")
        enabled: password.text.length > 0 && pane.pending !== null

        onClicked: pane.submitPassword()
    }

    PaneNote {
        text: pane.message
        visible: pane.message !== ""
    }

    PaneHeader { text: "BLUETOOTH" }

    ControlRow {
        label: "Bluetooth"
        detail: !pane.adapter ? "no adapter" : (pane.btOn ? "[ON]" : "[OFF]")
        selected: pane.btOn
        enabled: pane.adapter !== null

        onClicked: pane.adapter.enabled = !pane.adapter.enabled
    }

    ControlRow {
        label: "Scan for devices"
        detail: (pane.adapter?.discovering ?? false) ? "[scanning]" : "start"
        selected: pane.adapter?.discovering ?? false
        enabled: pane.btOn

        onClicked: pane.adapter.discovering = !pane.adapter.discovering
    }

    Repeater {
        model: pane.btOn ? pane.btPaired : []

        ControlRow {
            required property var modelData

            label: String(modelData.name || modelData.address)
            selected: modelData.connected ?? false
            detail: modelData.connected ? "[connected]" : "connect"

            onClicked: {
                if (modelData.connected)
                    modelData.disconnect();
                else
                    modelData.connect();
            }
        }
    }

    PaneNote {
        text: "No paired devices"
        visible: pane.btOn && pane.btPaired.length === 0
    }

    PaneHeader {
        text: "NEARBY"
        visible: pane.btOn && pane.btNearby.length > 0
    }

    Repeater {
        model: pane.btOn ? pane.btNearby : []

        ControlRow {
            required property var modelData

            label: String(modelData.name || modelData.address)
            detail: "pair"

            //  Guarded: pair() is the documented call, but a device that
            //  does not expose it should do nothing rather than throw and
            //  take the pane down with it.
            onClicked: {
                if (typeof modelData.pair === "function")
                    modelData.pair();
                else
                    pane.message = "This device cannot be paired from here.";
            }
        }
    }
}
