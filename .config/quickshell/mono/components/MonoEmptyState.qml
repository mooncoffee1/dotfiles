import QtQuick
import qs.config

Column {
    id: root
    property string message: "no matches."
    property string detail: ""
    property string artwork: "[--]"
    spacing: Config.spaceSmall
    MonoText {
        width: root.width
        horizontalAlignment: Text.AlignHCenter
        text: root.artwork
        font.family: Config.fontMono
        font.letterSpacing: 0
        color: Theme.fgFaint
        visible: root.artwork !== ""
    }
    MonoText {
        width: root.width
        horizontalAlignment: Text.AlignHCenter
        text: root.message
        color: Theme.fgDim
        font.pixelSize: Config.fontSmall
        elide: Text.ElideRight
    }
    MonoText {
        width: root.width
        horizontalAlignment: Text.AlignHCenter
        text: root.detail
        color: Theme.fgFaint
        font.pixelSize: Config.fontSmall
        visible: root.detail !== ""
        elide: Text.ElideRight
    }
}
