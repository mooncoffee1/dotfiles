import QtQuick
import QtQml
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
    onClicked: popup.toggle()
    MonoText {
        text: root.connected ? "NET" : root.wifiOn || root.btOn ? "NET~" : "NET-"
        color: root.connected || root.btOn ? Theme.fgDim : Theme.fgFaint
        font.pixelSize: Config.fontSmall
    }
    // No explicit wireless scan is requested while the popup is closed.
    Binding {
        target: root.wifi
        property: "scannerEnabled"
        value: popup.visible && root.wifiOn
        when: root.wifi !== null
    }
    ControlPopup {
        id: popup
        anchorItem: root
        panelWidth: 280
        //  The SSID, not the network object. A scan replaces every object
        //  in the list, so a held reference goes null underneath you - and
        //  that was taking the password field away mid-typing. Resolving
        //  from the live list by name instead means a rescan cannot lose
        //  your place, and connectWithPsk always runs on the current object.
        property string pendingName: ""
        readonly property var pending: popup.pendingName === "" ? null
            : (root.networks.find(n => n && n.name === popup.pendingName) || null)
        property bool showPassword: false
        property string message: ""
        //  execDetached fails silently when the binary is missing, so these
        //  rows looked broken rather than absent. Checked once at startup.
        property bool hasNmEditor: false
        property bool hasBlueman: false

        Process {
            running: true
            command: ["sh", "-c",
                "command -v nm-connection-editor >/dev/null && echo nm; "
                + "command -v blueman-manager >/dev/null && echo bm; true"]

            stdout: StdioCollector {
                id: toolsOut

                onStreamFinished: {
                    const seen = String(toolsOut.text);
                    popup.hasNmEditor = seen.indexOf("nm") >= 0;
                    popup.hasBlueman = seen.indexOf("bm") >= 0;
                }
            }
        }

        function pskSupported(n): bool {
            return n && [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(n.security);
        }
        function selectNetwork(n): void {
            pendingName = String(n?.name ?? "");
            showPassword = false;
            password.text = "";
            message = "";
            if (n.connected) { n.disconnect(); return; }
            if (n.known || n.security === WifiSecurityType.Open || n.security === WifiSecurityType.Owe) {
                n.connect();
            } else if (pskSupported(n)) {
                showPassword = true;
                password.forceActiveFocus();
            } else {
                message = "Use network settings for this security type.";
            }
        }
        function submitPassword(): void {
            if (!pending || !pskSupported(pending) || !password.text.length) return;
            const secret = password.text;
            password.text = "";
            showPassword = false;
            message = "Connecting…";
            pending.connectWithPsk(secret);
        }
        onVisibleChanged: {
            if (!visible) { pendingName = ""; showPassword = false; password.text = ""; message = ""; }
        }
        Connections {
            target: popup.pending
            function onConnectionFailed(reason) {
                popup.message = "Connection failed: " + ConnectionFailReason.toString(reason);
                if (reason === ConnectionFailReason.NoSecrets && popup.pskSupported(popup.pending)) {
                    popup.showPassword = true;
                    password.forceActiveFocus();
                }
            }
            function onConnectedChanged() {
                if (popup.pending?.connected) { popup.message = "Connected"; popup.showPassword = false; password.text = ""; }
            }
        }
        MonoText { text: "CONNECTIVITY"; color: Theme.fgDim; font.pixelSize: Config.fontSmall }
        ControlRow {
            label: "Wi-Fi"
            detail: !root.nmAvailable ? "N/A" : !Networking.wifiHardwareEnabled ? "BLOCKED" : root.wifiOn ? "ON" : "OFF"
            enabled: root.nmAvailable && Networking.wifiHardwareEnabled
            onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
        }
        Flickable {
            visible: root.wifiOn
            width: parent.width
            height: Math.min(wifiList.implicitHeight, 140)
            contentWidth: width
            contentHeight: wifiList.implicitHeight
            clip: true
            Column {
                id: wifiList
                width: parent.width
                Repeater {
                    model: popup.visible && root.wifiOn ? root.networks : []
                    ControlRow {
                        required property var modelData
                        label: modelData.name || "Hidden network"
                        selected: modelData.connected
                        detail: selected ? "ACTIVE" : modelData.stateChanging ? "WAIT" : Math.round(modelData.signalStrength * 100) + "%"
                        enabled: !modelData.stateChanging && !!modelData.name
                        onClicked: popup.selectNetwork(modelData)
                    }
                }
                MonoText { visible: root.networks.length === 0; text: "Searching for networks…"; color: Theme.fgFaint }
            }
        }
        Rectangle {
            visible: popup.showPassword && popup.pendingName !== ""
            width: parent.width
            height: 30
            color: Theme.surface
            border.color: Theme.border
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
                inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                cursorDelegate: TextCursor { active: password.activeFocus }
                onAccepted: popup.submitPassword()
                Keys.onEscapePressed: popup.close()
            }
        }
        ControlRow { visible: popup.showPassword && popup.pendingName !== ""; primary: true; label: "Connect to " + (popup.pendingName || "network"); detail: popup.pending === null ? "out of range" : (password.text.length > 0 ? "\u21b5" : ""); enabled: password.text.length > 0 && popup.pending !== null; onClicked: popup.submitPassword() }
        MonoText { visible: popup.message !== ""; width: parent.width; wrapMode: Text.Wrap; text: popup.message; color: Theme.fgDim; font.pixelSize: Config.fontSmall }
        ControlRow {
            label: "Bluetooth"
            detail: !root.adapter ? "N/A" : root.btOn ? "ON" : "OFF"
            enabled: root.adapter !== null
            onClicked: root.adapter.enabled = !root.adapter.enabled
        }
        Flickable {
            visible: root.btOn
            width: parent.width
            height: Math.min(btList.implicitHeight, 112)
            contentWidth: width
            contentHeight: btList.implicitHeight
            clip: true
            Column {
                id: btList
                width: parent.width
                Repeater {
                    id: pairedRepeater
                    model: popup.visible && root.btOn ? Array.from(root.adapter?.devices?.values ?? []).filter(d => d.paired || d.connected) : []
                    ControlRow {
                        required property var modelData
                        label: modelData.name || modelData.address
                        selected: modelData.connected
                        detail: selected ? "ACTIVE" : "CONNECT"
                        onClicked: { if (modelData.connected) modelData.disconnect(); else modelData.connect(); }
                    }
                }
                MonoText { visible: pairedRepeater.count === 0; text: "No paired devices"; color: Theme.fgFaint }
            }
        }
        ControlRow {
            label: root.wifiOn || root.btOn ? "Disable Wi-Fi + Bluetooth" : "Enable Wi-Fi + Bluetooth"
            enabled: root.nmAvailable || root.adapter !== null
            onClicked: {
                const turnOn = !(root.wifiOn || root.btOn);
                if (root.nmAvailable && Networking.wifiHardwareEnabled) Networking.wifiEnabled = turnOn;
                if (root.adapter) root.adapter.enabled = turnOn;
            }
        }
        ControlRow { label: "Network settings"; detail: popup.hasNmEditor ? ">" : "install network-manager-applet"; enabled: popup.hasNmEditor; onClicked: { popup.close(); Quickshell.execDetached(["nm-connection-editor"]); } }
        ControlRow { label: "Bluetooth pairing"; detail: popup.hasBlueman ? ">" : "install blueman"; enabled: popup.hasBlueman; onClicked: { popup.close(); Quickshell.execDetached(["blueman-manager"]); } }
    }
}
