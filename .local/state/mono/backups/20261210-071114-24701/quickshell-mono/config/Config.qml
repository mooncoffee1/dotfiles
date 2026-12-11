pragma Singleton

//  mono :: shell settings
//
//  Sizes, fonts and behaviour. Colours live in the colourschemes
//  (~/.config/mono/colors/*.json), not here.
//
//  Quickshell watches this file: saving it reloads the shell live.

import Quickshell
import QtQuick

Singleton {
    id: root

    //  ---- type -------------------------------------------------------
    //  Any monospace font you have. Set a Nerd Font here if you like;
    //  nothing in this shell depends on icon glyphs.
    readonly property string fontFamily: "monospace"
    readonly property int fontSize: 12
    readonly property int fontSmall: 11
    readonly property int fontWeight: Font.Medium
    readonly property real fontSpacing: 0.4

    //  ---- bar --------------------------------------------------------
    // Native KDE Connect tray indicator starts with the session.
    // Optional extra PHONE shortcut (left: app, right: discover).
    readonly property bool kdeConnectShortcut: false
    readonly property int trayIconSize: 12
    readonly property int trayPadding: 4
    readonly property int barHeight: 28
    readonly property int barPadding: 10
    readonly property int barItemPadding: 7
    //  true: bar at the top of the screen, false: at the bottom
    readonly property bool barTop: true
    readonly property bool barSeparator: true
    readonly property bool barShowTitle: true
    readonly property int barTitleWidth: 420
    readonly property string clockFormat: "ddd dd MMM  HH:mm"

    //  ---- launcher ---------------------------------------------------
    readonly property int launcherWidth: 620
    readonly property int launcherMaxHeight: 420
    readonly property int launcherRowHeight: 30
    readonly property int launcherMaxResults: 40
    //  Prefix that runs a raw shell command instead of searching apps
    readonly property string launcherRunPrefix: ">"

    //  ---- notifications ----------------------------------------------
    readonly property int notifWidth: 360
    readonly property int notifSpacing: 8
    readonly property int notifMargin: 12
    //  How long a notification stays on screen, in ms. Critical ones
    //  ignore this and stay until dismissed.
    readonly property int notifTimeout: 6000
    readonly property int notifMaxVisible: 5

    //  ---- on-screen display ------------------------------------------
    readonly property int osdWidth: 240
    readonly property int osdHeight: 54
    readonly property int osdMargin: 80
    readonly property int osdTimeout: 1600
    readonly property color workspaceAttentionColor: "#e05252"

    //  ---- lockscreen -------------------------------------------------
    //  Idle and DPMS are managed externally by hypridle.
    //  PAM config name in /etc/pam.d
    readonly property string pamConfig: "mono-lock"

    //  ---- notification centre -----------------------------------------
    readonly property int notifCenterWidth: 400
    //  How many notifications to keep in history.
    readonly property int notifHistoryMax: 60
    //  Thin bar under each popup showing how long it has left.
    readonly property bool notifShowProgress: true
    //  Hovering a popup pauses its countdown.
    readonly property bool notifPauseOnHover: true
    //  While Do Not Disturb is on, also mute any audio stream that marks
    //  itself as an event/notification sound (libcanberra and friends).
    //  Apps that play alerts through their normal stream are unaffected.
    readonly property bool dndMutesEventSounds: true

    //  ---- bar popups ---------------------------------------------------
    readonly property bool barPopups: true
    readonly property int popupDelay: 220
    readonly property int popupPadding: 14
    //  Colour the battery meter green/red instead of monochrome.
    readonly property bool batteryColorCoded: true

    //  ---- pickers and screenshots --------------------------------------
    readonly property int pickerWidth: 620
    readonly property int pickerMaxHeight: 420
    readonly property int pickerRowHeight: 32
    //  Where screenshots are saved as well as copied. Empty = clipboard only.
    readonly property string screenshotDir: "Pictures/Screenshots"

    //  ---- animation --------------------------------------------------
    readonly property int animFast: 65
    readonly property int animNormal: 100
}
