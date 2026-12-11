//  mono :: media
//
//  Transport buttons only - ">" or "=" to play/pause and ">>" to skip -
//  sitting with the window title rather than in the status cluster. The
//  track itself is on the hover popup, so a long title can never push the
//  clock off centre and the bar keeps a constant width while music plays.
//
//  Hides itself completely when no player is running, so the bar looks
//  exactly as it did before whenever nothing is playing.

import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import qs.config
import qs.components

Row {
    id: root

    readonly property var players: Array.from(Mpris.players?.values ?? [])

    //  Follow whichever player is actually playing. If none is, fall back to
    //  the first one that could play, so a paused track still shows.
    readonly property var player: {
        const list = root.players;
        for (let i = 0; i < list.length; i++) {
            if (list[i]?.playbackState === MprisPlaybackState.Playing)
                return list[i];
        }
        for (let i = 0; i < list.length; i++) {
            if (list[i]?.canTogglePlaying)
                return list[i];
        }
        return list.length > 0 ? list[0] : null;
    }

    readonly property bool playing: root.player?.playbackState === MprisPlaybackState.Playing
    readonly property string trackTitle: String(root.player?.trackTitle ?? "").trim()
    readonly property string trackArtist: String(root.player?.trackArtist ?? "").trim()
    readonly property string trackAlbum: String(root.player?.trackAlbum ?? "").trim()
    readonly property string identity: String(root.player?.identity ?? "").trim()

    //  Browser players hand over the tab title verbatim, which carries two
    //  bits of noise worth nothing: the unread-count prefix "(1143) " and a
    //  site suffix the window title already shows you.
    readonly property string cleanTitle: {
        let title = root.trackTitle;
        title = title.replace(/^\(\d+\)\s*/, "");
        title = title.replace(/\s+[-–—]\s+(YouTube|SoundCloud|Spotify)$/i, "");
        return title.trim();
    }

    readonly property string line: {
        if (!root.player)
            return "";
        const title = root.cleanTitle;
        if (title === "")
            return root.identity;
        if (root.trackArtist === "")
            return title;
        //  YouTube puts the artist in the video title already, so printing
        //  it again just eats width for nothing.
        if (title.toLowerCase().indexOf(root.trackArtist.toLowerCase()) >= 0)
            return title;
        return root.trackArtist + " — " + title;
    }

    //  Up is forward, the same way volume and brightness work in this bar.
    //  Swap the comparison to reverse it.
    function step(forward: bool): void {
        const p = root.player;
        if (!p)
            return;
        if (forward) {
            if (p.canGoNext)
                p.next();
        } else if (p.canGoPrevious) {
            p.previous();
        }
    }

    height: Config.barHeight
    spacing: 0
    visible: Config.barShowMedia && root.player !== null && root.line !== ""

    //  The pair share one hover state, because each BarItem only knows
    //  about its own pointer. Sweeping from one button to the other would
    //  otherwise drop the first item's hover, close the popup, and open it
    //  again a moment later from the second - a blink in the middle of the
    //  cluster. Opening waits for the usual dwell; closing waits a little
    //  too, which covers the frame where the pointer has left one button
    //  and not yet arrived at the next.
    readonly property bool anyHovered: toggleButton.hovered || nextButton.hovered

    property bool hoveredLong: false

    onAnyHoveredChanged: {
        if (root.anyHovered) {
            closeTimer.stop();
            if (!root.hoveredLong && Config.barPopups)
                openTimer.restart();
        } else {
            openTimer.stop();
            closeTimer.restart();
        }
    }

    Timer {
        id: openTimer

        interval: Config.popupDelay

        onTriggered: root.hoveredLong = true
    }

    Timer {
        id: closeTimer

        interval: 150

        onTriggered: root.hoveredLong = false
    }

    //  The glyph is the action, not the state: ">" while paused means press
    //  to play, "=" while playing means press to pause. Fixed width and
    //  centred, because the two are different widths and this sits at the
    //  left end of the bar - letting it resize would shove the window title
    //  sideways every time playback toggled.
    BarItem {
        id: toggleButton

        padding: 5

        onClicked: {
            if (root.player?.canTogglePlaying)
                root.player.togglePlaying();
        }

        //  Raising the player is the thing you want far less often.
        onMiddleClicked: {
            if (root.player?.canRaise)
                root.player.raise();
        }

        onScrolled: delta => root.step(delta > 0)

        MonoText {
            width: 14
            horizontalAlignment: Text.AlignHCenter
            text: root.playing ? "=" : ">"
            color: toggleButton.hovered ? Theme.fg : Theme.fgDim
            //  Qt puts letter spacing after the last character too, which
            //  would shift the glyph off the centre of its box.
            font.letterSpacing: 0
        }
    }

    //  Always present, dimmed when the player has nowhere to skip to, so a
    //  video with no next track cannot change the width of the cluster.
    BarItem {
        id: nextButton

        padding: 5

        onClicked: {
            if (root.player?.canGoNext)
                root.player.next();
        }

        onScrolled: delta => root.step(delta > 0)

        MonoText {
            text: ">>"
            color: {
                if (!(root.player?.canGoNext ?? false))
                    return Theme.fgFaint;
                return nextButton.hovered ? Theme.fg : Theme.fgDim;
            }
            font.letterSpacing: 0
        }
    }

    //  One popup for the pair, anchored to the row so it sits under both
    //  buttons rather than jumping between them as the pointer moves.
    BarPopup {
        anchorItem: root
        shown: root.hoveredLong && root.player !== null

        Column {
            spacing: 5

            MonoText {
                text: root.cleanTitle !== "" ? root.cleanTitle : root.identity
                color: Theme.fg
            }

            MonoText {
                text: root.trackArtist
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                visible: root.trackArtist !== ""
            }

            MonoText {
                text: root.trackAlbum
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
                visible: root.trackAlbum !== ""
            }

            MonoText {
                text: (root.playing ? "playing" : "paused") + (root.identity !== "" ? "  ·  " + root.identity : "")
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }

            MonoText {
                text: "scroll track  ·  middle-click raises the player"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }
    }
}
