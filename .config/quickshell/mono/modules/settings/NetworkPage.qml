//  mono :: settings / network
//
//  What nm-applet and nm-connection-editor were for.
//
//  Quickshell ships no NetworkManager secret agent, so connect() on a
//  network nobody has saved comes back asking for a password and nothing
//  appears to ask you for one. connectWithPsk() is the way round that:
//  try connect() first, and only put the field up when it is refused.
//
//  Every call is guarded on typeof. The networking API has grown method
//  by method across Quickshell releases, and a missing one should grey a
//  row out rather than take the shell down on load.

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

    //  Strongest first, with whatever is connected pinned to the top so
    //  it does not wander down the list as the signal moves.
    readonly property var networks: {
        const all = Array.from(page.wifi?.networks?.values ?? []);
        return all.slice().sort((a, b) => {
            if ((a.connected ?? false) !== (b.connected ?? false))
                return a.connected ? -1 : 1;
            return (b.signalStrength ?? 0) - (a.signalStrength ?? 0);
        });
    }

    //  Nothing populates the network list on its own: the scanner is off
    //  until something asks for it, which is why this page showed only
    //  the network already in use. On while the page is on screen, off
    //  with it - a scan running behind a closed window is just radio.
    Component.onCompleted: page.setScanner(true)
    Component.onDestruction: page.setScanner(false)

    function setScanner(on: bool): void {
        try {
            if (page.wifi)
                page.wifi.scannerEnabled = on;
        } catch (e) {
            //  Older builds populate the list themselves and have no
            //  such property. Nothing to do, and nothing worth saying.
        }
    }

    //  The device can appear after the page does.
    onWifiChanged: if (page.wifi) page.setScanner(true)

    //  The network currently waiting for a password, or null.
    property var asking: null
    property string askError: ""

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

    function securityOf(n): string {
        const s = n?.security;
        if (s === undefined || s === null)
            return "";
        return s === WifiSecurityType.None ? "open" : "secured";
    }

    function activate(n): void {
        page.askError = "";
        if (n?.connected) {
            page.call(n, "disconnect");
            return;
        }
        //  Saved, or open: connect() is enough and the backend has the
        //  secret already. Unsaved and secured needs the field.
        if ((n?.known ?? false) || page.securityOf(n) === "open") {
            page.call(n, "connect");
            return;
        }
        page.asking = n;
    }

    function submitPsk(text: string): void {
        const n = page.asking;
        if (!n)
            return;
        if (typeof n.connectWithPsk !== "function") {
            page.askError = "this build has no connectWithPsk - use nmtui";
            return;
        }
        n.connectWithPsk(text);
        page.asking = null;
    }

    function toggleWifi(): void {
        try {
            Networking.wifiEnabled = !Networking.wifiEnabled;
        } catch (e) {
            page.askError = "wifi cannot be switched from here on this build";
        }
    }

    //  ---- one network ------------------------------------------------------
    component NetworkRow: Rectangle {
        id: row

        required property var net

        readonly property bool busy: row.net?.stateChanging ?? false
        readonly property bool here: row.net?.connected ?? false

        width: parent ? parent.width : 0
        height: 30
        color: hover.containsMouse ? Theme.surface : "transparent"

        MonoText {
            id: mark

            x: 2
            anchors.verticalCenter: parent.verticalCenter
            text: row.here ? ">" : " "
            color: Theme.fg
            font.family: Config.fontMono
            font.letterSpacing: 0
        }

        MonoText {
            id: label

            anchors.left: mark.right
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            width: row.width - 300
            elide: Text.ElideRight
            text: String(row.net?.name ?? "hidden network")
            color: row.here ? Theme.fg : Theme.fgDim
        }

        MonoText {
            id: tags

            anchors.right: meter.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: {
                if (row.busy)
                    return "working";
                const bits = [];
                if (row.net?.known ?? false)
                    bits.push("saved");
                const sec = page.securityOf(row.net);
                if (sec === "open")
                    bits.push("open");
                return bits.join("  ·  ");
            }
            color: Theme.fgFaint
            font.pixelSize: Config.fontSmall
        }

        SegmentMeter {
            id: meter

            anchors.right: parent.right
            anchors.rightMargin: 2
            anchors.verticalCenter: parent.verticalCenter
            width: 150
            value: page.strengthOf(row.net)
            label: ""
            fill: row.here ? Theme.fg : Theme.fgDim
        }

        MouseArea {
            id: hover

            anchors.fill: parent
            hoverEnabled: true

            onClicked: page.activate(row.net)
        }
    }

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
            spacing: 22

            MonoText {
                width: parent.width
                wrapMode: Text.Wrap
                text: "networkmanager is not the active backend - nothing here can do anything"
                color: Theme.urgent
                font.pixelSize: Config.fontSmall
                visible: !page.nmAvailable
            }

            //  ---- wired ---------------------------------------------------
            Column {
                width: parent.width
                spacing: 2
                visible: page.wired !== null

                MonoText {
                    text: "wired"
                    color: Theme.fgDim
                    font.letterSpacing: 1
                }

                InfoRow {
                    key: "state"
                    value: (page.wired?.connected ?? false) ? "connected" : "not connected"
                }
            }

            //  ---- wifi ----------------------------------------------------
            Item {
                width: parent.width
                height: wifiHeading.implicitHeight

                MonoText {
                    id: wifiHeading

                    text: "wifi"
                    color: Theme.fgDim
                    font.letterSpacing: 1
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: wifiToggle.implicitWidth + 18
                    implicitHeight: 24
                    color: page.wifiOn ? Theme.fg : (toggleHover.containsMouse ? Theme.surface : "transparent")
                    border.width: 1
                    border.color: page.wifiOn ? Theme.fg : Theme.border

                    MonoText {
                        id: wifiToggle

                        anchors.centerIn: parent
                        text: page.wifiOn ? "on" : "off"
                        color: page.wifiOn ? Theme.bg : Theme.fgDim
                        font.pixelSize: Config.fontSmall
                        font.letterSpacing: 1
                    }

                    MouseArea {
                        id: toggleHover

                        anchors.fill: parent
                        hoverEnabled: true

                        onClicked: page.toggleWifi()
                    }
                }
            }

            MonoText {
                width: parent.width
                text: !Networking.wifiHardwareEnabled
                    ? "the hardware switch is off"
                    : "wifi is off"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
                visible: page.nmAvailable && !page.wifiOn
            }

            //  ---- password ------------------------------------------------
            Rectangle {
                width: parent.width
                implicitHeight: 64
                visible: page.asking !== null
                color: Theme.surface
                border.width: 1
                border.color: Theme.border

                Column {
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 28
                    spacing: 6

                    MonoText {
                        text: "password for " + String(page.asking?.name ?? "")
                        color: Theme.fgDim
                        font.pixelSize: Config.fontSmall
                    }

                    Item {
                        width: parent.width
                        height: 20

                        TextInput {
                            id: psk

                            anchors.left: parent.left
                            anchors.right: cancel.left
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            color: Theme.fg
                            font.family: Config.fontFamily
                            font.pixelSize: Config.fontSize
                            echoMode: TextInput.Password
                            selectByMouse: true
                            clip: true

                            //  Focus follows the prompt appearing, so the
                            //  password goes where you are already typing.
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

                        MonoText {
                            id: cancel

                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: "enter to join  ·  esc to cancel"
                            color: Theme.fgFaint
                            font.pixelSize: Config.fontSmall
                        }
                    }
                }
            }

            MonoText {
                width: parent.width
                wrapMode: Text.Wrap
                text: page.askError
                color: Theme.urgent
                font.pixelSize: Config.fontSmall
                visible: page.askError !== ""
            }

            //  ---- the list --------------------------------------------------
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
                text: "nothing in range"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
                visible: page.wifiOn && page.networks.length === 0
            }

            MonoText {
                width: parent.width
                wrapMode: Text.Wrap
                text: "click joins or leaves  ·  saved networks need no password"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }
    }
}
