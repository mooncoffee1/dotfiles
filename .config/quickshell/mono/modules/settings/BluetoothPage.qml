//  mono :: settings / bluetooth
//
//  What blueman was for, minus one thing it can do and this cannot.
//
//  Quickshell has no Bluetooth pairing agent yet, and BlueZ refuses Pair()
//  outright when no agent is registered anywhere. Devices that pair
//  without confirmation - most headphones and speakers - go through on
//  the system's default agent. Anything that wants a PIN or a yes/no on
//  screen cannot be paired from here, so the row says so and points at
//  bluetoothctl rather than spinning forever.
//
//  Actions are called through call(), which checks the method is really
//  there. These landed in the API one release at a time, and a build
//  without forget() should grey that out, not refuse to load the shell.

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs.config
import qs.components

Item {
    id: page

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool on: page.adapter?.enabled ?? false
    readonly property bool scanning: page.adapter?.discovering ?? false

    readonly property var all: Array.from(Bluetooth.devices?.values ?? [])
    readonly property var paired: page.all.filter(d => d?.paired ?? false)
    readonly property var nearby: page.all.filter(d => !(d?.paired ?? false))

    property string note: ""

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
            page.adapter.enabled = !page.adapter.enabled;
            page.note = "";
        } catch (e) {
            page.note = "the adapter cannot be switched from here on this build";
        }
    }

    function toggleScan(): void {
        try {
            page.adapter.discovering = !page.adapter.discovering;
            page.note = "";
        } catch (e) {
            page.note = "scanning cannot be started from here on this build";
        }
    }

    function toggleTrust(d): void {
        try {
            d.trusted = !d.trusted;
            page.note = "";
        } catch (e) {
            page.note = "this build has no trusted property";
        }
    }

    function primary(d): void {
        page.note = "";
        if (d?.connected) {
            if (!page.call(d, "disconnect"))
                page.note = "no disconnect in this build";
            return;
        }
        if (d?.paired ?? false) {
            if (!page.call(d, "connect"))
                page.note = "no connect in this build";
            return;
        }
        if (!page.call(d, "pair")) {
            page.note = "no pair in this build";
            return;
        }
        page.note = "pairing " + page.nameOf(d)
            + " - if it wants a PIN or a confirmation, that needs bluetoothctl:"
            + " there is no pairing agent in this shell yet";
    }

    //  ---- a small bordered button, the shape the centre already uses -------
    component Action: Rectangle {
        id: button

        property string label: ""
        property bool lit: false

        signal activated

        implicitWidth: caption.implicitWidth + 18
        implicitHeight: 22
        color: button.lit ? Theme.fg : (press.containsMouse ? Theme.surface : "transparent")
        border.width: 1
        border.color: button.lit ? Theme.fg : Theme.border

        MonoText {
            id: caption

            anchors.centerIn: parent
            text: button.label
            color: button.lit ? Theme.bg : Theme.fgDim
            font.pixelSize: Config.fontSmall
            font.letterSpacing: 1
        }

        MouseArea {
            id: press

            anchors.fill: parent
            hoverEnabled: true

            onClicked: button.activated()
        }
    }

    //  ---- one device -------------------------------------------------------
    component DeviceRow: Rectangle {
        id: row

        required property var dev

        readonly property bool here: row.dev?.connected ?? false
        readonly property bool known: row.dev?.paired ?? false
        readonly property real batt: page.batteryOf(row.dev)

        width: parent ? parent.width : 0
        implicitHeight: 34
        height: implicitHeight
        color: hover.hovered ? Theme.surface : "transparent"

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
            anchors.left: mark.right
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            width: row.width - 330
            elide: Text.ElideRight
            text: page.nameOf(row.dev)
            color: row.here ? Theme.fg : Theme.fgDim
        }

        SegmentMeter {
            id: battery

            anchors.right: actions.left
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            width: 120
            visible: row.batt >= 0
            value: row.batt
            label: Math.round(row.batt * 100) + "%"
            widest: "100%"
        }

        Row {
            id: actions

            anchors.right: parent.right
            anchors.rightMargin: 2
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Action {
                label: row.here ? "disconnect" : row.known ? "connect" : "pair"
                onActivated: page.primary(row.dev)
            }

            Action {
                label: "trust"
                lit: row.dev?.trusted ?? false
                visible: row.known
                onActivated: page.toggleTrust(row.dev)
            }

            Action {
                label: "forget"
                visible: row.known
                onActivated: if (!page.call(row.dev, "forget")) page.note = "no forget in this build"
            }
        }

        //  A HoverHandler rather than a MouseArea: a hoverEnabled
        //  MouseArea filling the row swallows hover from the buttons
        //  sitting on top of it, and they stop lighting up under the
        //  pointer. A handler is passive and lets both see it.
        HoverHandler {
            id: hover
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
                text: "no bluetooth adapter"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
                visible: page.adapter === null
            }

            Item {
                width: parent.width
                height: heading.implicitHeight
                visible: page.adapter !== null

                MonoText {
                    id: heading

                    text: "bluetooth"
                    color: Theme.fgDim
                    font.letterSpacing: 1
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Action {
                        label: page.scanning ? "scanning" : "scan"
                        lit: page.scanning
                        visible: page.on
                        onActivated: page.toggleScan()
                    }

                    Action {
                        label: page.on ? "on" : "off"
                        lit: page.on
                        onActivated: page.toggleAdapter()
                    }
                }
            }

            MonoText {
                width: parent.width
                wrapMode: Text.Wrap
                text: page.note
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                visible: page.note !== ""
            }

            //  ---- paired ----------------------------------------------------
            Column {
                width: parent.width
                spacing: 6
                visible: page.on && page.paired.length > 0

                MonoText {
                    text: "paired"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                    font.letterSpacing: 1
                }

                Column {
                    width: parent.width
                    spacing: 0

                    Repeater {
                        model: page.paired

                        DeviceRow {
                            required property var modelData

                            dev: modelData
                        }
                    }
                }
            }

            //  ---- everything else -------------------------------------------
            Column {
                width: parent.width
                spacing: 6
                visible: page.on

                MonoText {
                    text: "nearby"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                    font.letterSpacing: 1
                }

                MonoText {
                    text: page.scanning ? "looking…" : "press scan to look"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                    visible: page.nearby.length === 0
                }

                Column {
                    width: parent.width
                    spacing: 0

                    Repeater {
                        model: page.nearby

                        DeviceRow {
                            required property var modelData

                            dev: modelData
                        }
                    }
                }
            }
        }
    }
}
