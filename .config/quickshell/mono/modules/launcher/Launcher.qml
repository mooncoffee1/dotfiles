//  mono :: launcher
//
//  Fullscreen overlay with a search box. Type to filter apps, Enter to run,
//  Escape to close. Start the query with ">" to run a raw shell command.
//  Text only, no icons - it stays monochrome and has nothing to load.
//  Ordered by how often you launch things, then alphabetically.
//
//  Opened from Hyprland with:  qs -c mono ipc call launcher toggle

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import "../../components/Navigation.js" as Nav
import qs.components
import qs.services

Scope {
    id: root

    property bool isOpen: false

    function toggle(): void {
        root.isOpen = !root.isOpen;
    }

    function openLauncher(): void {
        root.isOpen = true;
    }

    function closeLauncher(): void {
        root.isOpen = false;
    }

    PanelWindow {
        id: win

        visible: root.isOpen

        WlrLayershell.namespace: "mono-launcher"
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
        property int selected: 0

        readonly property bool runMode: win.query.startsWith(Config.launcherRunPrefix)
        readonly property string runCommand: win.runMode ? win.query.slice(Config.launcherRunPrefix.length).trim() : ""

        readonly property var results: {
            if (!root.isOpen || win.runMode)
                return [];

            const q = win.query.trim().toLowerCase();
            const entries = DesktopEntries.applications?.values ?? [];
            const scored = [];

            for (let i = 0; i < entries.length; i++) {
                const entry = entries[i];
                if (!entry || entry.noDisplay)
                    continue;
                const s = win.score(entry, q);
                if (s > 0)
                    scored.push({
                        "entry": entry,
                        "score": s
                    });
            }

            scored.sort((a, b) => {
                //  How well it matches what you typed comes first: with an
                //  empty query everything scores the same, so the list you
                //  see on opening is ordered purely by use.
                if (b.score !== a.score)
                    return b.score - a.score;
                const ua = Usage.countFor(a.entry.id);
                const ub = Usage.countFor(b.entry.id);
                if (ub !== ua)
                    return ub - ua;
                return String(a.entry.name).localeCompare(String(b.entry.name));
            });

            const out = [];
            const limit = Math.min(scored.length, Config.launcherMaxResults);
            for (let i = 0; i < limit; i++)
                out.push(scored[i].entry);
            return out;
        }

        function score(entry: var, q: string): real {
            if (q === "")
                return 1;

            const name = String(entry.name ?? "").toLowerCase();
            const generic = String(entry.genericName ?? "").toLowerCase();
            const comment = String(entry.comment ?? "").toLowerCase();
            const id = String(entry.id ?? "").toLowerCase();

            if (name === q)
                return 120;
            if (name.startsWith(q))
                return 100;
            if (name.indexOf(q) >= 0)
                return 80;
            if (id.indexOf(q) >= 0)
                return 60;
            if (generic.indexOf(q) >= 0)
                return 45;
            if (comment.indexOf(q) >= 0)
                return 25;
            if (win.subsequence(name, q))
                return 15;
            return 0;
        }

        function subsequence(haystack: string, needle: string): bool {
            let i = 0;
            for (let j = 0; j < haystack.length; j++) {
                if (haystack[j] === needle[i])
                    i++;
                if (i === needle.length)
                    return true;
            }
            return needle.length === 0;
        }

        function move(delta: int): void {
            const count = win.results.length;
            if (count === 0)
                return;
            win.selected = ((win.selected + delta) % count + count) % count;
            list.positionViewAtIndex(win.selected, ListView.Contain);
        }

        function accept(): void {
            if (win.runMode) {
                if (win.runCommand !== "")
                    Quickshell.execDetached(["sh", "-c", win.runCommand]);
                root.closeLauncher();
                return;
            }

            const entry = win.results[win.selected];
            if (!entry)
                return;
            Usage.record(entry.id);
            entry.execute();
            root.closeLauncher();
        }

        onVisibleChanged: {
            input.text = "";
            win.query = "";
            win.selected = 0;
            if (win.visible)
                input.forceActiveFocus();
        }

        //  Click anywhere outside the panel to dismiss.
        MouseArea {
            anchors.fill: parent

            onClicked: root.closeLauncher()
        }

        Rectangle {
            id: panel

            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(parent.height * 0.18)
            width: Config.launcherWidth
            height: pageHead.height + 1 + header.height + (listBox.visible ? listBox.height + 1 : 0) + (emptyState.visible ? emptyState.height + 1 : 0) + footer.height

            color: Theme.bg
            border.color: Theme.border
            border.width: 1

            //  Swallow clicks so they don't reach the dismiss area.
            MouseArea {
                anchors.fill: parent
            }

            MonoHeader {
                id: pageHead
                width: parent.width
                title: win.runMode ? "run" : "launcher"
                detail: win.runMode ? "--" : String(win.results.length).padStart(2, "0")
                backVisible: false
            }
            MonoDivider { anchors.top: pageHead.bottom; width: parent.width }

            MonoFooter {
                id: footer
                anchors.bottom: parent.bottom
                width: parent.width
                hints: win.runMode ? "enter: run   esc: close" : "enter: open   up/down: select   esc: close"
            }

            Item {
                id: header
                anchors.top: pageHead.bottom
                anchors.topMargin: 1

                width: parent.width
                height: 40

                MonoText {
                    id: prompt

                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: ">"
                    font.family: Config.fontMono
                    font.letterSpacing: 0
                    color: Theme.fgFaint
                }

                MonoInput {
                    id: input

                    anchors.left: prompt.right
                    anchors.leftMargin: 10
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter

                    font.family: Config.fontFamily
                    font.pixelSize: Config.fontSize
                    font.weight: Config.fontWeight
                    color: Theme.fg
                    selectionColor: Theme.fg
                    selectedTextColor: Theme.bg
                    clip: true
                    focus: true

                    cursorDelegate: TextCursor { active: input.activeFocus }

                    onTextChanged: {
                        win.query = input.text;
                        win.selected = 0;
                    }

                    Keys.onEscapePressed: root.closeLauncher()
                    Keys.onReturnPressed: win.accept()
                    Keys.onEnterPressed: win.accept()
                    Keys.onDownPressed: win.move(1)
                    Keys.onUpPressed: win.move(-1)
                    Keys.onTabPressed: win.move(1)
                    Keys.onBacktabPressed: win.move(-1)
                Keys.onPressed: event => { Nav.handle(event, delta => win.move(delta), () => input.clear(), () => win.selected = 0, () => win.selected = Math.max(0, win.results.length - 1), () => input.forceActiveFocus()); }
                }


            }

            MonoDivider {
                anchors.top: header.bottom
                width: parent.width
                height: 1
                color: Theme.border
                visible: listBox.visible || emptyState.visible
            }

            Item {
                id: emptyState
                anchors.top: header.bottom
                anchors.topMargin: 1
                width: parent.width
                height: 56
                visible: !win.runMode && win.results.length === 0
                MonoEmptyState {
                    anchors.centerIn: parent
                    width: parent.width - 24
                    artwork: "[--]"
                    message: "no matches."
                }
            }

            Item {
                id: listBox

                anchors.top: header.bottom
                anchors.topMargin: 1
                width: parent.width
                height: Math.min(Config.launcherMaxHeight, list.contentHeight)
                visible: !win.runMode && win.results.length > 0
                clip: true

                ListView {
                    id: list

                    anchors.fill: parent
                    model: win.results
                    currentIndex: win.selected
                    onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
                    boundsBehavior: Flickable.StopAtBounds
                    highlightMoveDuration: 0

                    delegate: MonoListRow {
                        id: row

                        required property var modelData
                        required property int index

                        width: list.width
                        height: Config.launcherRowHeight
                        selected: row.index === win.selected
                        hovered: rowMouse.containsMouse
                        terminal: true

                            //  No hoverEnabled on purpose: selection is
                            //  the keyboard's alone. A filtered or
                            //  scrolled list moves rows under a pointer
                            //  that never moved, which fires an enter and
                            //  drags the selection to whatever happens to
                            //  be under the cursor - so you press Enter on
                            //  something you did not choose.
                        MouseArea {
                                id: rowMouse
                                hoverEnabled: true
                            anchors.fill: parent

                            onClicked: {
                                win.selected = row.index;
                                win.accept();
                            }
                        }

                        MonoText {
                            id: nameLabel

                            x: row.contentInset
                            width: Math.min(implicitWidth, Math.max(0, row.width * 0.6 - x))
                            elide: Text.ElideRight
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.modelData?.name ?? ""
                            color: row.ink
                        }

                        MonoText {
                            anchors.left: nameLabel.right
                            anchors.leftMargin: 12
                            anchors.right: parent.right
                            anchors.rightMargin: 14
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.modelData?.genericName ?? ""
                            color: row.detailInk
                            font.pixelSize: Config.fontSmall
                            elide: Text.ElideRight
                            horizontalAlignment: Text.AlignRight
                        }
                    }
                }
            }
        }
    }
}
