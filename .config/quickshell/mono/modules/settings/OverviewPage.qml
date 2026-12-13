//  mono :: settings / overview
//
//  What this machine is. Deliberately not what it is doing - cpu, ram,
//  disk and the process table live on the system page, and having them
//  in both places means two readings of the same number that disagree
//  for a second every time you switch.
//
//  One command for the static facts, run once when the page opens. None
//  of it changes while you are looking at it.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.config
import qs.components
import qs.services

Item {
    id: page

    Component.onCompleted: {
        SysInfo.watch();
        facts.running = true;
    }

    Component.onDestruction: SysInfo.unwatch()

    property var info: ({})

    function fact(key: string, fallback: string): string {
        const v = String(page.info[key] ?? "").trim();
        return v !== "" ? v : fallback;
    }

    readonly property var monitor: Hyprland.focusedMonitor?.lastIpcObject ?? ({})

    readonly property string displayText: {
        const w = Number(page.monitor.width ?? 0);
        const h = Number(page.monitor.height ?? 0);
        const r = Number(page.monitor.refreshRate ?? 0);
        const s = Number(page.monitor.scale ?? 0);
        if (w <= 0 || h <= 0)
            return "unknown";
        return w + "x" + h
            + (r > 0 ? " @ " + r.toFixed(0) + "hz" : "")
            + (s > 0 ? "  " + s.toFixed(2) + "x" : "");
    }

    Process {
        id: facts

        command: ["sh", "-c",
            'printf "host=%s\\n" "$(cat /etc/hostname 2>/dev/null)"; '
          + 'printf "user=%s\\n" "${USER:-$(id -un 2>/dev/null)}"; '
          + 'printf "kernel=%s\\n" "$(uname -r 2>/dev/null)"; '
          + 'printf "os=%s\\n" "$(. /etc/os-release 2>/dev/null; printf %s "$PRETTY_NAME")"; '
          + 'printf "cpu=%s\\n" "$(awk -F: \'/model name/{print $2; exit}\' /proc/cpuinfo 2>/dev/null)"; '
          + 'printf "cores=%s\\n" "$(nproc 2>/dev/null)"; '
          + 'printf "pkgs=%s\\n" "$(pacman -Qq 2>/dev/null | wc -l)"; '
          + 'printf "gtk=%s\\n" "$(gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null | tr -d \\"\'\\")"']

        stdout: StdioCollector {
            id: factsOut

            onStreamFinished: {
                const out = ({});
                const lines = String(factsOut.text).split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const eq = lines[i].indexOf("=");
                    if (eq > 0)
                        out[lines[i].slice(0, eq)] = lines[i].slice(eq + 1);
                }
                page.info = out;
            }
        }
    }

    //  key on the left in monospace, value on the right - a table rather
    //  than a list, because every row here is the same kind of thing.
    component Fact: Item {
        id: fact

        property string key: ""
        property string value: ""
        property color tone: Theme.fg

        width: parent ? parent.width : 0
        implicitHeight: 19
        height: implicitHeight

        MonoText {
            id: k

            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: 86
            text: fact.key
            color: Theme.fgFaint
            font.family: Config.fontMono
            font.pixelSize: Config.fontSmall
            font.letterSpacing: 0
        }

        MonoText {
            anchors.left: k.right
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: fact.value
            color: fact.tone
            font.pixelSize: Config.fontSmall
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

            //  The nameplate. user@host in monospace with a rule under
            //  it, which is the oldest shape there is for this and still
            //  the clearest.
            Column {
                width: parent.width
                spacing: 2

                MonoText {
                    text: page.fact("user", "?") + "@" + page.fact("host", "?")
                    color: Theme.fg
                    font.family: Config.fontMono
                    font.letterSpacing: 0
                }

                MonoText {
                    width: parent.width
                    clip: true
                    text: "=".repeat(160)
                    color: Theme.fgFaint
                    font.family: Config.fontMono
                    font.pixelSize: Config.fontSmall
                    font.letterSpacing: 0
                    opacity: 0.7
                }
            }

            Column {
                width: parent.width
                spacing: 0

                Fact { key: "os";      value: page.fact("os", "linux") }
                Fact { key: "kernel";  value: page.fact("kernel", "unknown") }
                Fact { key: "wm";      value: "hyprland" }
                Fact { key: "shell";   value: "mono :: quickshell" }
                Fact {
                    key: "packages"
                    value: page.fact("pkgs", "0") === "0" ? "unknown" : page.fact("pkgs", "0")
                }
            }

            SectionHead { text: "hardware" }

            Column {
                width: parent.width
                spacing: 0

                Fact {
                    key: "cpu"
                    value: page.fact("cpu", "unknown")
                        .replace("(R)", "").replace("(TM)", "")
                        + (page.fact("cores", "") !== "" ? "  \u00b7  " + page.fact("cores", "") + " threads" : "")
                }

                Fact {
                    key: "memory"
                    value: SysInfo.memTotalKb > 0 ? SysInfo.human(SysInfo.memTotalKb) : "unknown"
                }

                Fact { key: "display"; value: page.displayText }

                Fact {
                    key: "battery"
                    value: Battery.available
                        ? Battery.percent + "%  \u00b7  " + Battery.stateText
                        : "none"
                    tone: !Battery.available ? Theme.fgDim
                        : !Config.meterColorCoded ? Theme.fg
                        : Battery.charging ? Theme.good
                        : Battery.low ? Theme.urgent : Theme.fg
                }
            }

            SectionHead { text: "session" }

            Column {
                width: parent.width
                spacing: 0

                Fact { key: "uptime"; value: SysInfo.uptimeText }
                Fact {
                    key: "gtk theme"
                    value: page.fact("gtk", "unknown")
                }
                Fact {
                    key: "notifications"
                    value: Notifs.dnd ? "do not disturb" : Notifs.history.length + " in history"
                    tone: Notifs.dnd ? Theme.bad : Theme.fg
                }
            }

            MonoText {
                width: parent.width
                wrapMode: Text.Wrap
                text: "live readings are on the system page"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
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
