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

    // Shared Mono geometry, motion and ASCII vocabulary.
    readonly property int spaceSmall: 4
    readonly property int spaceNormal: 8
    readonly property int spaceSection: 12
    readonly property int panelPadding: 16
    readonly property int buttonHeight: 24
    readonly property int rowInset: 14
    readonly property int focusInset: 30
    readonly property int headerHeight: 44
    readonly property int footerHeight: 30
    readonly property int scrollWidth: 2
    readonly property int mediaFrameMs: 250
    readonly property int pageStep: 7
    readonly property string markOn: "[x]"
    readonly property string markOff: "[ ]"
    readonly property string markEnabled: "[+]"
    readonly property string markDisabled: "[-]"
    readonly property string markWarn: "[!]"
    readonly property string markFocus: ">"
    readonly property string musicSymbol: "o/``/o"
    readonly property string meterFull: "="
    readonly property string meterEmpty: "-"
    readonly property string trayExpand: "[<]"
    readonly property string trayCollapse: "[>]"
    function fixedNumber(value: int, digits: int): string {
        return String(value).padStart(digits, " ");
    }

    //  ---- type -------------------------------------------------------
    //  Any installed font family. Inter is the default;
    //  nothing in this shell depends on icon glyphs.
    readonly property string fontFamily: Prefs.text("fontFamily", "Inter")
    readonly property int fontSize: Prefs.int("fontSize", 12)
    readonly property int fontSmall: Prefs.int("fontSmall", 11)
    readonly property int fontWeight: Font.Medium
    readonly property real fontSpacing: 0.4
    //  For anything drawn out of characters rather than set as text: in
    //  Inter the '=' and '-' advances differ, so a text meter would shift
    //  its closing bracket as it filled. "monospace" always resolves
    //  through fontconfig; name a family here if you want a specific one.
    readonly property string fontMono: Prefs.text("fontMono", "monospace")

    //  ---- bar --------------------------------------------------------
    // Native KDE Connect tray indicator starts with the session.
    // Optional extra PHONE shortcut (left: app, right: discover).
    readonly property bool kdeConnectShortcut: false
    readonly property int trayIconSize: 12

    readonly property int trayPadding: root.barItemPadding
    //  The state the tray rests in: true for folded behind the chevron.
    readonly property bool trayCollapsed: true
    //  Fold back up on its own once the pointer leaves the group. Held off
    //  while one of the tray menus is open.
    readonly property bool trayAutoCollapse: false
    readonly property int trayCollapseDelay: 2500
    readonly property int barHeight: Prefs.int("barHeight", 28)
    readonly property int barPadding: 10
    readonly property int barItemPadding: 6
    readonly property int barItemGap: 2
    //  true: bar at the top of the screen, false: at the bottom
    readonly property bool barTop: Prefs.bool("barTop", true)
    readonly property bool barSeparator: Prefs.bool("barSeparator", true)
    readonly property bool barShowTitle: Prefs.bool("barShowTitle", true)
    readonly property int barTitleWidth: Prefs.int("barTitleWidth", 420)
    //  Gap between workspaces, window title and media in the left section.
    readonly property int barLeftSpacing: root.barItemGap
    //  Show the application name instead of the window title. The full
    //  title moves to the hover popup. false restores the old behaviour.
    readonly property bool barTitleAppOnly: Prefs.bool("barTitleAppOnly", true)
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
    readonly property string clockFormat: Prefs.text("clockFormat", "ddd dd MMM  HH:mm")

    //  ---- launcher ---------------------------------------------------
    readonly property int launcherWidth: 620
    readonly property int launcherMaxHeight: 420
    readonly property int launcherRowHeight: 30
    readonly property int launcherMaxResults: 40
    //  Prefix that runs a raw shell command instead of searching apps
    readonly property string launcherRunPrefix: ">"

    //  Every hover popup is this wide. Meters size themselves from it, so
    //  the two cannot drift apart.
    //  Brightness keys move by this many percentage points, linearly -
    //  5, 10, 15 and so on. Not a percentage of the current value, which
    //  is what makes a step feel large at the top and tiny at the bottom.
    readonly property int brightnessStep: 5

    readonly property int popupWidth: 300

    //  ---- tray menu -------------------------------------------------------
    //  The app's own menu, drawn by the shell rather than handed to Qt.
    readonly property int trayMenuRowHeight: 22
    readonly property int trayMenuSepHeight: 9
    //  Rows sit flush with the heading, as popup content does.
    //  Was 0, which pressed the label against both edges of the row.
    readonly property int trayMenuPadding: 10
    readonly property int trayMenuWidth: 240
    //  How long the tray menu survives the pointer being off both it and
    //  its icon. Long enough to cross the gap between the two.
    readonly property int trayMenuCloseDelay: 450

    //  A popup cannot be taller than this; past it the rows scroll.
    readonly property int trayMenuMaxHeight: 420

    //  Meters colour their filled portion by what they are measuring -
    //  signal strength green to red, media accent while playing. Set
    //  false to make every meter plain fg.
    readonly property bool meterColorCoded: Prefs.bool("meterColorCoded", true)

    //  ---- notifications ----------------------------------------------
    readonly property int notifWidth: 360
    readonly property int notifSpacing: 8
    readonly property int notifMargin: 12
    //  How long a notification stays on screen, in ms. Critical ones
    //  ignore this and stay until dismissed.
    readonly property int notifTimeout: Prefs.int("notifTimeout", 6000)
    readonly property int notifMaxVisible: Prefs.int("notifMaxVisible", 5)
    //  How long a card takes to slide in, and how long the stack takes to
    //  settle when one is added or removed, in ms.
    readonly property int notifAnim: 180

    //  ---- on-screen display ------------------------------------------
    readonly property int osdWidth: 240
    readonly property int osdHeight: 62
    readonly property int osdMargin: 80
    readonly property int osdTimeout: 1600
    readonly property color workspaceAttentionColor: Theme.urgent

    //  ---- lockscreen -------------------------------------------------
    //  Idle and DPMS are managed externally by hypridle.
    //  PAM config name in /etc/pam.d
    readonly property string pamConfig: "mono-lock"

    //  ---- lockscreen -----------------------------------------------------
    //  How far the lock face travels, and how long it takes. The screen
    //  itself never animates - only what is drawn on it.
    readonly property int lockSlide: 90
    readonly property int lockSlideMs: 260

    //  ---- notification centre -----------------------------------------
    readonly property int notifCenterWidth: 400
    //  How many notifications to keep in history.
    readonly property int notifHistoryMax: Prefs.int("notifHistoryMax", 60)
    //  Thin bar under each popup showing how long it has left.
    readonly property bool notifShowProgress: Prefs.bool("notifShowProgress", true)
    //  Hovering a popup pauses its countdown.
    readonly property bool notifPauseOnHover: Prefs.bool("notifPauseOnHover", true)
    //  While Do Not Disturb is on, also mute any audio stream that marks
    //  itself as an event/notification sound (libcanberra and friends).
    //
    //  Apps that play alerts through their own stream are unaffected, and
    //  that is not a gap worth trying to close again. Measured here:
    //  Telegram and friends emit a stream with NO application.name at all,
    //  tagged media.role=Game. There is nothing to match on, and anything
    //  broad enough to catch it also catches music.
    //
    //  Plasma and GNOME do not solve this either. Neither touches audio:
    //  Plasma publishes an "Inhibited" property on
    //  org.freedesktop.Notifications, GNOME sets the gsetting
    //  org.gnome.desktop.notifications show-banners, and well-behaved apps
    //  read those and silence themselves. Quickshell's NotificationServer
    //  cannot publish either - busctl introspect shows no such property -
    //  and only one process may own that bus name, so it cannot be added
    //  alongside. Even with it, only apps that opted in would obey, which
    //  is Telegram and not the Electron ones.
    //
    //  The reliable switch for those is inside the app.
    //
    //  A shell-side chime was tried too: one sound for every
    //  notification, played here. It worked, but the apps that play
    //  their own kept doing so, so you heard two. Removed rather
    //  than left half-working.
    readonly property bool dndMutesEventSounds: Prefs.bool("dndMutesEventSounds", true)

    //  ---- bar popups ---------------------------------------------------
    readonly property bool barPopups: Prefs.bool("barPopups", true)
    readonly property int popupDelay: 220
    readonly property int popupPadding: root.panelPadding
    //  Colour the battery meter green/red instead of monochrome.
    readonly property bool batteryColorCoded: true
    //  Below this, on battery, the bar item itself goes red - not just the
    //  meter inside the popup you have to hover to see.
    readonly property int batteryWarnPercent: 25

    //  ---- pickers and screenshots --------------------------------------
    readonly property int pickerWidth: 620
    readonly property int pickerMaxHeight: 420
    readonly property int pickerRowHeight: root.launcherRowHeight
    //  Where screenshots land is decided by the `mono-shot` helper, not
    //  from here. There used to be a screenshotDir here that nothing read,
    //  so editing it did nothing - worse than no setting at all. Edit
    //  mono-shot if you want to move them.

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
            "label": "battery",
            "urgency": "normal",
            "sound": false,
            "brightness": 0,
            "profile": ""
        },
        {
            "at": 20,
            "label": "battery low",
            "urgency": "critical",
            "sound": false,
            "brightness": 35,
            "profile": "power-saver"
        },
        {
            "at": 10,
            "label": "battery critical",
            "urgency": "critical",
            "sound": true,
            "brightness": 10,
            "profile": "power-saver"
        }
    ]
    readonly property string batteryAlertSound: "/usr/share/sounds/freedesktop/stereo/dialog-warning.oga"

    //  ---- power source sounds ---------------------------------------------
    //  Played on a real AC transition only: not at login, and not when the
    //  shell reloads while already plugged in. Set either to "" to disable.
    //  `ls /usr/share/sounds/freedesktop/stereo/` for the rest of the set.

    readonly property string acPlugSound: "/usr/share/sounds/freedesktop/stereo/power-plug.oga"
    readonly property string acUnplugSound: ""

    //  ---- dotfiles --------------------------------------------------------
    //  The picker is a front end for the `mono-dots` CLI, which is where the
    //  git work happens. Everything here is about the panel.
    readonly property string dotsBin: Quickshell.env("HOME") + "/.config/hypr/bin/mono-dots"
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
    readonly property int cursorOffset: 1
    readonly property int cursorBlinkMs: 500

    //  ---- media ---------------------------------------------------------
    //  The MPRIS item sits in the left section, after the window title, and
    //  disappears entirely when no player is running.
    readonly property bool barShowMedia: Prefs.bool("barShowMedia", true)

    //  ---- power ---------------------------------------------------------
    //  Follow the power source. A profile you pick by hand in the bar sticks
    //  until the next time you plug in or unplug, so this never fights you.
    //  "power-saver", "balanced" or "performance".
    //  How long to let UPower settle before treating an onBattery change as
    //  a real plug/unplug rather than startup probing.
    readonly property int powerProfileArmMs: 5000

    //  ---- cheat sheet ---------------------------------------------------
    //  Show only binds you wrote a description for. Without this the sheet
    //  fills with rows like "HL.Dispatcher(focus) 48" - the raw dispatcher
    //  and a line number - for every arrow-key duplicate, every one of the
    //  twenty workspace binds, and every media key printed on the keyboard
    //  anyway. Set false to see every bind Hyprland knows about.
    readonly property bool cheatsheetDescribedOnly: true
    readonly property int cheatsheetWidth: 760
    readonly property int cheatsheetMaxHeight: 520
    //  Width of the key column. Widen if your longest combo elides.
    readonly property int cheatsheetKeyWidth: 190

    //  ---- animation --------------------------------------------------
    readonly property int animFast: 60
    readonly property int animNormal: 100
}
