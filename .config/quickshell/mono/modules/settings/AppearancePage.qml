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

    //  Nothing on this page means anything until the probe answers, and
    //  a warning drawn in red against values that are simply not read
    //  yet looks exactly like a page full of errors.
    property bool probed: false
    property var themes: []
    property var icons: []
    property var cursors: []
    property var qtStyles: []
    property var qtSchemes: []
    property var families: []
    property string picking: ""

    Component.onCompleted: probe.running = true

    function value(key: string, fallback: string): string {
        const raw = page.current[key];
        if (raw === undefined || raw === null)
            return fallback;
        const v = String(raw).trim();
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
          + 'q() { grep -m1 "^$1=" "$HOME/.config/qt6ct/qt6ct.conf" 2>/dev/null'
          + ' | cut -d= -f2-; }; '
          + 'printf "gtk=%s\\n" "$(g gtk-theme)"; '
          + 'printf "icon=%s\\n" "$(g icon-theme)"; '
          + 'printf "cursor=%s\\n" "$(g cursor-theme)"; '
          + 'printf "cursorsize=%s\\n" "$(gsettings get org.gnome.desktop.interface cursor-size 2>/dev/null | tr -dc 0-9)"; '
          + 'printf "font=%s\\n" "$(g font-name)"; '
          + 'printf "mono=%s\\n" "$(g monospace-font-name)"; '
          + 'printf "qt=%s\\n" "${QT_QPA_PLATFORMTHEME:-unset}"; '
          + 'printf "qtstyle=%s\\n" "$(q style)"; '
          + 'printf "qtcolors=%s\\n" "$(q color_scheme_path)"; '
          + 'for d in /usr/share/themes "$HOME/.themes"; do '
          + '[ -d "$d" ] && for x in "$d"/*; do [ -d "$x/gtk-3.0" ] || [ -d "$x/gtk-4.0" ] '
          + '&& printf "theme=%s\\n" "${x##*/}"; done; done; '
          + 'for d in /usr/share/icons "$HOME/.icons"; do '
          + '[ -d "$d" ] && for x in "$d"/*; do [ -d "$x" ] || continue; '
          + '[ -d "$x/cursors" ] && printf "curs=%s\\n" "${x##*/}"; '
          + '[ -f "$x/index.theme" ] && [ ! -d "$x/cursors" ] && printf "icons=%s\\n" "${x##*/}"; '
          + 'done; done; '
          + 'for d in /usr/share/qt6ct/colors "$HOME/.config/qt6ct/colors"; do '
          + '[ -d "$d" ] && for c in "$d"/*.conf; do [ -f "$c" ] && printf "qtc=%s\\n" "$c"; done; done; '
          + 'for d in /usr/lib/qt6/plugins/styles /usr/lib/qt/plugins/styles; do '
          + '[ -d "$d" ] && for s in "$d"/*.so; do b="${s##*/}"; b="${b%.so}"; '
          + 'printf "qts=%s\\n" "${b#libq}"; done; done; '
          + 'printf "qts=Fusion\\nqts=Windows\\n"; '
          + 'fc-list : family 2>/dev/null | tr "," "\\n" | sed "s/^ *//;s/ *$//" '
          + '| grep -v "^$" | sort -u | sed "s/^/fam=/"']

        stdout: StdioCollector {
            id: probeOut

            onStreamFinished: {
                page.probed = true;
                const cur = ({});
                const themes = [];
                const icons = [];
                const cursors = [];
                const qtStyles = [];
                const qtSchemes = [];
                const families = [];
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
                    else if (k === "qts")
                        qtStyles.push(v);
                    else if (k === "qtc")
                        qtSchemes.push(v);
                    else if (k === "fam")
                        families.push(v);
                    else
                        cur[k] = v;
                }
                const uniq = a => a.filter((x, i) => a.indexOf(x) === i).sort();
                page.current = cur;
                page.themes = uniq(themes);
                page.icons = uniq(icons);
                page.cursors = uniq(cursors);
                page.qtStyles = uniq(qtStyles);
                page.qtSchemes = uniq(qtSchemes);
                page.families = uniq(families);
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

    //  Writes key=value under a named section, creating either if it is
    //  not there. qt6ct rewrites this file whole when it runs, so this
    //  only ever touches the one line - whatever else is in there stays.
    function writeSection(file: string, section: string, key: string, value: string): void {
        Quickshell.execDetached(["sh", "-c",
            'f=' + JSON.stringify(file) + '; s=' + JSON.stringify(section)
          + '; k=' + JSON.stringify(key) + '; v=' + JSON.stringify(value) + '; '
          + 'mkdir -p "$(dirname "$f")"; [ -f "$f" ] || printf "[%s]\n" "$s" > "$f"; '
          + 'grep -q "^\[$s\]" "$f" || printf "\n[%s]\n" "$s" >> "$f"; '
          + 'if grep -q "^$k=" "$f"; then sed -i "s|^$k=.*|$k=$v|" "$f"; '
          + 'else sed -i "/^\[$s\]/a $k=$v" "$f"; fi']);
        page.refresh();
    }

    function shortPath(p: string): string {
        const parts = String(p).split("/");
        return String(parts[parts.length - 1]).replace(".conf", "");
    }

    function openPicker(kind: string): void {
        const lists = ({
            "gtk": [page.themes, page.value("gtk", ""), "gtk theme"],
            "icon": [page.icons, page.value("icon", ""), "icon theme"],
            "cursor": [page.cursors, page.value("cursor", ""), "cursor theme"],
            "qtstyle": [page.qtStyles, page.value("qtstyle", ""), "qt style"],
            "qtcolors": [page.qtSchemes, page.value("qtcolors", ""), "qt colour scheme"],
            "font": [page.families, String(page.value("font", "").replace(/ \d+$/, "")), "interface font"],
            "mono": [page.families, String(page.value("mono", "").replace(/ \d+$/, "")), "monospace font"],
            "shellfont": [page.families, Config.fontFamily, "shell interface font"],
            "shellmono": [page.families, Config.fontMono, "shell monospace font"]
        });
        const entry = lists[kind];
        if (!entry)
            return;
        const out = [];
        for (let i = 0; i < entry[0].length; i++) {
            const raw = entry[0][i];
            out.push({
                "label": kind === "qtcolors" ? page.shortPath(raw) : raw,
                "detail": raw === entry[1] ? "in use" : "",
                "current": raw === entry[1],
                "value": raw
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

            SectionHead { text: "shell colour" }

            Item {
                width: parent.width
                height: 40

                MonoText {
                    id: codedCap

                    anchors.top: parent.top
                    anchors.topMargin: 3
                    text: "colour coded meters"
                    color: Theme.fgDim
                }

                MonoText {
                    anchors.left: codedCap.left
                    anchors.right: parent.right
                    anchors.top: codedCap.bottom
                    anchors.topMargin: 2
                    wrapMode: Text.Wrap
                    text: "green, amber and red on load, temperature, battery and volume"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }

                Row {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    spacing: 6

                    Action {
                        label: Config.meterColorCoded ? "on" : "off"
                        lit: Config.meterColorCoded
                        onActivated: Prefs.set("meterColorCoded", !Config.meterColorCoded)
                    }

                    Action {
                        label: "reset"
                        dim: !Prefs.has("meterColorCoded")
                        onActivated: Prefs.clear("meterColorCoded")
                    }
                }
            }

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

            SectionHead { text: "fonts" }

            Column {
                width: parent.width
                spacing: 0

                ChoiceRow {
                    caption: "interface"
                    current: page.value("font", "unknown")
                    count: page.families.length
                    onActivated: page.openPicker("font")
                }

                ChoiceRow {
                    caption: "monospace"
                    current: page.value("mono", "unknown")
                    count: page.families.length
                    onActivated: page.openPicker("mono")
                }

            }

            SectionHead {
                text: "shell"
                trailing: Prefs.has("fontFamily") || Prefs.has("fontMono")
                    || Prefs.has("fontSize") ? "changed" : ""
            }

            Column {
                width: parent.width
                spacing: 0

                ChoiceRow {
                    caption: "interface"
                    current: Config.fontFamily
                    count: page.families.length
                    onActivated: page.openPicker("shellfont")
                }

                ChoiceRow {
                    caption: "monospace"
                    current: Config.fontMono
                    count: page.families.length
                    onActivated: page.openPicker("shellmono")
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

                    Action {
                        label: "-"
                        //  The small size follows the main one, a point
                        //  behind, so one control does both.
                        onActivated: {
                            const n = Math.max(8, Config.fontSize - 1);
                            Prefs.set("fontSize", n);
                            Prefs.set("fontSmall", Math.max(7, n - 1));
                        }
                    }

                    Rectangle {
                        width: 54
                        height: 22
                        color: "transparent"
                        border.width: 1
                        border.color: Theme.border

                        MonoText {
                            anchors.centerIn: parent
                            text: Config.fontSize + "px"
                            color: Theme.fg
                            font.pixelSize: Config.fontSmall
                        }
                    }

                    Action {
                        label: "+"
                        onActivated: {
                            const n = Math.min(22, Config.fontSize + 1);
                            Prefs.set("fontSize", n);
                            Prefs.set("fontSmall", Math.max(7, n - 1));
                        }
                    }

                    Action {
                        label: "reset"
                        dim: !(Prefs.has("fontFamily") || Prefs.has("fontMono")
                            || Prefs.has("fontSize") || Prefs.has("fontSmall"))
                        onActivated: {
                            Prefs.clear("fontFamily");
                            Prefs.clear("fontMono");
                            Prefs.clear("fontSize");
                            Prefs.clear("fontSmall");
                        }
                    }
                }
            }

            MonoText {
                width: parent.width
                wrapMode: Text.Wrap
                text: "the shell redraws as you change these"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }

            SectionHead { text: "qt" }

            Column {
                width: parent.width
                spacing: 0

                ChoiceRow {
                    caption: "style"
                    current: page.value("qtstyle", "not set")
                    count: page.qtStyles.length
                    onActivated: page.openPicker("qtstyle")
                }

                ChoiceRow {
                    caption: "colour scheme"
                    current: page.shortPath(page.value("qtcolors", "not set"))
                    count: page.qtSchemes.length
                    onActivated: page.openPicker("qtcolors")
                }

                InfoRow { key: "platform theme"; value: page.value("qt", "unset") }
            }

            MonoText {
                width: parent.width
                wrapMode: Text.Wrap
                //  Only once there is an answer. Before that this was a
                //  red warning about a value nobody had read yet.
                visible: page.probed
                text: page.value("qt", "unset") === "unset"
                    ? "QT_QPA_PLATFORMTHEME is not set, so qt applications ignore these - set it to qt6ct in your hyprland env"
                    : "only the one line is rewritten, so whatever else qt6ct keeps in there stays"
                color: page.value("qt", "unset") === "unset" ? Theme.bad : Theme.fgFaint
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
            const qt = Quickshell.env("HOME") + "/.config/qt6ct/qt6ct.conf";
            //  A font setting is "Family Size"; only the family is being
            //  chosen here, so whatever size is set already is kept.
            const size = s => {
                const m = String(s).match(/\d+$/);
                return m ? " " + m[0] : " 11";
            };
            if (page.picking === "gtk")
                page.apply("gtk-theme", "gtk-theme-name", v);
            else if (page.picking === "icon")
                page.apply("icon-theme", "gtk-icon-theme-name", v);
            else if (page.picking === "cursor")
                page.applyCursor(v, Number(page.value("cursorsize", "24")));
            else if (page.picking === "qtstyle")
                page.writeSection(qt, "Appearance", "style", v);
            else if (page.picking === "qtcolors")
                page.writeSection(qt, "Appearance", "color_scheme_path", v);
            else if (page.picking === "font")
                page.apply("font-name", "gtk-font-name", v + size(page.value("font", "11")));
            else if (page.picking === "mono")
                page.apply("monospace-font-name", "gtk-font-name", v + size(page.value("mono", "11")));
            else if (page.picking === "shellfont")
                Prefs.set("fontFamily", v);
            else if (page.picking === "shellmono")
                Prefs.set("fontMono", v);
        }
    }
}
