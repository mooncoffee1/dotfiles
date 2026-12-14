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
    // Reserve space below the text line for the detached underscore.
    bottomPadding: Config.cursorOffset + Config.cursorThickness
    cursorDelegate: TextCursor { active: root.activeFocus }
}
