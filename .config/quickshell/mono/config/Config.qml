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
    //  Any installed font family. Inter is the default;
    //  nothing in this shell depends on icon glyphs.
    readonly property string fontFamily: "Inter"
    readonly property int fontSize: 12
    readonly property int fontSmall: 11
    readonly property int fontWeight: Font.Medium
    readonly property real fontSpacing: 0.4
    //  For anything drawn out of characters rather than set as text: in
    //  Inter the '=' and '-' advances differ, so a text meter would shift
    //  its closing bracket as it filled. "monospace" always resolves
    //  through fontconfig; name a family here if you want a specific one.
    readonly property string fontMono: "monospace"

    //  ---- bar --------------------------------------------------------
    // Native KDE Connect tray indicator starts with the session.
    // Optional extra PHONE shortcut (left: app, right: discover).
    readonly property bool kdeConnectShortcut: false
    readonly property int trayIconSize: 12
    readonly property int trayPadding: 4
    //  The state the tray rests in: true for folded behind the chevron.
    readonly property bool trayCollapsed: true
    //  Fold back up on its own once the pointer leaves the group. Held off
    //  while one of the tray menus is open.
    readonly property bool trayAutoCollapse: true
    readonly property int trayCollapseDelay: 2500
    readonly property int barHeight: 28
    readonly property int barPadding: 10
    readonly property int barItemPadding: 7
    //  true: bar at the top of the screen, false: at the bottom
    readonly property bool barTop: true
    readonly property bool barSeparator: true
    readonly property bool barShowTitle: true
    readonly property int barTitleWidth: 420
    //  Gap between workspaces, window title and media in the left section.
    readonly property int barLeftSpacing: 8
    //  Show the application name instead of the window title. The full
    //  title moves to the hover popup. false restores the old behaviour.
    readonly property bool barTitleAppOnly: true
    //  Anything that reads badly after the automatic cleanup. Keys match
    //  either the full app id or its last segment; values are printed as
    //  written, so put them in the case you want to see.
    readonly property var appNames: ({
        "code-url-handler": "VS CODE",
        "code-oss": "VS CODE",
        "code": "VS CODE",
        "org.telegram.desktop": "TELEGRAM",
        "telegram-desktop": "TELEGRAM",
        "org.kde.dolphin": "DOLPHIN",
        "nm-connection-editor": "NETWORK",
        "blueman-manager": "BLUETOOTH",
        "systemsettings": "SETTINGS",
        "": ""
    })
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
    //  Below this, on battery, the bar item itself goes red - not just the
    //  meter inside the popup you have to hover to see.
    readonly property int batteryWarnPercent: 25
    //  Segments in the text level meter: [==========] full, [----------]
    //  empty. Ten means one segment per 10%, which is the easiest to read
    //  at a glance.
    readonly property int batteryBarSegments: 10

    //  ---- pickers and screenshots --------------------------------------
    readonly property int pickerWidth: 620
    readonly property int pickerMaxHeight: 420
    readonly property int pickerRowHeight: 32
    //  Where screenshots are saved as well as copied. Empty = clipboard only.
    readonly property string screenshotDir: "Pictures/Screenshots"

    //  ---- do not disturb --------------------------------------------------
    //  Apps that play their alert through their ordinary output stream,
    //  which is indistinguishable from music or a call. Listing one here
    //  mutes EVERYTHING it plays while DND is on, calls and video included.
    //  Matched against application.name and the process binary, case
    //  insensitive, as a substring. Empty = only well-behaved alert
    //  sounds are muted. Example: ["telegram", "discord"]
    readonly property var dndMuteApps: []

    //  ---- brightness ------------------------------------------------------
    //  Watch udev so brightness changed outside the shell (brightnessctl in
    //  a terminal, a vendor hotkey) is reflected in the bar. Event driven,
    //  so it costs nothing while the brightness is not moving.
    readonly property bool brightnessWatch: true

    //  ---- battery alerts --------------------------------------------------
    //  Escalating warnings while discharging. Each level fires once per
    //  discharge run; plugging in rearms them.
    //    at         percentage at or below which it fires
    //    urgency    normal | critical  (critical ones persist in the centre)
    //    sound      play the alert sound, even under Do Not Disturb
    //    brightness set the screen to this percent; 0 leaves it alone
    //    profile    power profile to force; "" leaves it alone
    readonly property bool batteryAlerts: true
    //  "label" is how bad it is, not where the battery is - the real
    //  percentage is added to it, and "at" is reported in the body.
    readonly property var batteryAlertLevels: [
        {
            "at": 30,
            "label": "Battery",
            "urgency": "normal",
            "sound": false,
            "brightness": 0,
            "profile": ""
        },
        {
            "at": 20,
            "label": "Battery low",
            "urgency": "critical",
            "sound": false,
            "brightness": 35,
            "profile": "power-saver"
        },
        {
            "at": 10,
            "label": "Battery critical",
            "urgency": "critical",
            "sound": true,
            "brightness": 10,
            "profile": "power-saver"
        }
    ]
    readonly property string batteryAlertSound: "/usr/share/sounds/freedesktop/stereo/dialog-warning.oga"

    //  ---- workspace peek --------------------------------------------------
    //  Hold the peek key and each workspace shows what is on it: the number
    //  shrinks into the corner and the windows appear in its place.
    //
    //  Icons are what you asked for, but they are the only colour in the
    //  shell apart from the battery meter - the launcher is deliberately
    //  text-only for the same reason. Set this false for short app names
    //  instead, which stays monochrome and loads nothing.
    readonly property bool workspacePeekIcons: true
    //  One mark per window, filling a 2x2 grid from the top left. The
    //  fourth cell belongs to the workspace number, so three marks is the
    //  cap - a fourth would sit under it.
    //
    //    1 window   o .      2 windows  o o      3 windows  o o
    //               . 2                 . 2                 o 2
    readonly property int workspacePeekMax: 3

    //  The square the marks are laid out in. It is NOT the cell width: the
    //  cell keeps the width the number gives it, and this square is drawn
    //  centred over it, overflowing into the item padding. That way the
    //  marks are big enough to recognise and the bar still never moves.
    //  Keep it under twice barItemPadding plus a digit, or neighbouring
    //  workspaces will touch.
    readonly property int workspacePeekSize: 20
    //  How small the workspace number goes while the marks are showing. It
    //  stays in the corner rather than disappearing, so you can still tell
    //  which workspace you are looking at.
    readonly property real workspacePeekBadgeScale: 0.7

    //  How long the key has to be held before the preview appears. Super
    //  goes down first in every one of your shortcuts, so without this the
    //  marks flash on SUPER+E, SUPER+D and the AI key. Long enough that a
    //  chord never triggers it, short enough that a deliberate hold feels
    //  immediate.
    readonly property int workspacePeekDelayMs: 275

    //  ---- dotfiles --------------------------------------------------------
    //  The picker is a front end for the `mono-dots` CLI, which is where the
    //  git work happens. Everything here is about the panel.
    readonly property string dotsBin: "mono-dots"
    readonly property int dotsWidth: 560
    readonly property int dotsMaxHeight: 440
    readonly property int dotsRowHeight: 26
    readonly property string dotsRepoName: "dotfiles"
    //  `gh auth login --web` waits for a keypress before opening the
    //  browser, so the GitHub step needs a real terminal.
    readonly property var dotsTerminal: ["kitty", "-e"]

    //  ---- text cursor -----------------------------------------------------
    //  The caret in every TextInput: an underscore on the baseline.
    //  Raise cursorThickness to 3 for a chunkier terminal feel, or set
    //  cursorBlink false to leave it static everywhere.
    readonly property bool cursorBlink: true
    readonly property int cursorWidth: 9
    readonly property int cursorThickness: 2
    readonly property int cursorOffset: 2
    readonly property int cursorBlinkMs: 500

    //  ---- media ---------------------------------------------------------
    //  The MPRIS item sits in the left section, after the window title, and
    //  disappears entirely when no player is running.
    readonly property bool barShowMedia: true
    //  Hard cap on the track line before it elides, so a long title can
    //  never push the clock off centre.
    readonly property int barMediaWidth: 210

    //  ---- power ---------------------------------------------------------
    //  Follow the power source. A profile you pick by hand in the bar sticks
    //  until the next time you plug in or unplug, so this never fights you.
    readonly property bool powerProfileAuto: true
    //  "power-saver", "balanced" or "performance".
    readonly property string powerProfileOnBattery: "power-saver"
    readonly property string powerProfileOnAc: "balanced"
    //  How long to let UPower settle before treating an onBattery change as
    //  a real plug/unplug rather than startup probing.
    readonly property int powerProfileArmMs: 5000

    //  ---- cheat sheet ---------------------------------------------------
    readonly property int cheatsheetWidth: 760
    readonly property int cheatsheetMaxHeight: 520
    //  Width of the key column. Widen if your longest combo elides.
    readonly property int cheatsheetKeyWidth: 190

    //  ---- animation --------------------------------------------------
    readonly property int animFast: 65
    readonly property int animNormal: 100
}
