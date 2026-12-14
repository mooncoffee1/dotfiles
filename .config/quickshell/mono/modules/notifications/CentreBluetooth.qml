//  mono :: control centre / bluetooth
//
//  The same card as the wifi one and the device picker: type to narrow,
//  up and down to move, enter to act on the highlighted row, escape to
//  leave. The field holds focus the whole time, which is what makes
//  escape close this rather than the centre behind it.
//
//  Discovery is what this card costs and it is tied to the card being
//  up. An adapter left discovering in the background is a radio running
//  flat out for a list nobody is reading, which on a laptop matters.
//
//  One thing it cannot do. Quickshell has no Bluetooth pairing agent
//  yet, and BlueZ refuses Pair() outright when no agent is registered
//  anywhere. Devices that pair without confirmation - most headphones
//  and speakers - go through on the system's default agent. Anything
//  wanting a PIN or an on-screen yes/no needs bluetoothctl, and the foot
//  of the card says so rather than leaving you watching a spinner.

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs.config
import qs.components

Item {
    id: panel

    property bool shown: false

    property string filter: ""
    property int index: 0
    property string note: ""

    visible: panel.shown
    z: 10

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool on: panel.adapter?.enabled ?? false
    readonly property bool scanning: panel.adapter?.discovering ?? false

    readonly property var all: Array.from(Bluetooth.devices?.values ?? [])

    //  Paired first, then whatever the scan turned up, each half with
    //  the connected ones at the top.
    readonly property var devices: {
        const byState = (a, b) => ((b?.connected ?? false) ? 1 : 0) - ((a?.connected ?? false) ? 1 : 0);
        const paired = panel.all.filter(d => d?.paired ?? false).slice().sort(byState);
        const nearby = panel.all.filter(d => !(d?.paired ?? false));
        return paired.concat(nearby);
    }

    readonly property var shownDevices: {
        const needle = panel.filter.toLowerCase().trim();
        if (needle === "")
            return panel.devices;
        return panel.devices.filter(d =>
            panel.nameOf(d).toLowerCase().indexOf(needle) >= 0);
    }

    function open(): void {
        panel.note = "";
        panel.filter = "";
        panel.index = 0;
        panel.shown = true;
    }

    function close(): void {
        panel.shown = false;
        panel.note = "";
    }

    onShownChanged: panel.setScan(panel.shown)
    onAdapterChanged: panel.setScan(panel.shown)
    onFilterChanged: panel.index = 0
    //  A shell reload destroys this card without closing it, and the
    //  radio carries on scanning for a card that no longer exists. So
    //  the state is cleared on the way in as well as on the way out.
    Component.onCompleted: panel.setScan(false)
    Component.onDestruction: panel.setScan(false)

    function setScan(on: bool): void {
        try {
            if (panel.adapter && panel.adapter.enabled)
                panel.adapter.discovering = on;
        } catch (e) {
            //  Not every build lets this be written. Without it the list
            //  is whatever BlueZ already knows, which still includes the
            //  paired devices - the useful half.
        }
    }

    function call(obj, name): bool {
        if (!obj || typeof obj[name] !== "function")
            return false;
        obj[name]();
        return true;
    }

    function nameOf(d): string {
        const alias = String(d?.name ?? "").trim();
        if (alias !== "")
            return alias;
        const real = String(d?.deviceName ?? "").trim();
        return real !== "" ? real : String(d?.address ?? "unknown device");
    }

    function stateOf(d): string {
        if (d?.connected ?? false)
            return "connected";
        if (d?.paired ?? false)
            return "paired";
        return "";
    }

    function batteryOf(d): real {
        if (!(d?.batteryAvailable ?? false))
            return -1;
        const b = d?.battery;
        if (typeof b !== "number")
            return -1;
        return Math.max(0, Math.min(1, b > 1 ? b / 100 : b));
    }

    function move(delta: int): void {
        const n = panel.shownDevices.length;
        if (n === 0)
            return;
        panel.index = (panel.index + delta + n) % n;
    }

    function take(): void {
        const list = panel.shownDevices;
        if (panel.index < 0 || panel.index >= list.length)
            return;
        panel.activate(list[panel.index]);
    }

    function activate(d): void {
        panel.note = "";
        if (d?.connected) {
            if (!panel.call(d, "disconnect"))
                panel.note = "no disconnect in this build";
            return;
        }
        if (d?.paired ?? false) {
            if (!panel.call(d, "connect"))
                panel.note = "no connect in this build";
            return;
        }
        if (!panel.call(d, "pair")) {
            panel.note = "no pair in this build";
            return;
        }
        panel.note = "pairing " + panel.nameOf(d)
            + " - a PIN or a confirmation needs bluetoothctl";
    }

    function forget(d): void {
        panel.note = "";
        if (!panel.call(d, "forget"))
            panel.note = "this build cannot forget a device - use bluetoothctl";
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        opacity: 0.9

        MouseArea {
            anchors.fill: parent
            onClicked: panel.close()
        }
    }

    Rectangle {
        id: card

        anchors.centerIn: parent
        width: Math.min(parent.width - 32, 520)
        height: Math.min(parent.height - 48,
            44 + 1 + 40 + 1 + Math.max(1, panel.shownDevices.length) * 32 + 2
                + (panel.note !== "" ? 25 : 0))
        color: Theme.bg
        border.width: 1
        border.color: Theme.border

        Item {
            id: head

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 1
            height: 42

            MonoText {
                x: 15
                anchors.verticalCenter: parent.verticalCenter
                text: "bluetooth"
                color: Theme.fgDim
                font.letterSpacing: 1
            }

            MonoText {
                anchors.right: parent.right
                anchors.rightMargin: 15
                anchors.verticalCenter: parent.verticalCenter
                text: !panel.on ? "adapter off"
                    : panel.scanning ? "scanning"
                    : panel.shownDevices.length + " of " + panel.devices.length
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }

        Rectangle {
            id: headLine

            anchors.top: head.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 1
            anchors.rightMargin: 1
            height: 1
            color: Theme.border
        }

        Item {
            id: searchRow

            anchors.top: headLine.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 1
            anchors.rightMargin: 1
            height: 38

            MonoText {
                id: caret

                x: 15
                anchors.verticalCenter: parent.verticalCenter
                text: ">"
                color: Theme.fgFaint
                font.family: Config.fontMono
                font.letterSpacing: 0
            }

            TextInput {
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

                onTextChanged: panel.filter = field.text

                Keys.onEscapePressed: panel.close()
                Keys.onUpPressed: panel.move(-1)
                Keys.onDownPressed: panel.move(1)
                Keys.onReturnPressed: panel.take()
                Keys.onEnterPressed: panel.take()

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
                    text: "type to narrow  ·  right-click a row to forget it"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                    visible: field.text === ""
                }
            }
        }

        Rectangle {
            id: searchLine

            anchors.top: searchRow.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 1
            anchors.rightMargin: 1
            height: 1
            color: Theme.border
        }

        ListView {
            id: list

            anchors.top: searchLine.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: foot.top
            anchors.margins: 1
            clip: true
            model: panel.shownDevices
            currentIndex: panel.index
            highlightMoveDuration: 0
            boundsBehavior: Flickable.StopAtBounds

            onCurrentIndexChanged: list.positionViewAtIndex(list.currentIndex, ListView.Contain)

            delegate: Rectangle {
                id: row

                required property var modelData
                required property int index

                readonly property bool here: row.modelData?.connected ?? false
                readonly property bool known: row.modelData?.paired ?? false
                readonly property real charge: panel.batteryOf(row.modelData)

                width: list.width
                height: 32
                color: row.index === panel.index || pick.containsMouse
                    ? Theme.surface : "transparent"

                MonoText {
                    id: tick

                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.here ? ">" : " "
                    color: Theme.fg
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
                    text: panel.nameOf(row.modelData)
                    color: row.here ? Theme.fg : Theme.fgDim
                }

                MonoText {
                    id: mark

                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.charge >= 0
                        ? panel.stateOf(row.modelData) + "  " + Math.round(row.charge * 100) + "%"
                        : panel.stateOf(row.modelData)
                    color: row.here ? Theme.good : Theme.fgFaint
                    font.pixelSize: Config.fontSmall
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

        MonoText {
            anchors.centerIn: list
            text: panel.on ? "looking for devices" : "the adapter is off"
            color: Theme.fgFaint
            font.pixelSize: Config.fontSmall
            visible: panel.shownDevices.length === 0
        }

        Item {
            id: foot

            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 1
            height: panel.note !== "" ? 25 : 0
            visible: panel.note !== ""

            Rectangle {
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
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
            }
        }
    }
}
