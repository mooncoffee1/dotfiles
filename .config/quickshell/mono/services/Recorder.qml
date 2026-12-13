pragma Singleton

//  mono :: screen recording
//
//  A front end for wf-recorder. The shell already knows how to pick a
//  region and already lists every audio source, so the only thing
//  missing was somewhere to say "that region, that microphone, go".
//
//  Stopped with SIGINT rather than SIGTERM: wf-recorder finalises the
//  container on an interrupt and leaves a playable file. Killed any
//  other way you get a truncated mp4 that nothing will open, which is a
//  miserable way to lose a recording you have already made.

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

Singleton {
    id: root

    property bool recording: false
    property int seconds: 0
    property string file: ""
    property string lastFile: ""
    property string error: ""

    //  "" means no audio. Otherwise a PipeWire node name, as wf-recorder
    //  wants it for --audio.
    property string audioSource: ""

    property bool available: false

    readonly property string directory: (Quickshell.env("XDG_VIDEOS_DIR")
        || (Quickshell.env("HOME") + "/Videos"))

    readonly property string elapsed: {
        const s = root.seconds;
        const m = Math.floor(s / 60);
        const sec = s % 60;
        const h = Math.floor(m / 60);
        const pad = n => (n < 10 ? "0" + n : String(n));
        return h > 0 ? h + ":" + pad(m % 60) + ":" + pad(sec)
                     : m + ":" + pad(sec);
    }

    function stamp(): string {
        const d = new Date();
        const pad = n => (n < 10 ? "0" + n : String(n));
        return d.getFullYear() + pad(d.getMonth() + 1) + pad(d.getDate())
            + "-" + pad(d.getHours()) + pad(d.getMinutes()) + pad(d.getSeconds());
    }

    function start(geometry: string): void {
        if (root.recording)
            return;
        if (!root.available) {
            root.error = "wf-recorder is not installed";
            return;
        }
        root.error = "";
        root.file = root.directory + "/mono-" + root.stamp() + ".mp4";

        const args = ["wf-recorder", "-f", root.file];
        if (String(geometry ?? "") !== "")
            args.push("-g", geometry);
        if (root.audioSource !== "")
            args.push("--audio=" + root.audioSource);

        //  mkdir first: wf-recorder exits rather than creating the
        //  directory, and "it just did nothing" is the worst failure.
        recProc.command = ["sh", "-c",
            "mkdir -p " + JSON.stringify(root.directory)
            + " && exec " + args.map(a => JSON.stringify(a)).join(" ")];
        recProc.running = true;

        root.seconds = 0;
        root.recording = true;
    }

    function stop(): void {
        if (!root.recording)
            return;
        root.recording = false;
        root.lastFile = root.file;
        //  -x so a window with wf-recorder in its title is not caught.
        Quickshell.execDetached(["pkill", "-INT", "-x", "wf-recorder"]);
    }

    //  The region picker lives in the shell, not here - shell.qml
    //  connects this to it. A service reaching into a module by id is
    //  the kind of coupling that makes either one impossible to move.
    signal regionRequested

    function startRegion(): void {
        if (root.recording)
            return;
        root.regionRequested();
    }

    function toggle(): void {
        if (root.recording)
            root.stop();
        else
            root.start("");
    }

    function reveal(): void {
        if (root.lastFile === "")
            return;
        Quickshell.execDetached(["xdg-open", root.directory]);
    }

    Timer {
        id: tick

        interval: 1000
        repeat: true
        //  Bound, not started and stopped by hand. Three paths end a
        //  recording - stop(), the process exiting on its own, and an
        //  error - and any one of them forgetting to stop this leaves a
        //  wakeup every second for the rest of the session.
        running: root.recording

        onTriggered: root.seconds = root.seconds + 1
    }

    Process {
        id: recProc

        onExited: (code, status) => {
            if (root.recording) {
                //  It stopped on its own - a bad geometry, no permission,
                //  a full disk. Say so rather than showing a timer that
                //  has quietly stopped counting.
                root.recording = false;
                root.error = "recording stopped unexpectedly (exit " + code + ")";
            }
        }
    }

    Process {
        id: probe

        running: true
        command: ["sh", "-c", "command -v wf-recorder >/dev/null && echo yes; true"]

        stdout: StdioCollector {
            id: probeOut

            onStreamFinished: root.available = String(probeOut.text).indexOf("yes") >= 0
        }
    }
}
