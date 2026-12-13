//  mono :: settings / network
//
//  What nm-applet and nm-connection-editor were for.
//
//  Quickshell ships no NetworkManager secret agent, so connect() on a
//  network nobody has saved comes back refused with nothing on screen
//  asking for a password. connectWithPsk() is the way round that: try
//  connect() first, and only put the field up when it is needed.
//
//  Every call is guarded on typeof. The networking API has grown method
//  by method across Quickshell releases, and a missing one should grey a
//  button out rather than take the shell down on load.

import QtQuick
import Quickshell
import Quickshell.Networking
import qs.config
import qs.components

Item {
    id: page

    readonly property bool nmAvailable: Networking.backend === NetworkBackendType.NetworkManager
    readonly property var devices: Array.from(Networking.devices?.values ?? [])
    readonly property var wifi: page.devices.find(d => d.type === DeviceType.Wifi) || null
    readonly property var wired: page.devices.find(d => d.type === DeviceType.Wired) || null

    readonly property bool wifiOn: page.nmAvailable
        && Networking.wifiEnabled
        && Networking.wifiHardwareEnabled

    //  Nothing populates the list on its own: the scanner is off until
    //  something asks for it, which is why this page showed only the
    //  network already in use. On while the page is open, off with it -
    //  a scan running behind a closed panel is just radio.
    Component.onCompleted: page.setScanner(true)
    Component.onDestruction: page.setScanner(false)

    onWifiChanged: if (page.wifi) page.setScanner(true)

    function setScanner(on: bool): void {
        try {
            if (page.wifi)
                page.wifi.scannerEnabled = on;
        } catch (e) {
            //  Older builds populate the list themselves and have no such
            //  property. Nothing to do, and nothing worth saying.
        }
    }

    readonly property var networks: {
        const all = Array.from(page.wifi?.networks?.values ?? []);
        return all.slice().sort((a, b) => {
            if ((a.connected ?? false) !== (b.connected ?? false))
                return a.connected ? -1 : 1;
            return (b.signalStrength ?? 0) - (a.signalStrength ?? 0);
        });
    }

    //  The network the password field is for, and whether this is a
    //  fresh join or a replacement for one that is already saved.
    property var asking: null
    property bool replacing: false
    property bool reveal: false
    property string note: ""

    //  Which row has its actions open. Hovering shows them too, but on a
    //  panel this narrow a click to pin them is easier to aim at.
    property var opened: null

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

    function isOpen(n): bool {
        const s = n?.security;
        return s !== undefined && s !== null && s === WifiSecurityType.None;
    }

    function activate(n): void {
        page.note = "";
        if (n?.connected) {
            page.call(n, "disconnect");
            return;
        }
        if ((n?.known ?? false) || page.isOpen(n)) {
            page.call(n, "connect");
            return;
        }
        page.askFor(n, false);
    }

    function askFor(n, replacing: bool): void {
        page.note = "";
        page.reveal = false;
        page.replacing = replacing;
        page.asking = n;
    }

    function forget(n): void {
        page.note = "";
        if (!page.call(n, "forget"))
            page.note = "this build cannot forget a network - use nmtui";
        page.opened = null;
    }

    function submitPsk(text: string): void {
        const n = page.asking;
        if (!n)
            return;
        if (typeof n.connectWithPsk !== "function") {
            page.note = "this build has no connectWithPsk - use nmtui";
            return;
        }
        //  Replacing a saved password means dropping the old one first:
        //  NetworkManager keeps using what it has and never asks.
        if (page.replacing)
            page.call(n, "forget");
        n.connectWithPsk(text);
        page.asking = null;
        page.replacing = false;
    }

    function toggleWifi(): void {
        try {
            Networking.wifiEnabled = !Networking.wifiEnabled;
            page.note = "";
        } catch (e) {
            page.note = "wifi cannot be switched from here on this build";
        }
    }

    component NetworkRow: Rectangle {
        id: row

        required property var net

        readonly property bool here: row.net?.connected ?? false
        readonly property bool known: row.net?.known ?? false
        readonly property bool busy: row.net?.stateChanging ?? false
        readonly property bool expanded: page.opened === row.net

        width: parent ? parent.width : 0
        implicitHeight: row.expanded ? 58 : 32
        height: implicitHeight
        color: hover.hovered || row.expanded ? Theme.surface : "transparent"

        HoverHandler { id: hover }

        MonoText {
            id: mark

            x: 2
            y: 8
            text: row.here ? ">" : " "
            color: Theme.fg
            font.family: Config.fontMono
            font.letterSpacing: 0
        }

        MonoText {
            id: label

            anchors.left: mark.right
            anchors.leftMargin: 10
            anchors.right: meter.left
            anchors.rightMargin: 10
            y: 8
            elide: Text.ElideRight
            text: String(row.net?.name ?? "hidden network")
            color: row.here ? Theme.fg : Theme.fgDim
        }

        SegmentMeter {
            id: meter

            anchors.right: parent.right
            anchors.rightMargin: 2
            y: 8
            width: Math.max(70, row.width * 0.28)
            value: page.strengthOf(row.net)
            label: ""
            fill: row.here ? Theme.fg : Theme.fgDim
        }

        MonoText {
            anchors.left: label.left
            anchors.top: label.bottom
            text: {
                if (row.busy)
                    return "working";
                const bits = [];
                if (row.here)
                    bits.push("connected");
                if (row.known)
                    bits.push("saved");
                if (page.isOpen(row.net))
                    bits.push("open");
                return bits.join("  ·  ");
            }
            color: Theme.fgFaint
            font.pixelSize: Config.fontSmall
            visible: !row.expanded && text !== ""
        }

        Row {
            anchors.left: label.left
            anchors.top: label.bottom
            anchors.topMargin: 4
            spacing: 6
            visible: row.expanded

            Action {
                label: row.here ? "disconnect" : "connect"
                onActivated: page.activate(row.net)
            }

            Action {
                label: row.known ? "change password" : "password"
                dim: page.isOpen(row.net)
                onActivated: page.askFor(row.net, row.known)
            }

            Action {
                label: "forget"
                dim: !row.known
                onActivated: page.forget(row.net)
            }
        }

        MouseArea {
            anchors.fill: parent
            //  Only the strip the buttons are not in, so a click meant
            //  for "forget" does not also fold the row shut.
            anchors.topMargin: 0
            anchors.bottomMargin: row.expanded ? 26 : 0
            acceptedButtons: Qt.LeftButton | Qt.RightButton

            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    page.activate(row.net);
                    return;
                }
                page.opened = row.expanded ? null : row.net;
            }
        }
    }

    Flickable {
        id: flick

        anchors.fill: parent
        contentHeight: body.implicitHeight + 48
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: body

            x: 16
            y: 18
            width: parent.width - 36
            spacing: 16

            MonoText {
                width: parent.width
                wrapMode: Text.Wrap
                text: "networkmanager is not the active backend - nothing here can do anything"
                color: Theme.urgent
                font.pixelSize: Config.fontSmall
                visible: !page.nmAvailable
            }

            Column {
                width: parent.width
                spacing: 2
                visible: page.wired !== null

                SectionHead { text: "wired" }

                InfoRow {
                    key: "state"
                    value: (page.wired?.connected ?? false) ? "connected" : "not connected"
                }
            }

            Item {
                width: parent.width
                height: wifiHeading.implicitHeight

                SectionHead {
                    id: wifiHeading

                    anchors.left: parent.left
                    anchors.right: wifiHeadingRight.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: "wifi"
                }

                Action {
                    id: wifiHeadingRight

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    label: page.wifiOn ? "on" : "off"
                    lit: page.wifiOn
                    onActivated: page.toggleWifi()
                }
            }

            MonoText {
                width: parent.width
                text: !Networking.wifiHardwareEnabled ? "the hardware switch is off" : "wifi is off"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
                visible: page.nmAvailable && !page.wifiOn
            }

            //  ---- password ------------------------------------------------
            Rectangle {
                width: parent.width
                implicitHeight: pskBody.implicitHeight + 24
                visible: page.asking !== null
                color: Theme.surface
                border.width: 1
                border.color: Theme.border

                Column {
                    id: pskBody

                    x: 12
                    y: 12
                    width: parent.width - 24
                    spacing: 6

                    MonoText {
                        width: parent.width
                        elide: Text.ElideRight
                        text: (page.replacing ? "new password for " : "password for ")
                            + String(page.asking?.name ?? "")
                        color: Theme.fgDim
                        font.pixelSize: Config.fontSmall
                    }

                    Item {
                        width: parent.width
                        height: 22

                        TextInput {
                            id: psk

                            anchors.left: parent.left
                            anchors.right: revealButton.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            color: Theme.fg
                            font.family: Config.fontMono
                            font.pixelSize: Config.fontSize
                            font.letterSpacing: 0
                            selectByMouse: true
                            clip: true

                            //  Asterisks rather than the platform bullet,
                            //  and no delay: the "show the last letter you
                            //  typed" behaviour puts the password on screen
                            //  a character at a time.
                            echoMode: page.reveal ? TextInput.Normal : TextInput.Password
                            passwordCharacter: "*"
                            passwordMaskDelay: 0

                            Connections {
                                target: page

                                function onAskingChanged() {
                                    psk.text = "";
                                    if (page.asking)
                                        psk.forceActiveFocus();
                                }
                            }

                            onAccepted: page.submitPsk(psk.text)
                            Keys.onEscapePressed: page.asking = null
                        }

                        Action {
                            id: revealButton

                            anchors.right: joinButton.left
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            label: page.reveal ? "hide" : "show"
                            lit: page.reveal
                            onActivated: {
                                page.reveal = !page.reveal;
                                psk.forceActiveFocus();
                            }
                        }

                        Action {
                            id: joinButton

                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            label: "join"
                            onActivated: page.submitPsk(psk.text)
                        }
                    }

                    MonoText {
                        text: "enter to join  ·  esc to cancel"
                        color: Theme.fgFaint
                        font.pixelSize: Config.fontSmall
                    }
                }
            }

            MonoText {
                width: parent.width
                wrapMode: Text.Wrap
                text: page.note
                color: Theme.urgent
                font.pixelSize: Config.fontSmall
                visible: page.note !== ""
            }

            Column {
                width: parent.width
                spacing: 0
                visible: page.wifiOn

                Repeater {
                    model: page.networks

                    NetworkRow {
                        required property var modelData

                        net: modelData
                    }
                }
            }

            MonoText {
                text: "nothing in range yet"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
                visible: page.wifiOn && page.networks.length === 0
            }

            MonoText {
                width: parent.width
                wrapMode: Text.Wrap
                text: "click a network for its buttons  ·  right click joins or leaves"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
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
