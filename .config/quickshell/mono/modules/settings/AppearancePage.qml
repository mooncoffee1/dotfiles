//  mono :: settings / appearance
//
//  The GTK and Qt side of the desktop - the part that is not the shell.
//  nwg-look and qt6ct, in the shell's own language.
//
//  Written three ways on purpose, because three kinds of application
//  read three different places: gsettings for GTK4 and libadwaita, the
//  gtk-3.0 and gtk-4.0 settings.ini for GTK3 and for sessions with no
//  settings daemon, and hyprctl setcursor so the change takes effect on
//  the pointer you are holding rather than at the next login.
//
//  Qt is left read-only. qt6ct owns those files and rewrites them whole,
//  so editing them underneath it loses whatever else it had in there.

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components

Item {
    id: page

    property var current: ({})
    property var themes: []
    property var icons: []
    property var cursors: []
    property string picking: ""

    Component.onCompleted: probe.running = true

    function value(key: string, fallback: string): string {
        const v = String(page.current[key] ?? "").trim();
        return v !== "" && v !== "''" ? v : fallback;
    }

    function refresh(): void {
        settle.restart();
    }

    Timer {
        id: settle

        interval: 400

        onTriggered: probe.running = true
    }

    Process {
        id: probe

        command: ["sh", "-c",
            'g() { gsettings get org.gnome.desktop.interface "$1" 2>/dev/null'
          + ' | sed "s/^.//;s/.$//"; }; '
          + 'printf "gtk=%s\\n" "$(g gtk-theme)"; '
          + 'printf "icon=%s\\n" "$(g icon-theme)"; '
          + 'printf "cursor=%s\\n" "$(g cursor-theme)"; '
          + 'printf "cursorsize=%s\\n" "$(gsettings get org.gnome.desktop.interface cursor-size 2>/dev/null | tr -dc 0-9)"; '
          + 'printf "font=%s\\n" "$(g font-name)"; '
          + 'printf "qt=%s\\n" "${QT_QPA_PLATFORMTHEME:-unset}"; '
          + 'for d in /usr/share/themes "$HOME/.themes"; do '
          + '[ -d "$d" ] && for t in "$d"/*; do [ -d "$t/gtk-3.0" ] || [ -d "$t/gtk-4.0" ] '
          + '&& printf "theme=%s\\n" "${t##*/}"; done; done; '
          + 'for d in /usr/share/icons "$HOME/.icons"; do '
          + '[ -d "$d" ] && for t in "$d"/*; do [ -d "$t" ] || continue; '
          + '[ -d "$t/cursors" ] && printf "curs=%s\\n" "${t##*/}"; '
          + '[ -f "$t/index.theme" ] && [ ! -d "$t/cursors" ] && printf "icons=%s\\n" "${t##*/}"; '
          + 'done; done']

        stdout: StdioCollector {
            id: probeOut

            onStreamFinished: {
                const cur = ({});
                const themes = [];
                const icons = [];
                const cursors = [];
                const lines = String(probeOut.text).split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const eq = lines[i].indexOf("=");
                    if (eq <= 0)
                        continue;
                    const k = lines[i].slice(0, eq);
                    const v = lines[i].slice(eq + 1).trim();
                    if (v === "")
                        continue;
                    if (k === "theme")
                        themes.push(v);
                    else if (k === "icons")
                        icons.push(v);
                    else if (k === "curs")
                        cursors.push(v);
                    else
                        cur[k] = v;
                }
                const uniq = a => a.filter((x, i) => a.indexOf(x) === i).sort();
                page.current = cur;
                page.themes = uniq(themes);
                page.icons = uniq(icons);
                page.cursors = uniq(cursors);
            }
        }
    }

    //  gsettings for the daemon, settings.ini for everyone else.
    function apply(gkey: string, ikey: string, value: string): void {
        const q = JSON.stringify(value);
        Quickshell.execDetached(["sh", "-c",
            'gsettings set org.gnome.desktop.interface ' + gkey + ' ' + q + ' 2>/dev/null; '
          + 'set_ini() { f="$1"; k="$2"; v="$3"; mkdir -p "$(dirname "$f")"; '
          + '[ -f "$f" ] || printf "[Settings]\\n" > "$f"; '
          + 'grep -q "^$k=" "$f" && sed -i "s|^$k=.*|$k=$v|" "$f" '
          + '|| sed -i "/^\\[Settings\\]/a $k=$v" "$f"; }; '
          + 'for v in 3.0 4.0; do set_ini "$HOME/.config/gtk-$v/settings.ini" '
          + ikey + ' ' + q + '; done']);
        page.refresh();
    }

    function applyCursor(theme: string, size: int): void {
        const q = JSON.stringify(theme);
        Quickshell.execDetached(["sh", "-c",
            'gsettings set org.gnome.desktop.interface cursor-theme ' + q + ' 2>/dev/null; '
          + 'gsettings set org.gnome.desktop.interface cursor-size ' + size + ' 2>/dev/null; '
          + 'set_ini() { f="$1"; k="$2"; v="$3"; mkdir -p "$(dirname "$f")"; '
          + '[ -f "$f" ] || printf "[Settings]\\n" > "$f"; '
          + 'grep -q "^$k=" "$f" && sed -i "s|^$k=.*|$k=$v|" "$f" '
          + '|| sed -i "/^\\[Settings\\]/a $k=$v" "$f"; }; '
          + 'for v in 3.0 4.0; do '
          + 'set_ini "$HOME/.config/gtk-$v/settings.ini" gtk-cursor-theme-name ' + q + '; '
          + 'set_ini "$HOME/.config/gtk-$v/settings.ini" gtk-cursor-theme-size ' + size + '; done; '
          + 'hyprctl setcursor ' + q + ' ' + size + ' >/dev/null 2>&1']);
        page.refresh();
    }

    function openPicker(kind: string): void {
        const lists = ({
            "gtk": [page.themes, page.value("gtk", ""), "gtk theme"],
            "icon": [page.icons, page.value("icon", ""), "icon theme"],
            "cursor": [page.cursors, page.value("cursor", ""), "cursor theme"]
        });
        const entry = lists[kind];
        if (!entry)
            return;
        const out = [];
        for (let i = 0; i < entry[0].length; i++) {
            out.push({
                "label": entry[0][i],
                "detail": entry[0][i] === entry[1] ? "in use" : "",
                "current": entry[0][i] === entry[1],
                "value": entry[0][i]
            });
        }
        page.picking = kind;
        chooser.title = entry[2];
        chooser.items = out;
        chooser.open();
    }

    component ChoiceRow: Rectangle {
        id: choice

        property string caption: ""
        property string current: ""
        property int count: 0

        signal activated

        width: parent ? parent.width : 0
        height: 28
        color: hover.containsMouse ? Theme.surface : "transparent"

        MonoText {
            x: 2
            anchors.verticalCenter: parent.verticalCenter
            text: choice.caption
            color: Theme.fgFaint
            font.pixelSize: Config.fontSmall
        }

        MonoText {
            id: hint

            anchors.right: parent.right
            anchors.rightMargin: 2
            anchors.verticalCenter: parent.verticalCenter
            text: "[" + choice.count + "]"
            color: hover.containsMouse ? Theme.fgDim : Theme.fgFaint
            font.family: Config.fontMono
            font.pixelSize: Config.fontSmall
            font.letterSpacing: 0
        }

        MonoText {
            anchors.right: hint.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            width: choice.width * 0.55
            horizontalAlignment: Text.AlignRight
            elide: Text.ElideRight
            text: choice.current
            color: Theme.fg
        }

        MouseArea {
            id: hover

            anchors.fill: parent
            hoverEnabled: true

            onClicked: choice.activated()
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

            SectionHead { text: "gtk" }

            Column {
                width: parent.width
                spacing: 0

                ChoiceRow {
                    caption: "theme"
                    current: page.value("gtk", "unknown")
                    count: page.themes.length
                    onActivated: page.openPicker("gtk")
                }

                ChoiceRow {
                    caption: "icons"
                    current: page.value("icon", "unknown")
                    count: page.icons.length
                    onActivated: page.openPicker("icon")
                }
            }

            SectionHead { text: "pointer" }

            Column {
                width: parent.width
                spacing: 0

                ChoiceRow {
                    caption: "cursor"
                    current: page.value("cursor", "unknown")
                    count: page.cursors.length
                    onActivated: page.openPicker("cursor")
                }
            }

            Item {
                width: parent.width
                height: 28

                MonoText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "size"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Repeater {
                        model: [16, 24, 32, 48]

                        Action {
                            required property var modelData

                            label: String(modelData)
                            lit: Number(page.value("cursorsize", "24")) === modelData

                            onActivated: page.applyCursor(page.value("cursor", "Adwaita"), modelData)
                        }
                    }
                }
            }

            SectionHead { text: "font" }

            Column {
                width: parent.width
                spacing: 0

                InfoRow { key: "interface"; value: page.value("font", "unknown") }
                InfoRow { key: "shell"; value: Config.fontFamily + "  ·  " + Config.fontMono }
            }

            MonoText {
                width: parent.width
                wrapMode: Text.Wrap
                text: "the shell's own fonts are in config/Config.qml - they are a theme decision, not a setting"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }

            SectionHead { text: "qt" }

            Column {
                width: parent.width
                spacing: 0

                InfoRow { key: "platform theme"; value: page.value("qt", "unset") }
            }

            MonoText {
                width: parent.width
                wrapMode: Text.Wrap
                text: "read only: qt6ct rewrites its own config whole, so editing it from here would drop whatever else is in it"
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

    ChoiceOverlay {
        id: chooser

        anchors.fill: parent

        onChosen: value => {
            const v = String(value);
            if (page.picking === "gtk")
                page.apply("gtk-theme", "gtk-theme-name", v);
            else if (page.picking === "icon")
                page.apply("icon-theme", "gtk-icon-theme-name", v);
            else if (page.picking === "cursor")
                page.applyCursor(v, Number(page.value("cursorsize", "24")));
        }
    }
}
