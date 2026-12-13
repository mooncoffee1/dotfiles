//  mono :: settings / input
//
//  Keyboard, pointer and touchpad. Read from the running compositor with
//  `hyprctl getoption` rather than from your config files, so what you
//  see is what is actually in effect - including anything set from a
//  terminal since the last reload.
//
//  Writes go the same way as the display panel: live now, and into the
//  generated monitors.lua for next time.

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components
import qs.services

Item {
    id: page

    //  option name -> value, as the compositor reports it.
    property var values: ({})

    readonly property var watched: [
        "input:kb_repeat_rate",
        "input:repeat_delay",
        "input:accel_profile",
        "input:natural_scroll",
        "input:follow_mouse",
        "input:touchpad:natural_scroll",
        "input:touchpad:tap-to-click",
        "input:touchpad:disable_while_typing",
        "cursor:inactive_timeout"
    ]

    Component.onCompleted: read.running = true

    function refreshSoon(): void {
        settle.restart();
    }

    Timer {
        id: settle

        interval: 500

        onTriggered: read.running = true
    }

    function num(key: string, fallback: real): real {
        const v = Number(page.values[key]);
        return Number.isFinite(v) ? v : fallback;
    }

    function flag(key: string): bool {
        return page.values[key] === true || page.values[key] === 1;
    }

    //  The option name hyprctl uses is colon separated; the lua path is
    //  the same thing with dots. One source, converted once.
    function pathOf(option: string): string {
        return String(option).split(":").join(".");
    }

    function setNum(option: string, value: real): void {
        HyprConf.applyConfig(page.pathOf(option), value);
        page.refreshSoon();
    }

    function toggleFlag(option: string): void {
        HyprConf.applyConfig(page.pathOf(option), !page.flag(option));
        page.refreshSoon();
    }

    Process {
        id: read

        //  One spawn for the lot: hyprctl takes a batch of commands
        //  separated by semicolons and prints them in order.
        command: ["sh", "-c",
            "for o in " + page.watched.join(" ")
            + "; do printf '%s\\t%s\\n' \"$o\" \"$(hyprctl getoption -j \"$o\" 2>/dev/null | tr -d '\\n')\"; done"]

        stdout: StdioCollector {
            id: readOut

            onStreamFinished: {
                const out = ({});
                const lines = String(readOut.text).split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const parts = lines[i].split("\t");
                    if (parts.length < 2)
                        continue;
                    try {
                        const json = JSON.parse(parts[1]);
                        //  getoption answers with whichever of these the
                        //  option actually is. "int" was the wrong guess
                        //  once already - a bool comes back as "bool".
                        const value = json.bool !== undefined ? json.bool
                            : json.int !== undefined ? json.int
                            : json.float !== undefined ? json.float
                            : json.str !== undefined ? json.str
                            : json.value;
                        if (value !== undefined)
                            out[String(parts[0]).trim()] = value;
                    } catch (e) {
                        //  An option this build does not have. Leave it
                        //  out and the row below shows its fallback.
                    }
                }
                page.values = out;
            }
        }
    }

    component NumberRow: Item {
        id: numberRow

        property string caption: ""
        property string note: ""
        property string option: ""
        property real value: 0
        property real step: 1
        property real minimum: 0
        property real maximum: 100
        property string suffix: ""

        width: parent ? parent.width : 0
        implicitHeight: 46
        height: implicitHeight

        MonoText {
            id: numCap

            anchors.top: parent.top
            anchors.topMargin: 2
            text: numberRow.caption
            color: Theme.fgDim
        }

        MonoText {
            anchors.left: numCap.left
            anchors.right: parent.right
            anchors.top: numCap.bottom
            anchors.topMargin: 2
            wrapMode: Text.Wrap
            text: numberRow.note
            color: Theme.fgFaint
            font.pixelSize: Config.fontSmall
        }

        Row {
            anchors.right: parent.right
            anchors.top: parent.top
            spacing: 6

            Action {
                label: "-"
                onActivated: page.setNum(numberRow.option,
                    Math.max(numberRow.minimum, numberRow.value - numberRow.step))
            }

            Rectangle {
                width: 70
                height: 22
                color: "transparent"
                border.width: 1
                border.color: Theme.border

                MonoText {
                    anchors.centerIn: parent
                    text: numberRow.value + numberRow.suffix
                    color: Theme.fg
                    font.pixelSize: Config.fontSmall
                }
            }

            Action {
                label: "+"
                onActivated: page.setNum(numberRow.option,
                    Math.min(numberRow.maximum, numberRow.value + numberRow.step))
            }
        }
    }

    component FlagRow: Item {
        id: flagRow

        property string caption: ""
        property string note: ""
        property string option: ""

        width: parent ? parent.width : 0
        implicitHeight: 46
        height: implicitHeight

        MonoText {
            id: flagCap

            anchors.top: parent.top
            anchors.topMargin: 2
            text: flagRow.caption
            color: Theme.fgDim
        }

        MonoText {
            anchors.left: flagCap.left
            anchors.right: parent.right
            anchors.top: flagCap.bottom
            anchors.topMargin: 2
            wrapMode: Text.Wrap
            text: flagRow.note
            color: Theme.fgFaint
            font.pixelSize: Config.fontSmall
        }

        Action {
            anchors.right: parent.right
            anchors.top: parent.top
            label: page.flag(flagRow.option) ? "on" : "off"
            lit: page.flag(flagRow.option)

            onActivated: page.toggleFlag(flagRow.option)
        }
    }

    Flickable {
        anchors.fill: parent
        contentHeight: body.implicitHeight + 48
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: body

            x: 16
            y: 18
            width: parent.width - 32
            spacing: 16

            MonoText {
                width: parent.width
                wrapMode: Text.Wrap
                text: "changes apply now but will not survive a reboot until "
                    + HyprConf.requireLine + " is in your config"
                color: Theme.urgent
                font.pixelSize: Config.fontSmall
                visible: !HyprConf.wired
            }

            MonoText {
                text: "keyboard"
                color: Theme.fgDim
                font.letterSpacing: 1
            }

            NumberRow {
                caption: "repeat rate"
                note: "characters a second while a key is held"
                option: "input:kb_repeat_rate"
                value: page.num("input:kb_repeat_rate", 25)
                step: 5
                minimum: 5
                maximum: 100
            }

            NumberRow {
                caption: "repeat delay"
                note: "how long before the repeat starts"
                option: "input:repeat_delay"
                value: page.num("input:repeat_delay", 600)
                step: 50
                minimum: 100
                maximum: 2000
                suffix: " ms"
            }

            Rectangle { width: parent.width; height: 1; color: Theme.border }

            MonoText {
                text: "pointer"
                color: Theme.fgDim
                font.letterSpacing: 1
            }

            FlagRow {
                caption: "natural scrolling"
                note: "content follows your fingers rather than the bar"
                option: "input:natural_scroll"
            }

            NumberRow {
                caption: "hide the cursor after"
                note: "0 leaves it on screen"
                option: "cursor:inactive_timeout"
                value: page.num("cursor:inactive_timeout", 0)
                step: 1
                minimum: 0
                maximum: 60
                suffix: " s"
            }

            Rectangle { width: parent.width; height: 1; color: Theme.border }

            MonoText {
                text: "touchpad"
                color: Theme.fgDim
                font.letterSpacing: 1
            }

            FlagRow {
                caption: "tap to click"
                option: "input:touchpad:tap-to-click"tap-to-click\"]"
            }

            FlagRow {
                caption: "natural scrolling"
                note: "the touchpad has its own setting, separate from the mouse"
                option: "input:touchpad:natural_scroll"
            }

            FlagRow {
                caption: "ignore while typing"
                note: "stops the heel of your hand moving the cursor mid-sentence"
                option: "input:touchpad:disable_while_typing"
            }

            Rectangle { width: parent.width; height: 1; color: Theme.border }

            Item {
                width: parent.width
                height: 26

                MonoText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "read from the running compositor"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }

                Action {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    label: "re-read"
                    onActivated: read.running = true
                }
            }
        }
    }
}
