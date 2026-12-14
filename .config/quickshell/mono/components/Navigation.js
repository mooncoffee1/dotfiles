// mono :: common keyboard grammar for list-based panels
.pragma library
function handle(event, move, clear, first, last, focusSearch) {
    const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
    const alt = (event.modifiers & Qt.AltModifier) !== 0;
    if (alt) return false;
    if (ctrl && event.key === Qt.Key_N) move(1);
    else if (ctrl && event.key === Qt.Key_P) move(-1);
    else if (ctrl && event.key === Qt.Key_U && clear) clear();
    else if (ctrl && event.key === Qt.Key_F && focusSearch) focusSearch();
    else if (event.key === Qt.Key_PageDown) move(7);
    else if (event.key === Qt.Key_PageUp) move(-7);
    else if ((ctrl || !clear) && event.key === Qt.Key_Home && first) first();
    else if ((ctrl || !clear) && event.key === Qt.Key_End && last) last();
    else return false;
    event.accepted = true;
    return true;
}
