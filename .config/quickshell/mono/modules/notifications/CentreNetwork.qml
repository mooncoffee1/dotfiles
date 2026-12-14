//  mono :: control centre / wifi
//
//  Built the way the device picker is built, because it is the same kind
//  of thing: a card over the centre, type to narrow, up and down to
//  move, enter to take it, escape to leave. The field holds focus the
//  whole time it is up - that is what makes escape work here rather than
//  closing the centre underneath it.
//
//  Scanning is the entire cost of this card and it is tied to the card
//  being up. Closing it sets scannerEnabled false, so an idle shell is
//  never waking the radio to refresh a list nobody is reading.
//
//  Quickshell ships no NetworkManager secret agent, so a secured network
//  that is not already saved cannot be joined by letting NM prompt for
//  the key - nothing would answer. connectWithPsk() hands it over
//  directly, which is the way round that. The same field asks for it:
//  it switches to a masked one rather than opening a second card.
//
//  Every call goes through call(), which checks the method is really
//  there. These arrived in the API one release at a time, and a build
//  without forget() should grey that out, not refuse to load the shell.

import QtQuick
import Quickshell
import Quickshell.Networking
import qs.config
import "../../components/Navigation.js" as Nav
import qs.components

Item {
    id: panel

    property bool shown: false

    property string filter: ""
    property int index: 0
    property string note: ""

    //  The network the key is being typed for, and whether this replaces
    //  one already saved.
    property var asking: null
    property bool replacing: false

    visible: panel.shown
    z: 10

    readonly property var devices: Array.from(Networking.devices?.values ?? [])
    readonly property var wifi: panel.devices.find(d => d.type === DeviceType.Wifi) || null
    readonly property bool wifiOn: Networking.wifiEnabled && Networking.wifiHardwareEnabled

    readonly property var networks: {
        if (!panel.shown) return [];
        const all = Array.from(panel.wifi?.networks?.values ?? []);
        return all.slice().sort((a, b) => {
            if ((a.connected ?? false) !== (b.connected ?? false))
                return a.connected ? -1 : 1;
            return (b.signalStrength ?? 0) - (a.signalStrength ?? 0);
        });
    }

    readonly property var shownNetworks: {
        const needle = panel.filter.toLowerCase().trim();
        if (needle === "" || panel.asking !== null)
            return panel.networks;
        return panel.networks.filter(n =>
            String(n?.name ?? "").toLowerCase().indexOf(needle) >= 0);
    }

    function open(): void {
        panel.note = "";
        panel.asking = null;
        panel.filter = "";
        panel.index = 0;
        panel.shown = true;
    }

    function close(): void {
        panel.shown = false;
        panel.asking = null;
        panel.note = "";
    }

    onShownChanged: panel.setScanner(panel.shown)
    onWifiChanged: panel.setScanner(panel.shown)
    onWifiOnChanged: panel.setScanner(panel.shown)
    onFilterChanged: panel.index = 0
    onShownNetworksChanged: panel.index = Math.max(0, Math.min(panel.index, panel.shownNetworks.length - 1))
    //  A shell reload destroys this card without closing it, and the
    //  radio carries on scanning for a card that no longer exists. So
    //  the state is cleared on the way in as well as on the way out.
    Component.onCompleted: panel.setScanner(false)
    Component.onDestruction: panel.setScanner(false)

    // Track the device this panel asked to scan, not an unrelated adapter.
    property var scanOwner: null
    function setScanner(on: bool): void {
        const next = on && panel.wifiOn ? panel.wifi : null;
        try {
            if (panel.scanOwner && panel.scanOwner !== next)
                panel.scanOwner.scannerEnabled = false;
            if (panel.scanOwner !== next) {
                panel.scanOwner = next;
                if (next) next.scannerEnabled = true;
            }
        } catch (e) {
            console.warn("mono scan control:", e);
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

    function move(delta: int): void {
        const n = panel.shownNetworks.length;
        if (n === 0)
            return;
        panel.index = ((panel.index + delta) % n + n) % n;
    }

    function take(): void {
        const list = panel.shownNetworks;
        if (panel.index < 0 || panel.index >= list.length)
            return;
        panel.activate(list[panel.index]);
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
        field.text = "";
        field.forceActiveFocus();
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
        n.connectWithPsk(field.text);
        panel.asking = null;
        panel.replacing = false;
        field.text = "";
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        opacity: 1

        MouseArea {
            anchors.fill: parent
            onClicked: panel.close()
        }
    }

    Rectangle {
        id: card

        anchors.fill: parent
        anchors.margins: 12
        color: Theme.bg
        border.width: 1
        border.color: Theme.border

        MonoHeader {
            id: head
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 1
            title: "control center / wifi"
            detail: panel.asking !== null ? String(panel.asking?.name ?? "") : panel.wifiOn ? panel.shownNetworks.length + " of " + panel.networks.length : "radio off"
            onBack: panel.close()
        }

        MonoDivider {
            id: headLine

            anchors.top: head.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 1
            anchors.rightMargin: 1
            height: 1
            color: Theme.border
        }

        //  ---- one field, two jobs -------------------------------------
        Item {
            id: searchRow

            anchors.top: headLine.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 1
            anchors.rightMargin: 1
            height: 40

            MonoText {
                id: caret

                x: 15
                anchors.verticalCenter: parent.verticalCenter
                text: panel.asking !== null ? "key >" : ">"
                color: Theme.fgFaint
                font.family: Config.fontMono
                font.letterSpacing: 0
            }

            MonoInput {
                id: field

                anchors.left: caret.right
                anchors.leftMargin: 10
                anchors.right: parent.right
                anchors.rightMargin: 15
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.fg
                font.family: Config.fontFamily
                font.pixelSize: Config.fontSize
                selectByMouse: true
                clip: true

                //  Masked while it is asking for a key, plain while it is
                //  narrowing the list.
                echoMode: panel.asking !== null ? TextInput.Password : TextInput.Normal
                passwordCharacter: "*"
                passwordMaskDelay: 0

                onTextChanged: {
                    if (panel.asking === null)
                        panel.filter = field.text;
                }

                Keys.onEscapePressed: {
                    if (panel.asking !== null) {
                        panel.asking = null;
                        field.text = "";
                    } else {
                        panel.close();
                    }
                }

                Keys.onUpPressed: panel.move(-1)
                Keys.onDownPressed: panel.move(1)
                Keys.onReturnPressed: panel.asking !== null ? panel.submit() : panel.take()
                Keys.onEnterPressed: panel.asking !== null ? panel.submit() : panel.take()
                Keys.onPressed: event => { if (panel.asking !== null && (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown || event.key === Qt.Key_Home || event.key === Qt.Key_End || event.key === Qt.Key_N || event.key === Qt.Key_P)) return; Nav.handle(event, delta => panel.move(delta), () => field.clear(), () => panel.index = 0, () => panel.index = Math.max(0, panel.shownNetworks.length - 1), () => field.forceActiveFocus()); }

                Connections {
                    target: panel

                    function onShownChanged() {
                        if (panel.shown) {
                            field.text = "";
                            field.forceActiveFocus();
                        }
                    }
                }

                MonoText {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: panel.asking !== null
                        ? (panel.replacing ? "new key for " : "key for ")
                            + String(panel.asking?.name ?? "")
                        : "search"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                    visible: field.text === "" && panel.asking !== null && !field.activeFocus
                }
            }
        }

        MonoDivider {
            id: searchLine

            anchors.top: searchRow.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 1
            anchors.rightMargin: 1
            height: 1
            color: Theme.border
        }

        //  ---- the list ------------------------------------------------
        ListView {
            id: list

            anchors.top: searchLine.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: foot.top
            anchors.margins: 1
            clip: true
            model: panel.shownNetworks
            currentIndex: panel.index
            highlightMoveDuration: 0
            boundsBehavior: Flickable.StopAtBounds

            onCurrentIndexChanged: list.positionViewAtIndex(list.currentIndex, ListView.Contain)

            delegate: MonoListRow {
                id: row

                required property var modelData
                required property int index

                readonly property bool here: row.modelData?.connected ?? false
                readonly property bool known: row.modelData?.known ?? false

                width: list.width
                height: Config.launcherRowHeight
                selected: row.index === panel.index
                terminal: true
                hovered: pick.containsMouse

                MonoText {
                    id: tick

                    x: row.contentInset
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.here ? Config.markOn : Config.markOff
                    color: row.ink
                    font.family: Config.fontMono
                    font.letterSpacing: 0
                }

                MonoText {
                    anchors.left: tick.right
                    anchors.leftMargin: 10
                    anchors.right: mark.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: String(row.modelData?.name ?? "")
                        + (panel.isOpenNetwork(row.modelData) ? "" : "  #")
                    color: row.ink
                }

                MonoText {
                    id: mark

                    anchors.right: bars.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: panel.stateOf(row.modelData)
                    color: row.detailInk
                    font.pixelSize: Config.fontSmall
                }

                SegmentMeter {
                    id: bars

                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: 56
                    value: panel.strengthOf(row.modelData)
                    fill: row.ink
                    track: row.selected ? Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.48) : Theme.fgFaint
                    brackets: row.detailInk
                }

                MouseArea {
                    id: pick

                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton

                    onClicked: mouse => {
                        panel.index = row.index;
                        if (mouse.button === Qt.RightButton) {
                            if (row.known)
                                panel.forget(row.modelData);
                            return;
                        }
                        panel.take();
                    }
                }
            }
        }

        MonoFooter {
            id: keyFooter
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 1
            hints: panel.asking !== null ? "enter: submit   esc: cancel" : "enter: connect   esc: back"
        }

        MonoText {
            anchors.centerIn: list
            text: panel.wifiOn ? "looking for networks" : "the radio is off"
            color: Theme.fgFaint
            font.pixelSize: Config.fontSmall
            visible: panel.shownNetworks.length === 0
        }

        //  ---- anything that went wrong ---------------------------------
        Item {
            id: foot

            anchors.bottom: keyFooter.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 1
            height: panel.note !== "" ? 25 : 0
            visible: panel.note !== ""

            MonoDivider {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: Theme.border
            }

            MonoText {
                anchors.left: parent.left
                anchors.leftMargin: 15
                anchors.right: parent.right
                anchors.rightMargin: 15
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                text: panel.note
                color: Theme.bad
                font.pixelSize: Config.fontSmall
            }
        }
    }
}
