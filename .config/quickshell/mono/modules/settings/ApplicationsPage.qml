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
        return entry ? String(entry.name) : id.replace(/\.desktop$/, "");
    }

    function entryFor(id: string): var {
        const want = String(id).replace(/\.desktop$/, "").toLowerCase();
        const all = DesktopEntries.applications?.values ?? [];
        for (let i = 0; i < all.length; i++) {
            if (String(all[i].id).replace(/\.desktop$/, "").toLowerCase() === want)
                return all[i];
        }
        return null;
    }

    function openPicker(role): void {
        const current = String(page.defaults[role.types[0]] ?? "");
        const all = DesktopEntries.applications?.values ?? [];
        const out = [];
        for (let i = 0; i < all.length; i++) {
            const e = all[i];
            if (!e)
                continue;
            out.push({
                "label": String(e.name),
                //  Worth saying: it will not be in your launcher.
                "detail": e.noDisplay ? "not in menus" : "",
                "current": String(e.id).replace(/\.desktop$/, "")
                    === current.replace(/\.desktop$/, ""),
                "value": String(e.id)
            });
        }
        out.sort((a, b) => String(a.label).localeCompare(String(b.label)));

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
        const id = String(desktopId).replace(/\.desktop$/, "") + ".desktop";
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
