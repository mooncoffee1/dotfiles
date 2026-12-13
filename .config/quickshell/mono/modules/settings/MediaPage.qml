//  mono :: settings / media
//
//  Every MPRIS player that is running, what it is playing, and controls
//  for each - rather than only the one the bar happens to have picked.

import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import qs.config
import qs.components

Item {
    id: page

    readonly property var players: Array.from(Mpris.players?.values ?? [])

    function clock(us: real): string {
        const total = Math.max(0, Math.floor(us / 1000000));
        const m = Math.floor(total / 60);
        const s = total % 60;
        const h = Math.floor(m / 60);
        const pad = n => (n < 10 ? "0" + n : String(n));
        return h > 0 ? h + ":" + pad(m % 60) + ":" + pad(s) : m + ":" + pad(s);
    }

    //  Some players report a length of LLONG_MAX, which would read as a
    //  progress bar permanently at zero over three hundred millennia.
    function usable(p): bool {
        const len = p?.length ?? 0;
        return (p?.lengthSupported ?? false) && len > 0 && len < 86400000000;
    }

    component PlayerCard: Rectangle {
        id: card

        required property var player

        readonly property bool playing: card.player?.playbackState === MprisPlaybackState.Playing

        width: parent ? parent.width : 0
        implicitHeight: rows.implicitHeight + 24
        height: implicitHeight
        color: "transparent"
        border.width: 1
        border.color: card.playing ? Theme.border : Theme.border

        Column {
            id: rows

            x: 12
            y: 12
            width: parent.width - 24
            spacing: 5

            Item {
                width: parent.width
                height: who.implicitHeight

                MonoText {
                    id: who

                    width: parent.width * 0.6
                    elide: Text.ElideRight
                    text: String(card.player?.identity ?? "player").toLowerCase()
                    color: Theme.fgDim
                    font.pixelSize: Config.fontSmall
                    font.letterSpacing: 1
                }

                MonoText {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: card.playing ? "playing" : "paused"
                    color: card.playing ? Theme.good : Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }
            }

            MonoText {
                width: parent.width
                elide: Text.ElideRight
                text: String(card.player?.trackTitle ?? "nothing")
                color: Theme.fg
            }

            MonoText {
                width: parent.width
                elide: Text.ElideRight
                text: String(card.player?.trackArtist ?? "")
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
                visible: text !== ""
            }

            SegmentMeter {
                width: parent.width
                visible: page.usable(card.player)
                value: page.usable(card.player)
                    ? card.player.position / card.player.length : 0
                label: page.usable(card.player) ? page.clock(card.player.position) : ""
                widest: "8:88:88"
            }

            Row {
                spacing: 6

                Action {
                    label: "|<"
                    onActivated: card.player?.previous()
                }

                Action {
                    label: card.playing ? "||" : ">"
                    lit: card.playing
                    onActivated: card.player?.togglePlaying()
                }

                Action {
                    label: ">|"
                    onActivated: card.player?.next()
                }

                Action {
                    label: "raise"
                    onActivated: card.player?.raise()
                }
            }
        }

        //  Only while this card is on screen, and only for the player
        //  that is actually moving: MPRIS never pushes position.
        Timer {
            interval: 1000
            repeat: true
            running: card.playing && page.usable(card.player)

            onTriggered: card.player.positionChanged()
        }
    }

    Flickable {
        id: flick

        anchors.fill: parent
        contentHeight: body.implicitHeight + 40
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: body

            x: 16
            y: 16
            width: parent.width - 36
            spacing: 14

            SectionHead {
                text: "players"
                trailing: String(page.players.length)
            }

            MonoText {
                text: "nothing is running"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
                visible: page.players.length === 0
            }

            Column {
                width: parent.width
                spacing: 8

                Repeater {
                    model: page.players

                    PlayerCard {
                        required property var modelData

                        player: modelData
                    }
                }
            }

            SectionHead { text: "in the bar" }

            Item {
                width: parent.width
                height: 28

                MonoText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "show what is playing"
                    color: Theme.fgDim
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Action {
                        label: Config.barShowMedia ? "on" : "off"
                        lit: Config.barShowMedia
                        onActivated: Prefs.set("barShowMedia", !Config.barShowMedia)
                    }

                    Action {
                        label: "reset"
                        dim: !Prefs.has("barShowMedia")
                        onActivated: Prefs.clear("barShowMedia")
                    }
                }
            }
        }
    }

    ScrollRail {
        anchors.right: parent.right
        anchors.rightMargin: 4
        anchors.top: parent.top
        anchors.topMargin: 8
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        target: flick
    }
}
