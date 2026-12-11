//  mono :: media
//
//  What is playing, from MPRIS. Sits with the window title rather than in
//  the status cluster, and hides itself completely when no player is
//  running, so the bar looks exactly as it did before whenever nothing is
//  playing.
//
//  Click toggles play/pause, right-click skips to the next track, scroll
//  moves either way, middle-click raises the player's window. Hover for
//  artist, album and player.

import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import qs.config
import qs.components

BarItem {
    id: root

    //  Hard cap on the track line. The text elides here, so a long title can
    //  never push the clock off centre.
    property int lineLimit: Config.barMediaWidth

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
    //  bits of noise worth nothing in a bar: the unread-count prefix
    //  "(1143) " and a site suffix the window title already shows you.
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

    visible: Config.barShowMedia && root.player !== null && root.line !== ""

    onClicked: {
        if (root.player?.canTogglePlaying)
            root.player.togglePlaying();
    }

    //  Right-click skips. Raising the player moved to middle-click, which
    //  is the thing you want far less often.
    onRightClicked: {
        if (root.player?.canGoNext)
            root.player.next();
    }

    onMiddleClicked: {
        if (root.player?.canRaise)
            root.player.raise();
    }

    //  Up is forward, the same way volume and brightness work in this bar.
    //  Swap the comparison to reverse it.
    onScrolled: delta => {
        const p = root.player;
        if (!p)
            return;
        if (delta > 0) {
            if (p.canGoNext)
                p.next();
        } else if (p.canGoPrevious) {
            p.previous();
        }
    }

    //  ">" playing, "::" paused. Fixed width and centred, because the two
    //  are a different number of characters and this sits at the left end
    //  of the bar - letting it resize would shove the window title sideways
    //  every time playback toggled.
    //
    //  The bar font, not the mono one: a Row top-aligns its children, so
    //  the only item here using a different font sat visibly higher than
    //  the track title beside it. The fixed box already stops it resizing,
    //  which is all the mono font was for.
    MonoText {
        width: 14
        horizontalAlignment: Text.AlignHCenter
        text: root.playing ? ">" : "::"
        color: root.playing ? Theme.fg : Theme.fgFaint
        font.letterSpacing: 0
    }

    MonoText {
        width: Math.min(implicitWidth, Math.max(0, root.lineLimit))
        text: root.line
        color: root.playing ? Theme.fgDim : Theme.fgFaint
        elide: Text.ElideRight
    }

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
                text: "click play/pause  ·  right-click next  ·  scroll track"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }
    }
}
