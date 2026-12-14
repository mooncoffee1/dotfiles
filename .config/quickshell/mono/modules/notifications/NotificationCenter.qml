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
import Quickshell.Services.Pipewire
import Quickshell.Networking
import Quickshell.Bluetooth
import qs.config
import qs.components
import qs.services

Scope {
    id: root

    property bool isOpen: false
    property var targetScreen: null

    //  Folded or not, remembered between sessions.
    property bool calendarOpen: Prefs.bool("centreCalendar", false)
    property int monthOffset: 0

    readonly property int pad: 16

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
        root.isOpen = true;
        Notifs.markRead();
        Qt.callLater(() => {
            if (root.isOpen) { grab.active = true; keyTarget.forceActiveFocus(); }
        });
    }

    function close(): void {
        //  Both panels scan while they are up, so they are shut
        //  explicitly rather than just hidden with the window.
        netPanel.close();
        btPanel.close();
        root.isOpen = false;
        grab.active = false;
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

            Keys.onEscapePressed: {
                if (netPanel.shown)
                    netPanel.close();
                else if (btPanel.shown)
                    btPanel.close();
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

                //  Drawn long and cut to fit, so it ends before the
                //  buttons rather than running underneath them.
                MonoText {
                    width: win.width - root.pad - actions.width - 26
                    clip: true
                    text: "=".repeat(200)
                    color: Theme.fgFaint
                    font.family: Config.fontMono
                    font.pixelSize: Config.fontSmall
                    font.letterSpacing: 0
                    opacity: 0.6
                }
            }

            Row {
                id: actions

                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Action {
                    label: "dnd"
                    lit: Notifs.dnd
                    onActivated: Notifs.toggleDnd()
                }

            }
        }

        Rectangle {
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
                implicitHeight: body.height + 22
                height: implicitHeight
                visible: centre.player !== null
                color: "transparent"
                border.width: 1
                border.color: Theme.border

                //  An Item rather than a Row: a positioner refuses to let
                //  its children anchor, and these two want centring
                //  against each other rather than both pinned to the top.
                Item {
                    id: body

                    x: 11
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 22
                    height: Math.max(vis.height, info.height)

                    CentreVisualizer {
                        id: vis

                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        running: root.isOpen && centre.playing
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
                                text: centre.playing ? "playing" : "paused"
                                color: centre.playing ? Theme.good : Theme.fgFaint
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
                                label: centre.playing ? "||" : ">"
                                lit: centre.playing
                                onActivated: centre.player?.togglePlaying()
                            }

                            Action { label: ">|"; onActivated: centre.player?.next() }
                            Action { label: "open"; onActivated: centre.player?.raise() }
                        }
                    }
                }
            }

            //  ---- four switches --------------------------------------
            Grid {
                width: parent.width
                columns: 2
                spacing: 8

                CentreTile {
                    width: (fixedTop.width - 8) / 2
                    caption: "network"
                    state_: centre.ssid !== "" ? centre.ssid : "on"
                    on: centre.wifiOn
                    hint: "click on/off · right networks"

                    onClicked: centre.toggleWifi()
                    onRightClicked: netPanel.open()
                }

                CentreTile {
                    width: (fixedTop.width - 8) / 2
                    caption: "bluetooth"
                    state_: centre.btDevices + " linked"
                    on: centre.btOn
                    hint: "click on/off · right devices"

                    onClicked: centre.toggleBt()
                    onRightClicked: btPanel.open()
                }

                CentreTile {
                    width: (fixedTop.width - 8) / 2
                    caption: "caffeine"
                    state_: Caffeine.until > 0 ? Caffeine.minutesLeft + " min left" : "no sleep"
                    on: Caffeine.active
                    tone: Theme.good
                    hint: "click hold · right timed"

                    onClicked: Caffeine.toggle()
                    onRightClicked: centre.pickCaffeine()
                }

                CentreTile {
                    width: (fixedTop.width - 8) / 2
                    caption: "microphone"
                    state_: Audio.micMuted ? "muted" : Audio.micPercent + "%"
                    on: !Audio.micMuted && Audio.micReady
                    warn: Audio.micMuted
                    hint: "click mute · right device"

                    onClicked: Audio.toggleMicMute()
                    onRightClicked: centre.pickDevice(false)
                }
            }
        }

        //  ---- what arrived ------------------------------------------------
        //  The panel holds three things that have nothing to do with
        //  each other, so each gets a line of its own to sit behind.
        Rectangle {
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
                trailing: Notifs.hasHistory ? String(Notifs.history.length) : ""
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
                        values: Notifs.history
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

        Rectangle {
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
                trailing: root.calendarOpen ? "hide" : "show"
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

        CentreBluetooth {
            id: btPanel

            anchors.fill: parent
        }

        ChoiceOverlay {
            id: chooser

            anchors.fill: parent

            onChosen: value => {
                if (centre.pickMode === "caffeine") {
                    if (value < 0)
                        Caffeine.release();
                    else if (value === 0)
                        Caffeine.hold();
                    else
                        Caffeine.holdFor(value);
                } else if (centre.pickMode === "sink") {
                    Pipewire.preferredDefaultAudioSink = value;
                } else {
                    Pipewire.preferredDefaultAudioSource = value;
                }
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

        //  The chooser is one overlay used by three callers, so it has
        //  to be told what the answer means.
        property string pickMode: "sink"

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

        //  Every node is tracked before being classified: properties are
        //  empty until a node is bound, so filtering on media.class to
        //  decide what to track matches nothing.
        readonly property var allNodes: Pipewire.nodes?.values ?? []

        function devicesOf(wanted: string): var {
            const out = [];
            for (let i = 0; i < centre.allNodes.length; i++) {
                if (String(centre.allNodes[i]?.properties?.["media.class"] ?? "") === wanted)
                    out.push(centre.allNodes[i]);
            }
            return out;
        }

        function pickCaffeine(): void {
            centre.pickMode = "caffeine";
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

        function pickDevice(output: bool): void {
            centre.pickMode = output ? "sink" : "source";
            const list = centre.devicesOf(output ? "Audio/Sink" : "Audio/Source");
            const chosen = output ? Pipewire.defaultAudioSink : Pipewire.defaultAudioSource;
            const out = [];
            for (let i = 0; i < list.length; i++) {
                const d = String(list[i]?.description ?? "").trim();
                out.push({
                    "label": d !== "" ? d : String(list[i]?.name ?? "unknown"),
                    "detail": list[i] === chosen ? "in use" : "",
                    "current": list[i] === chosen,
                    "value": list[i]
                });
            }
            chooser.title = output ? "output device" : "input device";
            chooser.items = out;
            chooser.open();
        }
    }

    SystemClock {
        id: wallClock

        enabled: root.isOpen
        precision: SystemClock.Minutes
    }

    //  Bound while the panel is open so the pickers have names to show,
    //  and dropped with it.
    PwObjectTracker {
        objects: root.isOpen ? centre.allNodes : []
    }

    //  MPRIS never pushes position - reading it gives the current value,
    //  but nothing says it moved. So poll, and only while someone is
    //  looking: the panel open, the track playing.
    Timer {
        interval: 1000
        repeat: true
        running: root.isOpen && centre.playing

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
