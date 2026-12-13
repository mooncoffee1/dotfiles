//  mono :: control centre
//
//  The right-edge panel. It began as a notification list and is now the
//  place the shell puts everything you reach for without leaving what
//  you are doing: who you are, what is playing, four switches, what has
//  arrived, and a calendar you can fold away.
//
//  Toggled from the bar, or with: qs -c mono ipc call notifications toggle
//
//  Deliberately one panel, not a settings application. The things in
//  here are the ones worth a click while you are mid-task; anything you
//  would set once and forget belongs in Config.qml, where it can carry
//  a comment saying why.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications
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
        root.isOpen = false;
        grab.active = false;
    }

    HyprlandFocusGrab {
        id: grab
        windows: [win]
        onCleared: root.close()
    }

    //  Popups stand down while this is up: it covers the corner they
    //  appear in, and the list below shows the same notification anyway.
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

            Keys.onEscapePressed: root.close()

            Connections {
                target: root
                function onIsOpenChanged() {
                    if (root.isOpen) keyTarget.forceActiveFocus();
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
                x: 16
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1

                MonoText {
                    text: centre.user + "@" + centre.host
                    color: Theme.fg
                    font.family: Config.fontMono
                    font.letterSpacing: 0
                }

                MonoText {
                    width: win.width - 32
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
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Action {
                    label: "dnd"
                    lit: Notifs.dnd
                    onActivated: Notifs.toggleDnd()
                }

                Action {
                    label: "clear"
                    dim: !Notifs.hasHistory
                    onActivated: {
                        Notifs.dismissAll();
                        Notifs.clearHistory();
                    }
                }

                Action {
                    label: "x"
                    onActivated: root.close()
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

        //  ---- everything else scrolls ------------------------------------
        Flickable {
            id: flick

            anchors.top: headerLine.bottom
            anchors.left: edge.right
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            contentHeight: body.implicitHeight + 24
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            Column {
                id: body

                x: 16
                y: 14
                width: win.width - 36
                spacing: 12

                //  ---- what is playing ------------------------------------
                Rectangle {
                    width: parent.width
                    implicitHeight: media.implicitHeight + 22
                    height: implicitHeight
                    visible: centre.player !== null
                    color: "transparent"
                    border.width: 1
                    border.color: Theme.border

                    Column {
                        id: media

                        x: 12
                        y: 11
                        width: parent.width - 24
                        spacing: 4

                        Item {
                            width: parent.width
                            height: who.implicitHeight

                            MonoText {
                                id: who

                                width: parent.width * 0.6
                                elide: Text.ElideRight
                                text: String(centre.player?.identity ?? "").toLowerCase()
                                color: Theme.fgDim
                                font.pixelSize: Config.fontSmall
                                font.letterSpacing: 1
                            }

                            MonoText {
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
                            text: String(centre.player?.trackTitle ?? "")
                            color: Theme.fg
                        }

                        MonoText {
                            width: parent.width
                            elide: Text.ElideRight
                            text: String(centre.player?.trackArtist ?? "")
                            color: Theme.fgFaint
                            font.pixelSize: Config.fontSmall
                            visible: text !== ""
                        }

                        SegmentMeter {
                            width: parent.width
                            visible: centre.hasProgress
                            value: centre.hasProgress
                                ? centre.player.position / centre.player.length : 0
                            label: centre.hasProgress ? centre.clock(centre.player.position) : ""
                            widest: "8:88:88"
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
                            Action { label: "raise"; onActivated: centre.player?.raise() }
                        }
                    }
                }

                //  ---- four switches --------------------------------------
                Grid {
                    width: parent.width
                    columns: 2
                    spacing: 8

                    Toggle {
                        width: (body.width - 8) / 2
                        caption: "network"
                        state_: centre.wifiOn ? centre.ssid !== "" ? centre.ssid : "on" : "off"
                        on: centre.wifiOn
                        hint: "click on/off  ·  right nmtui"

                        onClicked: centre.toggleWifi()
                        onRightClicked: Quickshell.execDetached([Config.terminal, "-e", "nmtui"])
                    }

                    Toggle {
                        width: (body.width - 8) / 2
                        caption: "bluetooth"
                        state_: centre.btOn ? centre.btDevices + " linked" : "off"
                        on: centre.btOn
                        hint: "click on/off"

                        onClicked: centre.toggleBt()
                    }

                    Toggle {
                        width: (body.width - 8) / 2
                        caption: "volume"
                        state_: Audio.muted ? "muted" : Audio.percent + "%"
                        on: !Audio.muted && Audio.ready
                        warn: Audio.muted
                        hint: "click mute  ·  right device"

                        onClicked: Audio.toggleMute()
                        onRightClicked: centre.pickDevice(true)
                    }

                    Toggle {
                        width: (body.width - 8) / 2
                        caption: "microphone"
                        state_: Audio.micMuted ? "muted" : Audio.micPercent + "%"
                        on: !Audio.micMuted && Audio.micReady
                        warn: Audio.micMuted
                        hint: "click mute  ·  right device"

                        onClicked: Audio.toggleMicMute()
                        onRightClicked: centre.pickDevice(false)
                    }
                }

                VolumeControl {
                    width: parent.width
                    value: Audio.volume
                    label: Audio.muted ? "mute" : Audio.percent + "%"
                    fill: Audio.muted && Config.meterColorCoded ? Theme.bad : Theme.fg

                    onAdjusted: v => Audio.setVolume(v)
                    onToggled: Audio.toggleMute()
                }

                //  ---- what arrived ---------------------------------------
                SectionHead {
                    text: "notifications"
                    trailing: Notifs.hasHistory ? String(Notifs.history.length) : ""
                }

                MonoText {
                    text: "nothing yet"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                    visible: !Notifs.hasHistory
                }

                Rectangle {
                    width: parent.width
                    height: 28
                    visible: Notifs.dnd
                    color: Theme.surface

                    MonoText {
                        anchors.centerIn: parent
                        text: "do not disturb - popups and alert sounds are off"
                        color: Theme.fgDim
                        font.pixelSize: Config.fontSmall
                    }
                }

                Column {
                    width: parent.width
                    spacing: 0

                    Repeater {
                        model: ScriptModel {
                            values: Notifs.history
                            objectProp: "key"
                        }

                        NotificationRow {}
                    }
                }

                //  ---- the calendar, folded or not -------------------------
                SectionHead {
                    id: calHead

                    text: "calendar"
                    trailing: root.calendarOpen ? "hide" : "show"
                    trailingColor: calFold.containsMouse ? Theme.fg : Theme.fgFaint

                    MouseArea {
                        id: calFold

                        anchors.fill: parent
                        hoverEnabled: true

                        //  Remembered, so it comes back the way you left it.
                        onClicked: {
                            root.calendarOpen = !root.calendarOpen;
                            Prefs.set("centreCalendar", root.calendarOpen);
                        }
                    }
                }

                Column {
                    width: parent.width
                    spacing: 6
                    visible: root.calendarOpen

                    Item {
                        width: parent.width
                        height: 22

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
                        month: centre.shownMonth
                        today: centre.now
                    }
                }
            }
        }

        ScrollRail {
            anchors.right: parent.right
            anchors.rightMargin: 4
            anchors.top: headerLine.bottom
            anchors.topMargin: 8
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 8
            target: flick
        }

        ChoiceOverlay {
            id: chooser

            anchors.fill: parent

            onChosen: value => {
                if (centre.pickingOutput)
                    Pipewire.preferredDefaultAudioSink = value;
                else
                    Pipewire.preferredDefaultAudioSource = value;
            }
        }
    }

    //  ---- one switch tile ------------------------------------------------
    component Toggle: Rectangle {
        id: tile

        property string caption: ""
        property string state_: ""
        property string hint: ""
        property bool on: false
        property bool warn: false

        signal clicked
        signal rightClicked

        implicitHeight: 46
        height: implicitHeight
        color: press.containsMouse ? Theme.surface : "transparent"
        border.width: 1
        border.color: tile.warn && Config.meterColorCoded ? Theme.bad
            : tile.on ? Theme.fg : Theme.border

        Column {
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 20
            spacing: 1

            MonoText {
                width: parent.width
                elide: Text.ElideRight
                text: tile.caption
                color: tile.on ? Theme.fg : Theme.fgDim
                font.pixelSize: Config.fontSmall
                font.letterSpacing: 1
            }

            MonoText {
                width: parent.width
                elide: Text.ElideRight
                text: press.containsMouse && tile.hint !== "" ? tile.hint : tile.state_
                color: tile.warn && Config.meterColorCoded ? Theme.bad : Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }

        MouseArea {
            id: press

            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton

            onClicked: mouse => {
                if (mouse.button === Qt.RightButton)
                    tile.rightClicked();
                else
                    tile.clicked();
            }
        }
    }

    //  ---- one history row -------------------------------------------------
    component NotificationRow: Item {
        id: entry

        required property var modelData

        readonly property bool critical: (entry.modelData?.urgency ?? NotificationUrgency.Normal)
            === NotificationUrgency.Critical
        readonly property bool actionable: Notifs.actionable[String(entry.modelData?.id ?? "")] === true

        width: parent ? parent.width : 0
        height: entryBody.implicitHeight + 18

        Rectangle {
            anchors.fill: parent
            color: entryMouse.containsMouse ? Theme.surface : "transparent"
        }

        Column {
            id: entryBody

            y: 8
            width: parent.width
            spacing: 2

            Item {
                width: parent.width
                height: appLabel.implicitHeight

                MonoText {
                    id: appLabel

                    width: parent.width - 60
                    elide: Text.ElideRight
                    text: (entry.modelData?.appName ?? "").toLowerCase()
                    color: entry.critical ? Theme.urgent
                        : entry.actionable ? Theme.fgDim : Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                    font.letterSpacing: 1
                }

                MonoText {
                    anchors.right: parent.right
                    text: Qt.formatDateTime(new Date(entry.modelData?.time ?? 0), "HH:mm")
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }
            }

            MonoText {
                width: parent.width
                text: entry.modelData?.summary ?? ""
                color: Theme.fg
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                visible: text !== ""
            }

            MonoText {
                width: parent.width
                text: entry.modelData?.body ?? ""
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
                textFormat: Text.StyledText
                visible: text !== ""
            }
        }

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: Theme.border
        }

        MouseArea {
            id: entryMouse

            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: entry.actionable ? Qt.PointingHandCursor : Qt.ArrowCursor

            onClicked: mouse => {
                const key = entry.modelData?.key;
                if (mouse.button === Qt.RightButton) {
                    Notifs.forget(key);
                    return;
                }
                if (Notifs.activateId(entry.modelData?.id))
                    Notifs.forget(key);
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
        readonly property var now: clock.date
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

        //  Some players report a length of LLONG_MAX, which would read as
        //  a bar stuck at zero for three hundred millennia.
        readonly property bool hasProgress: {
            const p = centre.player;
            const len = p?.length ?? 0;
            return (p?.lengthSupported ?? false) && len > 0 && len < 86400000000;
        }

        function clock(us: real): string {
            const total = Math.max(0, Math.floor(us / 1000000));
            const m = Math.floor(total / 60);
            const s = total % 60;
            const h = Math.floor(m / 60);
            const pad = n => (n < 10 ? "0" + n : String(n));
            return h > 0 ? h + ":" + pad(m % 60) + ":" + pad(s) : m + ":" + pad(s);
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

        property bool pickingOutput: true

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

        function pickDevice(output: bool): void {
            centre.pickingOutput = output;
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
        id: clock

        enabled: root.isOpen
        precision: SystemClock.Minutes
    }

    //  Bound while the panel is open so the pickers have names to show,
    //  and dropped with it.
    PwObjectTracker {
        objects: root.isOpen ? centre.allNodes : []
    }

    //  MPRIS never pushes position, so it is polled - only while the
    //  panel is open, only while something is actually playing.
    Timer {
        interval: 1000
        repeat: true
        running: root.isOpen && centre.playing && centre.hasProgress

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
