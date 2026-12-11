pragma Singleton

//  mono :: peek
//
//  True while the peek key is held down. One flag, set from a single
//  GlobalShortcut in shell.qml, read by every bar on every monitor.
//
//  It lives here rather than in Workspaces because the bar is instantiated
//  once per screen, and the global-shortcuts protocol refuses duplicate
//  appid+name pairs - registering it per monitor would collide.

import Quickshell

Singleton {
    id: root

    property bool active: false
}
