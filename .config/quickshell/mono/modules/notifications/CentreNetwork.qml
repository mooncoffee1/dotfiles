//  mono :: control centre / wifi
//
//  Opens over the centre when you click the network tile.
//
//  Scanning is the entire cost of this panel, and it is tied to the
//  panel being up: closing it sets scannerEnabled false, so a shell
//  sitting idle is never waking the radio to refresh a list nobody is
//  looking at.
//
//  Quickshell ships no NetworkManager secret agent, so a secured network
//  that is not already saved cannot be joined by letting NM prompt for
//  the key - nothing would answer the prompt. connectWithPsk() hands it
//  over directly, which is the way round that.
//
//  Every call goes through call(), which checks the method is really
//  there. These arrived in the API one release at a time, and a build
//  without forget() should grey that out, not refuse to load the shell.

import QtQuick
import Quickshell
import Quickshell.Networking
import qs.config
import qs.components

Item {
    id: panel

    property bool shown: false

    visible: panel.shown

    readonly property var devices: Array.from(Networking.devices?.values ?? [])
    readonly property var wifi: panel.devices.find(d => d.type === DeviceType.Wifi) || null
    readonly property var wired: panel.devices.find(d => d.type === DeviceType.Wired) || null
    readonly property bool wifiOn: Networking.wifiEnabled && Networking.wifiHardwareEnabled
    readonly property bool scanning: panel.wifi?.scannerEnabled ?? false

    //  The network the key is being typed for, and whether this replaces
    //  one already saved.
    property var asking: null
    property bool replacing: false
    property string note: ""

    readonly property var networks: {
        const all = Array.from(panel.wifi?.networks?.values ?? []);
        return all.slice().sort((a, b) => {
            if ((a.connected ?? false) !== (b.connected ?? false))
                return a.connected ? -1 : 1;
            return (b.signalStrength ?? 0) - (a.signalStrength ?? 0);
        });
    }

    function open(): void {
        panel.note = "";
        panel.asking = null;
        panel.shown = true;
    }

    function close(): void {
        panel.shown = false;
        panel.asking = null;
        panel.note = "";
    }

    onShownChanged: panel.setScanner(panel.shown)
    onWifiChanged: panel.setScanner(panel.shown)
    Component.onDestruction: panel.setScanner(false)

    function setScanner(on: bool): void {
        try {
            if (panel.wifi)
                panel.wifi.scannerEnabled = on;
        } catch (e) {
            //  Older builds keep the list fresh themselves and have no
            //  such property. Nothing to do, and nothing worth saying.
        }
    }

    function call(obj, name): bool {
        if (!obj || typeof obj[name] !== "function")
            return false;
        obj[name]();
        return true;
    }

    function strengthOf(n): real {
        const s = n?.signalStrength;
        if (typeof s !== "number")
            return 0;
        return Math.max(0, Math.min(1, s > 1 ? s / 100 : s));
    }

    function isOpenNetwork(n): bool {
        const s = n?.security;
        return s !== undefined && s !== null && s === WifiSecurityType.None;
    }

    function stateOf(n): string {
        if (n?.stateChanging ?? false)
            return "working";
        if (n?.connected ?? false)
            return "connected";
        return (n?.known ?? false) ? "saved" : "";
    }

    function activate(n): void {
        panel.note = "";
        if (n?.connected) {
            panel.call(n, "disconnect");
            return;
        }
        if ((n?.known ?? false) || panel.isOpenNetwork(n)) {
            panel.call(n, "connect");
            return;
        }
        panel.askFor(n, false);
    }

    function askFor(n, replacing: bool): void {
        panel.note = "";
        panel.replacing = replacing;
        panel.asking = n;
        key.text = "";
        key.forceActiveFocus();
    }

    function forget(n): void {
        panel.note = "";
        if (!panel.call(n, "forget"))
            panel.note = "this build cannot forget a network - use nmtui";
    }

    function submit(): void {
        const n = panel.asking;
        if (!n)
            return;
        if (typeof n.connectWithPsk !== "function") {
            panel.note = "this build has no connectWithPsk - use nmtui";
            return;
        }
        //  Replacing a saved key means dropping the old one first:
        //  NetworkManager keeps using what it has and never asks.
        if (panel.replacing)
            panel.call(n, "forget");
        n.connectWithPsk(key.text);
        panel.asking = null;
        panel.replacing = false;
        key.text = "";
    }

    function toggleWifi(): void {
        try {
            Networking.wifiEnabled = !Networking.wifiEnabled;
            panel.note = "";
        } catch (e) {
            panel.note = "the radio cannot be switched from here on this build";
        }
    }

    //  Dimmed, with the centre still visible past the edges: this is
    //  something opened on top of the panel rather than a place you
    //  navigated to. Clicking the dim part backs out, as does escape and
    //  the button in the corner.
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.6)

        MouseArea {
            anchors.fill: parent
            onClicked: panel.close()
        }
    }

    Rectangle {
        id: card

        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        anchors.topMargin: 56
        anchors.bottomMargin: 56
        color: Theme.bg
        border.width: 1
        border.color: Theme.borderActive

        //  Stops a click inside the card reaching the dim part behind it.
        MouseArea {
            anchors.fill: parent
        }
    }

    //  ---- head --------------------------------------------------------
    Item {
        id: head

        anchors.top: card.top
        anchors.left: card.left
        anchors.right: card.right
        anchors.leftMargin: 16
        anchors.rightMargin: 20
        height: 46

        MonoText {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: "wifi"
            color: Theme.fgDim
            font.pixelSize: Config.fontSmall
            font.letterSpacing: 1
        }

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Action {
                label: panel.wifiOn ? "on" : "off"
                lit: panel.wifiOn
                onActivated: panel.toggleWifi()
            }

            Action {
                label: "back"
                onActivated: panel.close()
            }
        }
    }

    Rectangle {
        id: headRule

        anchors.top: head.bottom
        anchors.left: card.left
        anchors.right: card.right
        height: 1
        color: Theme.border
    }

    //  ---- the list ------------------------------------------------------
    Flickable {
        id: list

        anchors.top: headRule.bottom
        anchors.topMargin: 10
        anchors.bottom: foot.top
        anchors.bottomMargin: 10
        anchors.left: card.left
        anchors.leftMargin: 16
        anchors.right: card.right
        anchors.rightMargin: 20

        contentHeight: rows.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: rows

            width: list.width
            spacing: 0

            MonoText {
                text: panel.wifiOn ? (panel.networks.length === 0
                        ? "looking for networks" : "")
                    : "the radio is off"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
                visible: text !== ""
            }

            Repeater {
                model: panel.networks

                Item {
                    id: row

                    required property var modelData

                    readonly property bool here: row.modelData?.connected ?? false
                    readonly property bool known: row.modelData?.known ?? false

                    width: rows.width
                    height: 32

                    Rectangle {
                        anchors.fill: parent
                        color: touch.containsMouse ? Theme.surface : "transparent"
                    }

                    MonoText {
                        id: ssid

                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 140
                        elide: Text.ElideRight
                        text: String(row.modelData?.name ?? "")
                            + (panel.isOpenNetwork(row.modelData) ? "" : " #")
                        color: row.here ? Theme.fg : Theme.fgDim
                    }

                    MonoText {
                        id: mark

                        anchors.right: bars.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: panel.stateOf(row.modelData)
                        color: row.here ? Theme.good : Theme.fgFaint
                        font.pixelSize: Config.fontSmall
                    }

                    SegmentMeter {
                        id: bars

                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 56
                        value: panel.strengthOf(row.modelData)
                        fill: row.here ? Theme.fg : Theme.fgDim
                    }

                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: Theme.border
                    }

                    MouseArea {
                        id: touch

                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton

                        //  Left does the obvious thing for the state the
                        //  network is in. Right forgets a saved one, which
                        //  is the only other thing worth a gesture.
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton) {
                                if (row.known)
                                    panel.forget(row.modelData);
                                return;
                            }
                            panel.activate(row.modelData);
                        }
                    }
                }
            }
        }
    }

    ScrollRail {
        anchors.right: card.right
        anchors.rightMargin: 4
        anchors.top: list.top
        anchors.bottom: list.bottom
        target: list
    }

    //  ---- the key, and anything that went wrong ---------------------------
    Column {
        id: foot

        anchors.bottom: card.bottom
        anchors.bottomMargin: 14
        anchors.left: card.left
        anchors.leftMargin: 16
        anchors.right: card.right
        anchors.rightMargin: 20
        spacing: 6

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.border
            visible: panel.asking !== null || panel.note !== ""
        }

        MonoText {
            width: parent.width
            wrapMode: Text.Wrap
            text: panel.note
            color: Theme.bad
            font.pixelSize: Config.fontSmall
            visible: panel.note !== ""
        }

        MonoText {
            width: parent.width
            elide: Text.ElideRight
            text: panel.replacing
                ? "new key for " + String(panel.asking?.name ?? "")
                : "key for " + String(panel.asking?.name ?? "")
            color: Theme.fgDim
            font.pixelSize: Config.fontSmall
            visible: panel.asking !== null
        }

        Item {
            width: parent.width
            height: 26
            visible: panel.asking !== null

            Rectangle {
                anchors.fill: parent
                color: "transparent"
                border.width: 1
                border.color: key.activeFocus ? Theme.borderActive : Theme.border
            }

            TextInput {
                id: key

                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                verticalAlignment: TextInput.AlignVCenter
                echoMode: TextInput.Password
                passwordCharacter: "*"
                passwordMaskDelay: 0
                color: Theme.fg
                font.family: Config.fontFamily
                font.pixelSize: Config.fontSize
                selectByMouse: true
                clip: true

                onAccepted: panel.submit()
                Keys.onEscapePressed: panel.asking = null
            }
        }

        Row {
            spacing: 6
            visible: panel.asking !== null

            Action {
                label: "join"
                dim: key.text.length === 0
                onActivated: panel.submit()
            }

            Action {
                label: "cancel"
                onActivated: panel.asking = null
            }
        }
    }
}
