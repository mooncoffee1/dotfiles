//  mono :: media
//
//  "o/``/o" - a pair of connected notes - sitting with the window title rather than
//  in the status cluster. Bright while playing, faint while paused. The
//  track itself is on the hover popup, so a long title can never push the
//  clock off centre and the bar keeps a constant width while music plays.
//
//  Click toggles play/pause, right-click skips, scroll moves either way,
//  middle-click raises the player.
//
//  Hides itself completely when no player is running, so the bar looks
//  exactly as it did before whenever nothing is playing.

import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import qs.config
import qs.components

BarItem {
    id: root

    readonly property var players: Array.from(Mpris.players?.values ?? [])

    //  Two separate ways length lies.
    //
    //  With lengthSupported false, `length` returns `position` instead -
    //  so a progress meter would read 100% for ever. And some players
    //  publish mpris:length as LLONG_MAX, which arrives here as roughly
    //  9.2e12 seconds. Anything longer than a day is not a track.
    readonly property bool hasProgress: {
        const p = root.player;
        if (!p || !p.lengthSupported || !p.positionSupported)
            return false;
        const len = Number(p.length) || 0;
        return len > 0 && len < 86400;
    }

    function clock(sec: real): string {
        if (!(sec >= 0))
            return "0:00";
        const s = Math.floor(sec % 60);
        const m = Math.floor(sec / 60) % 60;
        const h = Math.floor(sec / 3600);
        const mm = h > 0 ? String(m).padStart(2, "0") : String(m);
        return (h > 0 ? h + ":" : "") + mm + ":" + String(s).padStart(2, "0");
    }

    //  MPRIS position does not push updates - reading it returns the
    //  current value, but nothing tells you it moved. So poll, and only
    //  while someone is looking: the popup open, the track playing. A
    //  permanent one-second timer for a bar that shows no position is a
    //  wakeup a second for nothing.
    Timer {
        running: root.visible && Config.barPopups && root.hoveredLong && root.playing && root.hasProgress
        interval: 1000
        repeat: true
        onTriggered: root.player.positionChanged()
    }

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

    visible: Config.barShowMedia && root.player !== null && root.line !== ""

    onClicked: {
        if (root.player?.canTogglePlaying)
            root.player.togglePlaying();
    }

    onRightClicked: {
        if (root.player?.canGoNext)
            root.player.next();
    }

    onMiddleClicked: {
        if (root.player?.canRaise)
            root.player.raise();
    }

    onScrolled: delta => root.step(delta > 0)

    //  Constant text, so this never resizes and never shoves the window
    //  title sideways. letterSpacing zeroed so the two notes sit together.
    MonoText {
        text: Config.musicSymbol
        font.family: Config.fontMono
        color: root.playing ? Theme.fg : Theme.fgFaint
        font.letterSpacing: 0
    }

    BarPopup {

        anchorItem: root
        shown: root.hoveredLong && root.player !== null

        Column {
            width: Config.popupWidth
            spacing: 5

            MonoText {
                text: root.cleanTitle !== "" ? root.cleanTitle : root.identity
                width: parent.width
                elide: Text.ElideRight
                color: Theme.fg
            }

            MonoText {
                text: root.trackArtist
                width: parent.width
                elide: Text.ElideRight
                color: Theme.fgDim
                font.pixelSize: Config.fontSmall
                visible: root.trackArtist !== ""
            }

            MonoText {
                text: root.trackAlbum
                width: parent.width
                elide: Text.ElideRight
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
                visible: root.trackAlbum !== ""
            }

            //  Accent while it moves, faint while it does not - the
            //  colour says whether the bar you are looking at is live.
            SegmentMeter {
                visible: root.hasProgress
                value: root.hasProgress
                    ? root.player.position / root.player.length
                    : 0
                label: root.hasProgress ? root.clock(root.player.position) : ""

                //  Grows for anything past an hour. Held at "88:88" a
                //  long podcast would render "1:02:05" into a box sized
                //  for five characters and spill into the meter.
                widest: root.hasProgress && root.player.length >= 3600
                    ? "8:88:88"
                    : "88:88"
                fill: root.playing && Config.meterColorCoded
                    ? Theme.accent
                    : Theme.fgFaint
            }

            MonoText {
                text: (root.playing ? "playing" : "paused")
                    + (root.hasProgress ? "  ·  " + root.clock(root.player.length) : "")
                    + (root.identity !== "" ? "  ·  " + root.identity : "")
                width: parent.width
                elide: Text.ElideRight
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }

            MonoDivider { width: parent.width; height: 1; color: Theme.border }

            MonoText {
                text: "click play/pause  ·  right-click next  ·  scroll track"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }
    }
}
