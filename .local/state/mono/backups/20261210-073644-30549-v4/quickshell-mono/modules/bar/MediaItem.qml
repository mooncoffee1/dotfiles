import QtQuick
import QtQml
import Quickshell.Services.Mpris
import qs.config
import qs.components

BarItem {
    id: root
    padding: 4
    readonly property var players: Array.from(Mpris.players?.values ?? [])
    property string chosen: ""
    readonly property var player: players.find(p => p.dbusName === chosen) || players.find(p => p.isPlaying) || players[0] || null
    visible: player !== null
    onVisibleChanged: if (!visible) popup?.close()
    onClicked: popup.toggle()
    onRightClicked: if (player?.canTogglePlaying) player.togglePlaying()
    MonoText {
        text: root.player?.isPlaying ? "PLAY" : "MEDIA"
        color: root.player?.isPlaying ? Theme.fg : Theme.fgDim
        font.pixelSize: Config.fontSmall
    }
    ControlPopup {
        id: popup
        anchorItem: root
        panelWidth: 260
        property real position: 0
        function updatePosition(): void { position = root.player?.position ?? 0; }
        onVisibleChanged: if (visible) updatePosition()
        Connections {
            target: root
            function onPlayerChanged() { popup.updatePosition(); }
        }
        Connections {
            target: root.player
            function onPositionChanged() { if (popup.visible) popup.updatePosition(); }
            function onTrackChanged() { if (popup.visible) popup.updatePosition(); }
        }
        Timer {
            interval: 1000
            repeat: true
            running: popup.visible && (root.player?.isPlaying ?? false)
            onTriggered: popup.updatePosition()
        }
        MonoText { text: (root.player?.identity || "MEDIA").toUpperCase(); color: Theme.fgDim; font.pixelSize: Config.fontSmall }
        MonoText { width: parent.width; text: root.player?.trackTitle || "No title"; elide: Text.ElideRight }
        MonoText { width: parent.width; text: root.player?.trackArtist || ""; color: Theme.fgDim; elide: Text.ElideRight; visible: text !== "" }
        Item {
            width: parent.width
            height: 16
            visible: (root.player?.lengthSupported ?? false) && (root.player?.positionSupported ?? false) && (root.player?.length ?? 0) > 0
            Meter { anchors.verticalCenter: parent.verticalCenter; width: parent.width; value: popup.position / Math.max(1, root.player?.length ?? 1) }
            MouseArea {
                anchors.fill: parent
                enabled: root.player?.canSeek ?? false
                onClicked: event => { if (root.player) root.player.position = Math.max(0, Math.min(1, event.x / width)) * root.player.length; }
            }
        }
        Row {
            width: parent.width
            spacing: 4
            ControlRow { width: (parent.width - 8) / 3; label: "PREV"; enabled: root.player?.canGoPrevious ?? false; onClicked: root.player.previous() }
            ControlRow { width: (parent.width - 8) / 3; label: root.player?.isPlaying ? "PAUSE" : "PLAY"; enabled: root.player?.canTogglePlaying ?? false; onClicked: root.player.togglePlaying() }
            ControlRow { width: (parent.width - 8) / 3; label: "NEXT"; enabled: root.player?.canGoNext ?? false; onClicked: root.player.next() }
        }
        ControlRow {
            visible: root.players.length > 1
            label: "Switch player"
            detail: root.players.length + " available"
            onClicked: {
                const i = root.players.indexOf(root.player);
                root.chosen = root.players[(i + 1) % root.players.length].dbusName;
            }
        }
        ControlRow { visible: root.player?.canRaise ?? false; label: "Open player"; onClicked: { root.player.raise(); popup.close(); } }
    }
}
