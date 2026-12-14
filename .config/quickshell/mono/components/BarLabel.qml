// mono :: stable, optically centered bar label
import QtQuick
import qs.config

MonoText {
    id: root
    property string reserve: ""
    font.family: Config.fontMono
    font.letterSpacing: 0
    width: Math.ceil(Math.max(implicitWidth, metrics.advanceWidth))
    horizontalAlignment: Text.AlignHCenter
    TextMetrics {
        id: metrics
        font: root.font
        text: root.reserve
    }
}
