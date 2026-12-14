//  mono :: cheat sheet
//
//  Every keybind Hyprland currently has, read from the compositor itself
//  with `hyprctl binds -j` rather than parsed out of binds.lua. That way it
//  can never drift from what is actually bound, and binds added by a plugin
//  or a submap show up too.
//
//  Type to filter, Escape to close. The order is the order they appear in
//  your config, so the grouping you already have in binds.lua is preserved.

import QtQuick
import QtQml
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.components

Scope {
    id: root

    property bool isOpen: false
    property var entries: []

    function toggle(): void {
        if (root.isOpen) {
            root.close();
            return;
        }
        root.open();
    }

    function open(): void {
        //  Re-read on every open: a config reload can change the binds
        //  without the shell ever noticing.
        reader.running = true;
        root.isOpen = true;
    }

    function close(): void {
        root.isOpen = false;
    }

    //  ---- parsing -------------------------------------------------------

    //  Modifier bits as Hyprland reports them in `modmask`. Listed in the
    //  order we want them printed, not in bit order.
    readonly property var modBits: [
        { "bit": 64, "name": "SUPER" },
        { "bit": 4, "name": "CTRL" },
        { "bit": 8, "name": "ALT" },
        { "bit": 1, "name": "SHIFT" }
    ]

    readonly property var prettyKeys: ({
        "mouse:272": "LEFT CLICK",
        "mouse:273": "RIGHT CLICK",
        "mouse:274": "MIDDLE CLICK",
        "mouse_up": "WHEEL UP",
        "mouse_down": "WHEEL DOWN",
        "XF86AudioRaiseVolume": "VOL UP",
        "XF86AudioLowerVolume": "VOL DOWN",
        "XF86AudioMute": "MUTE",
        "XF86AudioMicMute": "MIC MUTE",
        "XF86MonBrightnessUp": "BRIGHT UP",
        "XF86MonBrightnessDown": "BRIGHT DOWN",
        "XF86AudioPlay": "PLAY",
        "XF86AudioNext": "NEXT",
        "XF86AudioPrev": "PREV"
    })

    function comboOf(bind): string {
        const mask = Number(bind.modmask ?? 0);
        const parts = [];
        for (let i = 0; i < root.modBits.length; i++) {
            if ((mask & root.modBits[i].bit) !== 0)
                parts.push(root.modBits[i].name);
        }
        let key = String(bind.key ?? "").trim();
        if (key === "" && bind.keycode)
            key = "code " + bind.keycode;
        parts.push(root.prettyKeys[key] ?? key);
        return parts.join(" + ");
    }

    function parse(text): void {
        let data = [];
        try {
            data = JSON.parse(text);
        } catch (e) {
            root.entries = [];
            return;
        }
        if (!Array.isArray(data)) {
            root.entries = [];
            return;
        }

        const out = [];
        for (let i = 0; i < data.length; i++) {
            const bind = data[i];
            if (!bind || bind.catchall)
                continue;

            const combo = root.comboOf(bind);
            if (combo === "")
                continue;

            const described = String(bind.description ?? "").trim();

            //  A bind with no description has nothing to say: the fallback
            //  is the raw dispatcher and a line number, which is noise in a
            //  sheet you open to remember what a key does.
            if (described === "" && Config.cheatsheetDescribedOnly)
                continue;

            const dispatcher = String(bind.dispatcher ?? "").trim();
            const arg = String(bind.arg ?? "").trim();
            const fallback = (dispatcher + (arg !== "" ? " " + arg : "")).trim();
            const label = described !== "" ? described : fallback;
            if (label === "")
                continue;

            out.push({
                "combo": combo,
                "label": label,
                "submap": String(bind.submap ?? "").trim(),
                "described": described !== ""
            });
        }
        root.entries = out;
    }

    Process {
        id: reader

        command: ["hyprctl", "binds", "-j"]

        stdout: StdioCollector {
            id: bindsOut

            onStreamFinished: root.parse(bindsOut.text)
        }
    }

    //  ---- window --------------------------------------------------------

    PanelWindow {
        id: win

        visible: root.isOpen

        WlrLayershell.namespace: "mono-cheatsheet"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        property string query: ""

        readonly property var results: {
            const q = win.query.trim().toLowerCase();
            if (q === "")
                return root.entries;
            const out = [];
            for (let i = 0; i < root.entries.length; i++) {
                const e = root.entries[i];
                const hay = (e.combo + " " + e.label).toLowerCase();
                if (hay.indexOf(q) >= 0)
                    out.push(e);
            }
            return out;
        }

        function scroll(rows: int): void {
            const max = Math.max(0, list.contentHeight - list.height);
            list.contentY = Math.max(0, Math.min(max, list.contentY + rows * Config.pickerRowHeight));
        }

        onVisibleChanged: {
            input.text = "";
            win.query = "";
            list.contentY = 0;
            if (win.visible)
                input.forceActiveFocus();
        }

        MouseArea {
            anchors.fill: parent

            onClicked: root.close()
        }

        Rectangle {
            id: panel

            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(parent.height * 0.12)
            width: Math.min(Config.cheatsheetWidth, parent.width - 48)
            height: header.height + 1 + body.height

            color: Theme.bg
            border.color: Theme.border
            border.width: 1

            MouseArea {
                anchors.fill: parent
            }

            Item {
                id: header

                width: parent.width
                height: 44

                MonoText {
                    id: promptLabel

                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: "keybinds"
                    color: Theme.fgFaint
                }

                MonoInput {
                    id: input

                    anchors.left: promptLabel.right
                    anchors.leftMargin: 10
                    anchors.right: countLabel.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter

                    font.family: Config.fontFamily
                    font.pixelSize: Config.fontSize + 2
                    font.weight: Config.fontWeight
                    color: Theme.fg
                    selectionColor: Theme.fg
                    selectedTextColor: Theme.bg
                    clip: true
                    focus: true

                    cursorDelegate: TextCursor { active: input.activeFocus }

                    onTextChanged: {
                        win.query = input.text;
                        list.contentY = 0;
                    }

                    Keys.onEscapePressed: root.close()
                    Keys.onDownPressed: win.scroll(1)
                    Keys.onUpPressed: win.scroll(-1)
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_PageDown) {
                            win.scroll(8);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_PageUp) {
                            win.scroll(-8);
                            event.accepted = true;
                        }
                    }
                }

                MonoText {
                    id: countLabel

                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: String(win.results.length)
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }
            }

            MonoDivider {
                anchors.top: header.bottom
                width: parent.width
                height: 1
                color: Theme.border
            }

            Item {
                id: body

                anchors.top: header.bottom
                anchors.topMargin: 1
                width: parent.width
                height: win.results.length === 0 ? 56 : Math.min(Config.cheatsheetMaxHeight, list.contentHeight)
                clip: true

                MonoText {
                    anchors.centerIn: parent
                    visible: win.results.length === 0
                    text: root.entries.length === 0 ? "no binds reported by hyprctl" : "nothing matches"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }

                ListView {
                    id: list

                    anchors.fill: parent
                    model: win.results
                    visible: win.results.length > 0
                    boundsBehavior: Flickable.StopAtBounds
                    //  No selection: nothing here is activated, it is a
                    //  reference sheet. Arrows and the wheel just scroll.
                    interactive: true

                    delegate: Item {
                        id: row

                        required property var modelData

                        width: list.width
                        height: Config.pickerRowHeight

                        MonoText {
                            id: combo

                            x: 14
                            anchors.verticalCenter: parent.verticalCenter
                            width: Config.cheatsheetKeyWidth
                            text: row.modelData?.combo ?? ""
                            color: Theme.fg
                            elide: Text.ElideRight
                        }

                        MonoText {
                            anchors.left: combo.right
                            anchors.leftMargin: 12
                            anchors.right: parent.right
                            anchors.rightMargin: 14
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.modelData?.label ?? ""
                            //  Binds you described read as documentation;
                            //  the ones falling back to a dispatcher name are
                            //  dimmer, so they are easy to spot and annotate.
                            color: (row.modelData?.described ?? false) ? Theme.fgDim : Theme.fgFaint
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}
