//  mono :: control centre / bluetooth
//
//  Opens over the centre when you click the bluetooth tile.
//
//  Discovery is what this panel costs, and it is tied to the panel being
//  up: closing it stops the adapter scanning. An adapter left discovering
//  in the background is a radio running flat out for a list nobody is
//  reading, which on a laptop is worth caring about.
//
//  One thing this cannot do. Quickshell has no Bluetooth pairing agent
//  yet, and BlueZ refuses Pair() outright when no agent is registered
//  anywhere. Devices that pair without confirmation - most headphones
//  and speakers - go through on the system's default agent. Anything
//  wanting a PIN or an on-screen yes/no needs bluetoothctl, and the note
//  at the foot says so rather than leaving you watching a spinner.

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs.config
import qs.components

Item {
    id: panel

    property bool shown: false

    visible: panel.shown

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool on: panel.adapter?.enabled ?? false
    readonly property bool scanning: panel.adapter?.discovering ?? false

    readonly property var all: Array.from(Bluetooth.devices?.values ?? [])

    //  Paired first, then whatever the scan turned up, each half sorted
    //  so the connected ones are at the top.
    readonly property var devices: {
        const paired = panel.all.filter(d => d?.paired ?? false);
        const nearby = panel.all.filter(d => !(d?.paired ?? false));
        const byState = (a, b) => ((b?.connected ?? false) ? 1 : 0) - ((a?.connected ?? false) ? 1 : 0);
        return paired.slice().sort(byState).concat(nearby);
    }

    property string note: ""

    function open(): void {
        panel.note = "";
        panel.shown = true;
    }

    function close(): void {
        panel.shown = false;
        panel.note = "";
    }

    onShownChanged: panel.setScan(panel.shown)
    onAdapterChanged: panel.setScan(panel.shown)
    Component.onDestruction: panel.setScan(false)

    function setScan(on: bool): void {
        try {
            if (panel.adapter && panel.adapter.enabled)
                panel.adapter.discovering = on;
        } catch (e) {
            //  Not every build lets this be written. Without it the list
            //  is whatever BlueZ already knows about, which is still the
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

    function toggleAdapter(): void {
        try {
            panel.adapter.enabled = !panel.adapter.enabled;
            panel.note = "";
            panel.setScan(panel.shown);
        } catch (e) {
            panel.note = "the adapter cannot be switched from here on this build";
        }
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
            + " - if it asks for a PIN or a confirmation that needs"
            + " bluetoothctl, there is no pairing agent here yet";
    }

    function forget(d): void {
        panel.note = "";
        if (!panel.call(d, "forget"))
            panel.note = "this build cannot forget a device - use bluetoothctl";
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
            text: "bluetooth"
            color: Theme.fgDim
            font.pixelSize: Config.fontSmall
            font.letterSpacing: 1
        }

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Action {
                label: panel.on ? "on" : "off"
                lit: panel.on
                onActivated: panel.toggleAdapter()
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
                text: panel.on
                    ? (panel.devices.length === 0 ? "looking for devices" : "")
                    : "the adapter is off"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
                visible: text !== ""
            }

            Repeater {
                model: panel.devices

                Item {
                    id: row

                    required property var modelData

                    readonly property bool here: row.modelData?.connected ?? false
                    readonly property bool known: row.modelData?.paired ?? false
                    readonly property real charge: panel.batteryOf(row.modelData)

                    width: rows.width
                    height: 32

                    Rectangle {
                        anchors.fill: parent
                        color: touch.containsMouse ? Theme.surface : "transparent"
                    }

                    MonoText {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 120
                        elide: Text.ElideRight
                        text: panel.nameOf(row.modelData)
                        color: row.here ? Theme.fg : Theme.fgDim
                    }

                    MonoText {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.charge >= 0
                            ? panel.stateOf(row.modelData) + "  " + Math.round(row.charge * 100) + "%"
                            : panel.stateOf(row.modelData)
                        color: row.here ? Theme.good : Theme.fgFaint
                        font.pixelSize: Config.fontSmall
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
                        //  device is in. Right forgets a paired one.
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

    //  ---- anything that went wrong ----------------------------------------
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
            visible: panel.note !== ""
        }

        MonoText {
            width: parent.width
            wrapMode: Text.Wrap
            text: panel.note
            color: Theme.fgDim
            font.pixelSize: Config.fontSmall
            visible: panel.note !== ""
        }

        MonoText {
            width: parent.width
            text: panel.scanning ? "scanning  ·  click joins, right forgets"
                : "click joins  ·  right forgets"
            color: Theme.fgFaint
            font.pixelSize: Config.fontSmall
        }
    }
}
