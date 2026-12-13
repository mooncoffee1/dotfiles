//  mono :: settings / applications
//
//  Which program opens what. This is xdg-mime underneath, which is a
//  per-mime-type setting - but nobody thinks "which application handles
//  x-scheme-handler/mailto", they think "what opens my email". So each
//  row here sets every type that goes with it in one go.

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components

Item {
    id: page

    //  label, the types it really covers, and the type whose current
    //  value stands for the row.
    readonly property var roles: [
        { "label": "web pages",  "types": ["x-scheme-handler/http", "x-scheme-handler/https", "text/html"] },
        { "label": "email",      "types": ["x-scheme-handler/mailto"] },
        { "label": "plain text", "types": ["text/plain"] },
        { "label": "images",     "types": ["image/png", "image/jpeg", "image/gif", "image/webp"] },
        { "label": "video",      "types": ["video/mp4", "video/x-matroska", "video/webm"] },
        { "label": "audio",      "types": ["audio/mpeg", "audio/flac", "audio/x-wav"] },
        { "label": "pdf",        "types": ["application/pdf"] },
        { "label": "folders",    "types": ["inode/directory"] },
        { "label": "archives",   "types": ["application/zip", "application/x-tar", "application/gzip"] }
    ]

    //  mime type -> desktop file id, as xdg-mime reports it.
    property var defaults: ({})
    property string picking: ""

    Component.onCompleted: query.running = true

    function currentFor(role): string {
        const id = String(page.defaults[role.types[0]] ?? "");
        if (id === "")
            return "not set";
        const entry = page.entryFor(id);
        return entry ? String(entry.name) : String(id).replace(".desktop", "");
    }

    //  Every .desktop in the three directories the spec names, read
    //  directly rather than through DesktopEntries.
    //
    //  DesktopEntries is a launcher list: it answers "what can I start
    //  from a menu". A MIME handler is a different question - swayimg is
    //  a perfectly good image handler and is not meant to sit in an
    //  applications menu, so it was never in that list at all. Dropping
    //  the NoDisplay filter could not help, because the entry was
    //  missing upstream of the filter.
    property var apps: []

    function entryFor(id: string): var {
        const want = String(id).replace(".desktop", "");
        for (let i = 0; i < page.apps.length; i++) {
            if (String(page.apps[i].id).replace(".desktop", "") === want)
                return page.apps[i];
        }
        return null;
    }

    Process {
        id: listApps

        running: true

        command: ["sh", "-c",
            'for d in /usr/share/applications /usr/local/share/applications '
          + '"$HOME/.local/share/applications"; do [ -d "$d" ] || continue; '
          + 'for f in "$d"/*.desktop; do [ -f "$f" ] || continue; '
          + 'n=$(grep -m1 "^Name=" "$f" 2>/dev/null | cut -d= -f2-); '
          + '[ -n "$n" ] || n="${f##*/}"; '
          + 'h=$(grep -c "^NoDisplay=true" "$f" 2>/dev/null); '
          + 'printf "%s\t%s\t%s\n" "${f##*/}" "$n" "$h"; done; done']

        stdout: StdioCollector {
            id: listOut

            onStreamFinished: {
                const seen = ({});
                const lines = String(listOut.text).split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const f = lines[i].split("\t");
                    if (f.length < 2 || f[0] === "")
                        continue;
                    //  A user's own copy in ~/.local shadows the system
                    //  one and is read last, so last wins.
                    seen[f[0]] = {
                        "id": f[0],
                        "name": f[1],
                        "hidden": String(f[2] ?? "0").trim() !== "0"
                    };
                }
                const out = [];
                for (const key of Object.keys(seen))
                    out.push(seen[key]);
                out.sort((a, b) => String(a.name).localeCompare(String(b.name)));
                page.apps = out;
            }
        }
    }

    function openPicker(role): void {
        const current = String(page.defaults[role.types[0]] ?? "");
        const out = [];
        for (let i = 0; i < page.apps.length; i++) {
            const e = page.apps[i];
            out.push({
                "label": String(e.name),
                //  Worth saying: it will not be in your launcher either.
                "detail": e.hidden ? "not in menus" : "",
                "current": String(e.id).replace(".desktop", "")
                    === current.replace(".desktop", ""),
                "value": String(e.id)
            });
        }

        page.picking = JSON.stringify(role.types);
        chooser.title = "what opens " + role.label;
        chooser.items = out;
        chooser.open();
    }

    function assign(desktopId: string): void {
        let types = [];
        try {
            types = JSON.parse(page.picking) ?? [];
        } catch (e) {
            return;
        }
        if (types.length === 0)
            return;
        const id = String(desktopId).replace(".desktop", "") + ".desktop";
        //  One call, every type: xdg-mime takes a list.
        const args = ["xdg-mime", "default", id].concat(types);
        Quickshell.execDetached(args);
        //  xdg-mime writes a file; re-read rather than guessing it worked.
        recheck.restart();
    }

    Timer {
        id: recheck

        interval: 400

        onTriggered: query.running = true
    }

    Process {
        id: query

        command: ["sh", "-c",
            "for m in " + page.roles.map(r => r.types.join(" ")).join(" ")
            + "; do printf '%s\\t%s\\n' \"$m\" \"$(xdg-mime query default \"$m\" 2>/dev/null)\"; done"]

        stdout: StdioCollector {
            id: queryOut

            onStreamFinished: {
                const out = ({});
                const lines = String(queryOut.text).split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const parts = lines[i].split("\t");
                    if (parts.length < 2)
                        continue;
                    const value = String(parts[1]).trim();
                    if (value !== "")
                        out[String(parts[0]).trim()] = value;
                }
                page.defaults = out;
            }
        }
    }

    component RoleRow: Rectangle {
        id: role

        required property var entry

        width: parent ? parent.width : 0
        height: 32
        color: hover.containsMouse ? Theme.surface : "transparent"

        MonoText {
            x: 2
            anchors.verticalCenter: parent.verticalCenter
            text: role.entry.label
            color: Theme.fgDim
        }

        MonoText {
            id: hint

            anchors.right: parent.right
            anchors.rightMargin: 2
            anchors.verticalCenter: parent.verticalCenter
            text: "change"
            color: hover.containsMouse ? Theme.fgDim : Theme.fgFaint
            font.pixelSize: Config.fontSmall
            font.letterSpacing: 1
        }

        MonoText {
            anchors.right: hint.left
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            width: role.width / 2
            horizontalAlignment: Text.AlignRight
            elide: Text.ElideRight
            text: page.currentFor(role.entry)
            color: Theme.fg
        }

        MouseArea {
            id: hover

            anchors.fill: parent
            hoverEnabled: true

            onClicked: page.openPicker(role.entry)
        }
    }

    Flickable {
        id: flick

        anchors.fill: parent
        contentHeight: body.implicitHeight + 48
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: body

            x: 16
            y: 16
            width: parent.width - 36
            spacing: 18

            SectionHead { text: "default applications" }

            Column {
                width: parent.width
                spacing: 0

                Repeater {
                    model: page.roles

                    RoleRow {
                        required property var modelData

                        entry: modelData
                    }
                }
            }

            MonoText {
                width: parent.width
                wrapMode: Text.Wrap
                text: "written to mimeapps.list, the same file every desktop reads"
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }
    }

    ChoiceOverlay {
        id: chooser

        anchors.fill: parent

        onChosen: value => page.assign(String(value))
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
