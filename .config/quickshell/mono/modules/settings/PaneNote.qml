import QtQuick
import qs.config
import qs.components

MonoText {
    color: Theme.fgFaint
    font.pixelSize: Config.fontSmall
    wrapMode: Text.WordWrap
    width: parent ? parent.width : 0
}
