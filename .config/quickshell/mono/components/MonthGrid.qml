//  mono :: a month, drawn as monospace cells
//
//  Monday first. getDay() calls Sunday 0, so the offset is shifted by
//  six and taken modulo seven - the arithmetic is worth doing once here
//  rather than in whichever panel wants a calendar.

import QtQuick
import qs.config

Column {
    id: cal

    //  Any date inside the month to draw.
    required property var month

    //  Highlighted. Pass the live date to mark today.
    property var today: new Date()

    readonly property int year: cal.month.getFullYear()
    readonly property int monthIndex: cal.month.getMonth()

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

                readonly property bool isToday: cell.modelData > 0
                    && cal.year === cal.today.getFullYear()
                    && cal.monthIndex === cal.today.getMonth()
                    && cell.modelData === cal.today.getDate()

                width: cal.width / 7
                height: 22

                Rectangle {
                    anchors.centerIn: parent
                    width: 22
                    height: 20
                    color: cell.isToday ? Theme.fg : "transparent"
                }

                MonoText {
                    anchors.centerIn: parent
                    text: cell.modelData > 0 ? String(cell.modelData) : ""
                    color: cell.isToday ? Theme.bg : Theme.fgDim
                    font.family: Config.fontMono
                    font.pixelSize: Config.fontSmall
                    font.letterSpacing: 0
                }
            }
        }
    }
}
