//  mono :: settings / time
//
//  The clock, the calendar and the timezone.
//
//  Timezone changes go through timedatectl, which asks polkit - so this
//  is one of the few places in the panel where a password prompt is the
//  correct outcome rather than a bug.

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components

Item {
    id: page

    property var info: ({})
    property var zones: []
    property bool probed: false

    Component.onCompleted: probe.running = true

    //  The month being looked at, as an offset from this one.
    property int monthOffset: 0

    SystemClock {
        id: clock

        precision: SystemClock.Seconds
    }

    readonly property var shownMonth: {
        const d = new Date(clock.date);
        d.setDate(1);
        d.setMonth(d.getMonth() + page.monthOffset);
        return d;
    }

    function fact(key: string, fallback: string): string {
        const v = page.info[key];
        if (v === undefined || v === null)
            return fallback;
        const s = String(v).trim();
        return s !== "" ? s : fallback;
    }

    function refresh(): void {
        settle.restart();
    }

    Timer {
        id: settle

        interval: 600

        onTriggered: probe.running = true
    }

    Process {
        id: probe

        command: ["sh", "-c",
            'printf "tz=%s\\n" "$(timedatectl show -p Timezone --value 2>/dev/null)"; '
          + 'printf "ntp=%s\\n" "$(timedatectl show -p NTPSynchronized --value 2>/dev/null)"; '
          + 'printf "rtc=%s\\n" "$(timedatectl show -p RTCTimeUSec --value 2>/dev/null)"; '
          + 'if command -v timedatectl >/dev/null; then timedatectl list-timezones 2>/dev/null '
          + '| sed "s/^/zone=/"; fi']

        stdout: StdioCollector {
            id: probeOut

            onStreamFinished: {
                const info = ({});
                const zones = [];
                const lines = String(probeOut.text).split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const eq = lines[i].indexOf("=");
                    if (eq <= 0)
                        continue;
                    const k = lines[i].slice(0, eq);
                    const v = lines[i].slice(eq + 1).trim();
                    if (k === "zone")
                        zones.push(v);
                    else if (v !== "")
                        info[k] = v;
                }
                page.info = info;
                page.zones = zones;
                page.probed = true;
            }
        }
    }

    //  A handful of shapes rather than a format string to type: nobody
    //  wants to remember that dddd is the long day name.
    readonly property var formats: [
        { "label": "ddd dd MMM  HH:mm", "detail": "mon 15 dec  14:30" },
        { "label": "HH:mm", "detail": "14:30" },
        { "label": "HH:mm:ss", "detail": "14:30:05" },
        { "label": "h:mm AP", "detail": "2:30 PM" },
        { "label": "ddd HH:mm", "detail": "mon 14:30" },
        { "label": "dd/MM HH:mm", "detail": "15/12 14:30" },
        { "label": "dddd dd MMMM  HH:mm", "detail": "monday 15 december  14:30" }
    ]

    function openFormats(): void {
        const out = [];
        for (let i = 0; i < page.formats.length; i++) {
            out.push({
                "label": Qt.formatDateTime(clock.date, page.formats[i].label).toLowerCase(),
                "detail": "",
                "current": page.formats[i].label === Config.clockFormat,
                "value": page.formats[i].label
            });
        }
        picking = "format";
        chooser.title = "clock format";
        chooser.items = out;
        chooser.open();
    }

    function openZones(): void {
        const current = page.fact("tz", "");
        const out = [];
        for (let i = 0; i < page.zones.length; i++) {
            out.push({
                "label": page.zones[i],
                "detail": page.zones[i] === current ? "in use" : "",
                "current": page.zones[i] === current,
                "value": page.zones[i]
            });
        }
        picking = "zone";
        chooser.title = "timezone";
        chooser.items = out;
        chooser.open();
    }

    property string picking: ""

    //  ---- a month, drawn as a grid of monospace cells --------------------
    component Calendar: Column {
        id: cal

        required property var month

        readonly property int year: cal.month.getFullYear()
        readonly property int monthIndex: cal.month.getMonth()

        //  Monday first: getDay() is 0 for Sunday, so shift it.
        readonly property int firstCell: (new Date(cal.year, cal.monthIndex, 1).getDay() + 6) % 7
        readonly property int days: new Date(cal.year, cal.monthIndex + 1, 0).getDate()

        readonly property var cells: {
            const out = [];
            for (let i = 0; i < cal.firstCell; i++)
                out.push(0);
            for (let d = 1; d <= cal.days; d++)
                out.push(d);
            while (out.length % 7 !== 0)
                out.push(0);
            return out;
        }

        width: parent ? parent.width : 0
        spacing: 2

        Row {
            spacing: 0

            Repeater {
                model: ["mo", "tu", "we", "th", "fr", "sa", "su"]

                MonoText {
                    required property var modelData

                    width: cal.width / 7
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    color: Theme.fgFaint
                    font.family: Config.fontMono
                    font.pixelSize: Config.fontSmall
                    font.letterSpacing: 0
                }
            }
        }

        Grid {
            columns: 7
            width: parent.width

            Repeater {
                model: cal.cells

                Item {
                    id: cell

                    required property var modelData

                    readonly property bool today: cell.modelData > 0
                        && cal.year === clock.date.getFullYear()
                        && cal.monthIndex === clock.date.getMonth()
                        && cell.modelData === clock.date.getDate()

                    width: cal.width / 7
                    height: 22

                    Rectangle {
                        anchors.centerIn: parent
                        width: 22
                        height: 20
                        color: cell.today ? Theme.fg : "transparent"
                    }

                    MonoText {
                        anchors.centerIn: parent
                        text: cell.modelData > 0 ? String(cell.modelData) : ""
                        color: cell.today ? Theme.bg : Theme.fgDim
                        font.family: Config.fontMono
                        font.pixelSize: Config.fontSmall
                        font.letterSpacing: 0
                    }
                }
            }
        }
    }

    Flickable {
        id: flick

        anchors.fill: parent
        contentHeight: body.implicitHeight + 40
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: body

            x: 16
            y: 16
            width: parent.width - 36
            spacing: 14

            Column {
                width: parent.width
                spacing: 1

                MonoText {
                    text: Qt.formatDateTime(clock.date, "HH:mm:ss")
                    color: Theme.fg
                    font.family: Config.fontMono
                    font.pixelSize: Config.fontSize + 9
                    font.letterSpacing: 0
                }

                MonoText {
                    text: Qt.formatDateTime(clock.date, "dddd dd MMMM yyyy").toLowerCase()
                    color: Theme.fgDim
                    font.pixelSize: Config.fontSmall
                }
            }

            SectionHead {
                text: Qt.formatDateTime(page.shownMonth, "MMMM yyyy").toLowerCase()
                trailing: page.monthOffset !== 0 ? "offset " + page.monthOffset : ""
            }

            Calendar { month: page.shownMonth }

            Row {
                spacing: 6

                Action {
                    label: "<"
                    onActivated: page.monthOffset = page.monthOffset - 1
                }

                Action {
                    label: "today"
                    dim: page.monthOffset === 0
                    onActivated: page.monthOffset = 0
                }

                Action {
                    label: ">"
                    onActivated: page.monthOffset = page.monthOffset + 1
                }
            }

            SectionHead { text: "clock" }

            Rectangle {
                width: parent.width
                height: 28
                color: fmtHover.containsMouse ? Theme.surface : "transparent"

                MonoText {
                    x: 2
                    anchors.verticalCenter: parent.verticalCenter
                    text: "bar format"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }

                MonoText {
                    id: fmtHint

                    anchors.right: parent.right
                    anchors.rightMargin: 2
                    anchors.verticalCenter: parent.verticalCenter
                    text: "[change]"
                    color: fmtHover.containsMouse ? Theme.fgDim : Theme.fgFaint
                    font.family: Config.fontMono
                    font.pixelSize: Config.fontSmall
                    font.letterSpacing: 0
                }

                MonoText {
                    anchors.right: fmtHint.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width * 0.5
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                    text: Qt.formatDateTime(clock.date, Config.clockFormat).toLowerCase()
                    color: Theme.fg
                }

                MouseArea {
                    id: fmtHover

                    anchors.fill: parent
                    hoverEnabled: true

                    onClicked: page.openFormats()
                }
            }

            Item {
                width: parent.width
                height: 26

                MonoText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "reset the format"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }

                Action {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    label: "reset"
                    dim: !Prefs.has("clockFormat")
                    onActivated: Prefs.clear("clockFormat")
                }
            }

            SectionHead {
                text: "system time"
                trailing: page.fact("ntp", "") === "yes" ? "synced" : ""
                trailingColor: Theme.good
            }

            Column {
                width: parent.width
                spacing: 0

                InfoRow { key: "timezone"; value: page.fact("tz", "unknown") }
                InfoRow {
                    key: "network time"
                    value: !page.probed ? "reading…"
                        : page.fact("ntp", "no") === "yes" ? "synchronised" : "not synchronised"
                    valueColor: page.fact("ntp", "no") === "yes" ? Theme.good : Theme.bad
                }
            }

            Action {
                label: "change timezone"
                dim: page.zones.length === 0
                onActivated: page.openZones()
            }

            MonoText {
                width: parent.width
                wrapMode: Text.Wrap
                text: "changing the zone goes through timedatectl, so it will ask for a password"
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

    ChoiceOverlay {
        id: chooser

        anchors.fill: parent

        onChosen: value => {
            if (page.picking === "format") {
                Prefs.set("clockFormat", String(value));
                return;
            }
            Quickshell.execDetached(["timedatectl", "set-timezone", String(value)]);
            page.refresh();
        }
    }
}
