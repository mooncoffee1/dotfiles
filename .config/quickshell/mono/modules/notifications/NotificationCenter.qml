//  mono :: control centre
//
//  The right-edge panel: who you are, what is playing, four switches,
//  what has arrived, and a calendar.
//
//  Toggled from the bar, or with: qs -c mono ipc call notifications toggle
//
//  The shape is fixed on purpose. The header, the player and the
//  switches sit at the top and the calendar is pinned to the bottom,
//  because things you reach for should be in the same place every time
//  you open the panel. Only the notification feed between them scrolls,
//  and it takes whatever room the calendar is not using.
//
//  Deliberately one panel, not a settings application. The things in
//  here are worth a click while you are mid-task; anything you would set
//  once and forget belongs in Config.qml, where it can carry a comment
//  saying why.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Networking
import Quickshell.Bluetooth
import qs.config
import "../../components/Navigation.js" as Nav
import qs.components
import qs.services

Scope {
    id: root

    property bool isOpen: false
    property var targetScreen: null

    //  Folded or not, remembered between sessions.
    property bool calendarOpen: Prefs.bool("centreCalendar", false)
    property int monthOffset: 0
    property int quickIndex: -1

    readonly property int pad: Config.panelPadding

    function activateQuick(details: bool): void {
        const index = root.quickIndex;
        if (index < 0) return;
        if (index === 0) { if (details) netPanel.open(); else centre.toggleWifi(); }
        else if (index === 1) { if (details) btPanel.open(); else centre.toggleBt(); }
        else if (index === 2) { if (details) centre.pickCaffeine(); else Caffeine.toggle(); }
        else if (index === 3) { if (details) audioPanel.open("output"); else Audio.toggleMute(); }
    }

    function toggle(): void {
        if (root.isOpen) root.close();
        else root.open();
    }

    function open(): void {
        const name = Hyprland.focusedMonitor?.name ?? "";
        root.targetScreen = Quickshell.screens[0] ?? null;
        for (const screen of Quickshell.screens) {
            if (screen.name === name) { root.targetScreen = screen; break; }
        }
        root.monthOffset = 0;
        root.quickIndex = -1;
        root.isOpen = true;
        Notifs.markRead();
        Qt.callLater(() => {
            if (root.isOpen) { grab.active = true; if (!netPanel.shown && !btPanel.shown && !audioPanel.shown && !chooser.visible) keyTarget.forceActiveFocus(); }
        });
    }

    function close(): void {
        //  All three cards hold something while they are up - a scan, a
        //  pipewire binding - so they are shut explicitly rather than
        //  just hidden along with the window.
        netPanel.close();
        btPanel.close();
        audioPanel.close();
        chooser.close();
        root.isOpen = false;
        grab.active = false;
    }

    //  A bar item can ask for the centre with a particular card already
    //  open, so one click lands where you were going.
    Connections {
        target: Centre

        //  No type annotation on the parameter: Qt refuses them in
        //  signal handlers, and the refusal is silent - the connection
        //  simply never forms and the bar click goes nowhere.
        function onRequested(card) {
            if (root.isOpen) {
                netPanel.close(); btPanel.close(); audioPanel.close(); chooser.close();
            }
            root.open();
            if (card === "wifi")
                netPanel.open();
            else if (card === "bluetooth")
                btPanel.open();
            else if (card === "output" || card === "input")
                audioPanel.open(card);
        }
    }

    HyprlandFocusGrab {
        id: grab
        windows: [win]
        onCleared: root.close()
    }

    //  Popups stand down while this is up: it covers the corner they
    //  appear in, and the feed below shows the same notification anyway.
    Binding {
        target: Notifs
        property: "centreOpen"
        value: root.isOpen
    }

    PanelWindow {
        id: win

        visible: root.isOpen
        screen: root.targetScreen

        WlrLayershell.namespace: "mono-notification-centre"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        anchors { top: true; bottom: true; right: true }

        exclusionMode: ExclusionMode.Normal
        implicitWidth: Config.notifCenterWidth
        color: Theme.bg

        Item {
            id: keyTarget

            anchors.fill: parent
            focus: true

            Keys.onDownPressed: root.quickIndex = (root.quickIndex + 1) % 4
            Keys.onUpPressed: root.quickIndex = root.quickIndex < 0 ? 3 : (root.quickIndex + 3) % 4
            Keys.onReturnPressed: root.activateQuick(false)
            Keys.onEnterPressed: root.activateQuick(false)
            Keys.onRightPressed: root.activateQuick(true)
            Keys.onPressed: event => Nav.handle(event, delta => root.quickIndex = ((root.quickIndex + delta) % 4 + 4) % 4, null, () => root.quickIndex = 0, () => root.quickIndex = 3, null)
            Keys.onEscapePressed: {
                if (chooser.visible)
                    chooser.close();
                else if (netPanel.shown)
                    netPanel.close();
                else if (btPanel.shown)
                    btPanel.close();
                else if (audioPanel.shown)
                    audioPanel.close();
                else
                    root.close();
            }

            Connections {
                target: root
                function onIsOpenChanged() {
                    if (root.isOpen) keyTarget.forceActiveFocus();
                }
            }

            //  Each card takes the keyboard while it is up. Handing it
            //  back on the way out is what makes escape close the centre
            //  afterwards instead of going nowhere.
            Connections {
                target: netPanel
                function onShownChanged() {
                    if (!netPanel.shown && root.isOpen) keyTarget.forceActiveFocus();
                }
            }

            Connections {
                target: btPanel
                function onShownChanged() {
                    if (!btPanel.shown && root.isOpen) keyTarget.forceActiveFocus();
                }
            }

            Connections {
                target: audioPanel
                function onShownChanged() {
                    if (!audioPanel.shown && root.isOpen) keyTarget.forceActiveFocus();
                }
            }

            Connections {
                target: chooser
                function onVisibleChanged() {
                    if (!chooser.visible && root.isOpen) keyTarget.forceActiveFocus();
                }
            }
        }

        Rectangle {
            id: edge

            anchors.left: parent.left
            width: 1
            height: parent.height
            color: Theme.border
        }

        //  ---- who and where ---------------------------------------------
        Item {
            id: header

            anchors.top: parent.top
            anchors.left: edge.right
            anchors.right: parent.right
            height: 54

            Column {
                x: root.pad
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1

                MonoText {
                    text: centre.user + "@" + centre.host
                    color: Theme.fg
                    font.family: Config.fontMono
                    font.letterSpacing: 0
                }


            }

            Row {
                id: actions

                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Action {
                    label: Notifs.dnd ? "dnd [x]" : "dnd [ ]"
                    lit: Notifs.dnd
                    onActivated: Notifs.toggleDnd()
                }

            }
        }

        MonoDivider {
            id: headerLine

            anchors.top: header.bottom
            anchors.left: edge.right
            anchors.right: parent.right
            height: 1
            color: Theme.border
        }

        //  ---- the part that never moves ----------------------------------
        Column {
            id: fixedTop

            anchors.top: headerLine.bottom
            anchors.topMargin: 14
            anchors.left: edge.right
            anchors.leftMargin: root.pad
            anchors.right: parent.right
            anchors.rightMargin: root.pad + 4
            spacing: 12

            //  ---- what is playing ------------------------------------
            Rectangle {
                width: parent.width
                implicitHeight: body.height + 8
                height: implicitHeight
                visible: centre.player !== null
                color: "transparent"
                border.width: 0

                //  An Item rather than a Row: a positioner refuses to let
                //  its children anchor, and these two want centring
                //  against each other rather than both pinned to the top.
                Item {
                    id: body

                    x: 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: Math.max(vis.height, info.height)

                    CentreVisualizer {
                        id: vis

                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        running: root.isOpen && centre.playing && !netPanel.shown && !btPanel.shown && !audioPanel.shown && !chooser.visible
                    }

                    Column {
                        id: info

                        anchors.left: vis.right
                        anchors.leftMargin: 12
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        Item {
                            width: parent.width
                            height: who.implicitHeight

                            MonoText {
                                id: who

                                width: parent.width - playState.width - 8
                                elide: Text.ElideRight
                                text: centre.identity.toLowerCase()
                                color: Theme.fgDim
                                font.pixelSize: Config.fontSmall
                                font.letterSpacing: 1
                            }

                            MonoText {
                                id: playState

                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: centre.playing ? "playing >" : "paused ||"
                                color: centre.playing ? Theme.fg : Theme.fgDim
                                font.pixelSize: Config.fontSmall
                            }
                        }

                        MonoText {
                            width: parent.width
                            elide: Text.ElideRight
                            text: centre.cleanTitle
                            color: Theme.fg
                        }

                        MonoText {
                            width: parent.width
                            elide: Text.ElideRight
                            text: centre.trackArtist
                            color: Theme.fgFaint
                            font.pixelSize: Config.fontSmall
                            visible: text !== ""
                        }

                        //  Elapsed on the left, the bar between, total on
                        //  the right - both ends fixed so the bar is the
                        //  only thing that moves as the track plays.
                        Item {
                            width: parent.width
                            height: elapsed.implicitHeight

                            MonoText {
                                id: elapsed

                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: centre.clock(centre.position)
                                color: Theme.fgDim
                                font.pixelSize: Config.fontSmall
                            }

                            MonoText {
                                id: total

                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: centre.hasProgress ? centre.clock(centre.heldLength) : "--:--"
                                color: Theme.fgDim
                                font.pixelSize: Config.fontSmall
                            }

                            SegmentMeter {
                                anchors.left: elapsed.right
                                anchors.leftMargin: 8
                                anchors.right: total.left
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                value: centre.hasProgress
                                    ? centre.position / centre.heldLength : 0
                            }
                        }

                        Row {
                            spacing: 6

                            Action { label: "|<"; onActivated: centre.player?.previous() }

                            Action {
                                label: centre.playing ? "||" : "|>"
                                primary: true
                                onActivated: centre.player?.togglePlaying()
                            }

                            Action { label: ">|"; onActivated: centre.player?.next() }
                            Action { label: "open"; onActivated: centre.player?.raise() }
                        }
                    }
                }
            }

            //  ---- four switches --------------------------------------
            SectionHead { text: "quick settings"; trailing: "04" }

            Column {
                width: parent.width
                spacing: 2

                CentreTile {
                    width: parent.width
                    caption: "network"
                    keyboardSelected: root.quickIndex === 0
                    pointerSelectionAllowed: root.quickIndex < 0
                    state_: centre.ssid !== "" ? centre.ssid : "on"
                    on: centre.wifiOn
                    hint: "click on/off · right networks"

                    onClicked: { root.quickIndex = -1; centre.toggleWifi(); }
                    onRightClicked: netPanel.open()
                }

                CentreTile {
                    width: parent.width
                    caption: "bluetooth"
                    keyboardSelected: root.quickIndex === 1
                    pointerSelectionAllowed: root.quickIndex < 0
                    state_: centre.btDevices + " linked"
                    on: centre.btOn
                    hint: "click on/off · right devices"

                    onClicked: { root.quickIndex = -1; centre.toggleBt(); }
                    onRightClicked: btPanel.open()
                }

                CentreTile {
                    width: parent.width
                    caption: "caffeine"
                    keyboardSelected: root.quickIndex === 2
                    pointerSelectionAllowed: root.quickIndex < 0
                    state_: Caffeine.until > 0 ? Caffeine.minutesLeft + " min left" : "no sleep"
                    on: Caffeine.active
                    symbol: Caffeine.active ? "~uD" : "uD"
                    hint: "click hold · right timed"

                    onClicked: { root.quickIndex = -1; Caffeine.toggle(); }
                    onRightClicked: centre.pickCaffeine()
                }

                CentreTile {
                    width: parent.width
                    caption: "sound"
                    keyboardSelected: root.quickIndex === 3
                    pointerSelectionAllowed: root.quickIndex < 0
                    symbol: Audio.muted ? ">.." : ">))"
                    state_: Audio.muted ? "muted" : Audio.percent + "%"
                    on: !Audio.muted && Audio.ready
                    warn: Audio.muted
                    hint: "click mute · right mixer"

                    onClicked: { root.quickIndex = -1; Audio.toggleMute(); }
                    onRightClicked: audioPanel.open("output")
                }
            }
        }

        //  ---- what arrived ------------------------------------------------
        //  The panel holds three things that have nothing to do with
        //  each other, so each gets a line of its own to sit behind.
        MonoDivider {
            id: feedRule

            anchors.top: fixedTop.bottom
            anchors.topMargin: 16
            anchors.left: edge.right
            anchors.right: parent.right
            height: 1
            color: Theme.border
        }

        Item {
            id: feedHead

            anchors.top: feedRule.bottom
            anchors.topMargin: 12
            anchors.left: edge.right
            anchors.leftMargin: root.pad
            anchors.right: parent.right
            anchors.rightMargin: root.pad + 4
            height: clearAll.height

            SectionHead {
                anchors.left: parent.left
                anchors.right: clearAll.left
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                text: "notifications"
                trailing: String(Notifs.history.length).padStart(2, "0")
            }

            //  Next to the thing it clears rather than up in the header,
            //  where it sat beside dnd and looked like a sibling of it.
            Action {
                id: clearAll

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                label: "clear"
                dim: !Notifs.hasHistory
                onActivated: {
                    Notifs.dismissAll();
                    Notifs.clearHistory();
                }
            }
        }

        //  The feed takes whatever is left between the switches and the
        //  calendar, so folding the calendar away gives its room to the
        //  notifications rather than leaving a gap.
        Flickable {
            id: feed

            anchors.top: feedHead.bottom
            anchors.topMargin: 8
            anchors.bottom: calendarRule.top
            anchors.bottomMargin: 12
            anchors.left: edge.right
            anchors.leftMargin: root.pad
            anchors.right: parent.right
            anchors.rightMargin: root.pad + 4

            contentHeight: feedBody.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            Column {
                id: feedBody

                width: feed.width
                spacing: 0

                Rectangle {
                    width: parent.width
                    height: Notifs.dnd ? 28 : 0
                    visible: Notifs.dnd
                    color: Theme.surface

                    MonoText {
                        anchors.centerIn: parent
                        text: "do not disturb - popups and alert sounds are off"
                        color: Theme.fgDim
                        font.pixelSize: Config.fontSmall
                    }
                }

                Repeater {
                    model: ScriptModel {
                        values: root.isOpen ? Notifs.history : []
                        objectProp: "key"
                    }

                    CentreNotification {}
                }
            }
        }

        //  Sits over the feed rather than in it, so it centres on the
        //  space the feed was given instead of on its own height.
        Item {
            anchors.fill: feed
            visible: !Notifs.hasHistory

            CentreEmpty {
                width: parent.width
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        ScrollRail {
            anchors.right: parent.right
            anchors.rightMargin: 4
            anchors.top: feed.top
            anchors.bottom: feed.bottom
            target: feed
        }

        MonoDivider {
            id: calendarRule

            anchors.bottom: calendar.top
            anchors.bottomMargin: 14
            anchors.left: edge.right
            anchors.right: parent.right
            height: 1
            color: Theme.border
        }

        //  ---- the calendar, pinned to the bottom ---------------------------
        Column {
            id: calendar

            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14
            anchors.left: edge.right
            anchors.leftMargin: root.pad
            anchors.right: parent.right
            anchors.rightMargin: root.pad + 4
            spacing: 6

            SectionHead {
                width: parent.width
                text: "calendar"
                trailing: root.calendarOpen ? "[-] hide" : "[+] show"
                trailingColor: fold.containsMouse ? Theme.fg : Theme.fgFaint

                MouseArea {
                    id: fold

                    anchors.fill: parent
                    hoverEnabled: true

                    //  Remembered, so it comes back the way you left it.
                    onClicked: {
                        root.calendarOpen = !root.calendarOpen;
                        Prefs.set("centreCalendar", root.calendarOpen);
                    }
                }
            }

            Item {
                width: parent.width
                height: 22
                visible: root.calendarOpen

                MonoText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.formatDateTime(centre.shownMonth, "MMMM yyyy").toLowerCase()
                    color: Theme.fgDim
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Action { label: "<"; onActivated: root.monthOffset -= 1 }

                    Action {
                        label: "today"
                        dim: root.monthOffset === 0
                        onActivated: root.monthOffset = 0
                    }

                    Action { label: ">"; onActivated: root.monthOffset += 1 }
                }
            }

            MonthGrid {
                width: parent.width
                visible: root.calendarOpen
                month: centre.shownMonth
                today: centre.now
            }
        }

        CentreNetwork {
            id: netPanel

            anchors.fill: parent
        }

        CentreAudio {
            id: audioPanel

            anchors.fill: parent
        }

        CentreBluetooth {
            id: btPanel

            anchors.fill: parent
        }

        ChoiceOverlay {
            id: chooser
            searchable: false

            anchors.fill: parent

            onChosen: value => {
                if (value < 0)
                    Caffeine.release();
                else if (value === 0)
                    Caffeine.hold();
                else
                    Caffeine.holdFor(value);
            }
        }
    }

    //  ---- the readings the panel draws from -------------------------------
    QtObject {
        id: centre

        readonly property string user: Quickshell.env("USER") ?? "user"
        property string host: "host"

        //  The clock only runs while the panel is open, and only to the
        //  minute: the calendar needs today's date, nothing needs seconds.
        readonly property var now: wallClock.date
        readonly property var shownMonth: {
            const d = new Date(centre.now);
            d.setDate(1);
            d.setMonth(d.getMonth() + root.monthOffset);
            return d;
        }

        readonly property var players: Array.from(Mpris.players?.values ?? [])
        readonly property var player: {
            const list = centre.players;
            for (let i = 0; i < list.length; i++) {
                if (list[i]?.playbackState === MprisPlaybackState.Playing)
                    return list[i];
            }
            return list.length > 0 ? list[0] : null;
        }
        readonly property bool playing: centre.player?.playbackState === MprisPlaybackState.Playing

        readonly property string identity: String(centre.player?.identity ?? "").trim()
        readonly property string trackArtist: String(centre.player?.trackArtist ?? "").trim()

        //  Browser players hand over the tab title verbatim, which carries
        //  two bits of noise worth nothing: the unread-count prefix and a
        //  site suffix the window title already shows you.
        readonly property string cleanTitle: {
            let title = String(centre.player?.trackTitle ?? "").trim();
            title = title.replace(/^\(\d+\)\s*/, "");
            title = title.replace(/\s+[-–—]\s+(YouTube|SoundCloud|Spotify)$/i, "");
            return title.trim();
        }

        readonly property real position: Number(centre.player?.position ?? 0) || 0

        //  Two separate ways length lies. With lengthSupported false,
        //  `length` returns `position` instead, so a meter would read full
        //  for ever; and some players publish mpris:length as LLONG_MAX,
        //  which arrives as about 9.2e12. Anything over a day is not a
        //  track. Both values are seconds, not microseconds.
        readonly property real rawLength: {
            const p = centre.player;
            if (!p || !p.lengthSupported)
                return 0;
            return Number(p.length) || 0;
        }

        function sane(v: real): bool {
            return v > 0 && v < 86400;
        }

        //  Players drop their metadata for a moment at the oddest times -
        //  a buffer, a tab in the background, a codec change - and a bar
        //  bound straight to `length` disappears with it and only comes
        //  back when you hit play again. So the last sane length is held
        //  until the track itself changes, and a blink costs nothing.
        readonly property string trackKey: centre.identity + "|" + centre.cleanTitle
        property real heldLength: 0

        onRawLengthChanged: {
            if (centre.sane(centre.rawLength))
                centre.heldLength = centre.rawLength;
        }

        onTrackKeyChanged: {
            centre.heldLength = centre.sane(centre.rawLength) ? centre.rawLength : 0;
        }

        readonly property bool hasProgress: centre.heldLength > 0

        function clock(sec: real): string {
            if (!(sec >= 0))
                return "0:00";
            const s = Math.floor(sec % 60);
            const m = Math.floor(sec / 60) % 60;
            const h = Math.floor(sec / 3600);
            const mm = h > 0 ? String(m).padStart(2, "0") : String(m);
            return (h > 0 ? h + ":" : "") + mm + ":" + String(s).padStart(2, "0");
        }

        readonly property bool nmAvailable: Networking.backend === NetworkBackendType.NetworkManager
        readonly property var wifi: Array.from(Networking.devices?.values ?? [])
            .find(d => d.type === DeviceType.Wifi) || null
        readonly property bool wifiOn: centre.nmAvailable
            && Networking.wifiEnabled && Networking.wifiHardwareEnabled

        readonly property string ssid: {
            const n = Array.from(centre.wifi?.networks?.values ?? []).find(x => x.connected);
            return n ? String(n.name ?? "") : "";
        }

        readonly property var adapter: Bluetooth.defaultAdapter
        readonly property bool btOn: centre.adapter?.enabled ?? false
        readonly property int btDevices: Array.from(Bluetooth.devices?.values ?? [])
            .filter(d => d?.connected).length

        function toggleWifi(): void {
            try {
                Networking.wifiEnabled = !Networking.wifiEnabled;
            } catch (e) {
                //  Older builds do not let this be written. Nothing to
                //  say about it on a tile this size.
            }
        }

        function toggleBt(): void {
            try {
                centre.adapter.enabled = !centre.adapter.enabled;
            } catch (e) {
            }
        }

        function pickCaffeine(): void {
            chooser.title = "keep awake for";
            chooser.items = [
                { "label": "30 minutes", "detail": "", "current": false, "value": 30 },
                { "label": "1 hour", "detail": "", "current": false, "value": 60 },
                { "label": "3 hours", "detail": "", "current": false, "value": 180 },
                { "label": "8 hours", "detail": "", "current": false, "value": 480 },
                { "label": "until I turn it off", "detail": "",
                  "current": Caffeine.active && Caffeine.until === 0, "value": 0 },
                { "label": "off", "detail": "", "current": !Caffeine.active, "value": -1 }
            ];
            chooser.open();
        }

    }

    SystemClock {
        id: wallClock

        enabled: root.isOpen
        precision: SystemClock.Minutes
    }

    //  MPRIS never pushes position - reading it gives the current value,
    //  but nothing says it moved. So poll, and only while someone is
    //  looking: the panel open, the track playing.
    Timer {
        interval: 1000
        repeat: true
        running: root.isOpen && centre.playing && centre.hasProgress
            && !netPanel.shown && !btPanel.shown && !audioPanel.shown && !chooser.visible

        onTriggered: centre.player.positionChanged()
    }

    Process {
        id: hostname

        running: true
        command: ["sh", "-c", "cat /etc/hostname 2>/dev/null"]

        stdout: StdioCollector {
            id: hostOut

            onStreamFinished: {
                const v = String(hostOut.text).trim();
                if (v !== "")
                    centre.host = v;
            }
        }
    }
}
