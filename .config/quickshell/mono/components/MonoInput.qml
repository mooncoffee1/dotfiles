import QtQuick
import qs.config
TextInput {
    id: root
    font.family: Config.fontFamily
    font.pixelSize: Config.fontSize
    font.weight: Config.fontWeight
    font.letterSpacing: Config.fontSpacing
    color: Theme.fg
    selectionColor: Theme.fg
    selectedTextColor: Theme.bg
    cursorDelegate: TextCursor { active: root.activeFocus }
}
