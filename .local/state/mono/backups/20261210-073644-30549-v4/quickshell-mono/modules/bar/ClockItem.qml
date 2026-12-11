//  mono :: clock
//
//  Hover for a calendar of the current month. Click copies the date and
//  time to the clipboard (needs wl-clipboard).

import QtQuick
import Quickshell
import qs.config
import qs.components

BarItem {
    id: root

    padding: 10

    onClicked: Quickshell.execDetached(["wl-copy", "--", Qt.formatDateTime(clock.date, "yyyy-MM-dd HH:mm")])

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    MonoText {
        text: Qt.formatDateTime(clock.date, Config.clockFormat)
        color: Theme.fg
    }

    BarPopup {
        id: calendar

        anchorItem: root
        shown: root.hoveredLong

        //  Monday-first month grid. Recomputed whenever the day changes.
        readonly property var cells: {
            const now = clock.date;
            const year = now.getFullYear();
            const month = now.getMonth();
            const first = new Date(year, month, 1);
            //  JS weeks start on Sunday; shift so Monday is 0.
            const offset = (first.getDay() + 6) % 7;
            const length = new Date(year, month + 1, 0).getDate();
            const today = now.getDate();

            const out = [];
            for (let i = 0; i < 42; i++) {
                const day = i - offset + 1;
                const inMonth = day >= 1 && day <= length;
                out.push({
                    "day": inMonth ? day : 0,
                    "today": inMonth && day === today
                });
            }
            return out;
        }

        Column {
            spacing: 10

            MonoText {
                text: Qt.formatDateTime(clock.date, "MMMM yyyy").toLowerCase()
                color: Theme.fg
                font.letterSpacing: 1
            }

            Grid {
                columns: 7
                spacing: 0

                Repeater {
                    model: ["mo", "tu", "we", "th", "fr", "sa", "su"]

                    Item {
                        id: dow

                        required property var modelData

                        width: 30
                        height: 22

                        MonoText {
                            anchors.centerIn: parent
                            text: dow.modelData
                            color: Theme.fgFaint
                            font.pixelSize: Config.fontSmall
                        }
                    }
                }

                Repeater {
                    model: calendar.cells

                    Rectangle {
                        id: cell

                        required property var modelData

                        width: 30
                        height: 24
                        color: cell.modelData.today ? Theme.fg : "transparent"

                        MonoText {
                            anchors.centerIn: parent
                            text: cell.modelData.day > 0 ? String(cell.modelData.day) : ""
                            color: cell.modelData.today ? Theme.bg : Theme.fgDim
                            font.pixelSize: Config.fontSmall
                        }
                    }
                }
            }
        }
    }
}
