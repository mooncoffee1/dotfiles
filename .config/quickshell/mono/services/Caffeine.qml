pragma Singleton
import Quickshell
import QtQml

Singleton {
    id: root
    property bool active: false
    function toggle(): void { root.active = !root.active; }
}
