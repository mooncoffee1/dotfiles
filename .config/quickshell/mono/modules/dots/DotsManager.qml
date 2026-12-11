//  mono :: dotfiles
//
//  A picker over ~/.config that hands the work to `mono-dots`. Nothing about
//  git lives in here: this reads `mono-dots scan --json` and
//  `mono-dots status --json`, and every action is a subcommand. The CLI is
//  the thing that actually works - this is a nicer way to drive it.
//
//  Up/Down to move, Space to track or untrack, S to sync, G to connect
//  GitHub, R to re-read, Escape to close.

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
    property var state: ({})
    property string message: ""
    property bool busy: false

    readonly property string bin: Config.dotsBin

    function toggle(): void {
        if (root.isOpen)
            root.close();
        else
            root.open();
    }

    function open(): void {
        root.refresh();
        root.isOpen = true;
    }

    function close(): void {
        root.isOpen = false;
    }

    //  A full re-read walks every directory under ~/.config to measure it,
    //  which is far too expensive to do after every keypress. Only `R`, a
    //  sync and a failed action pay for it.
    function refresh(): void {
        root.remember();
        scanner.running = true;
        reporter.running = true;
    }

    //  Just the git side: tracked count, dirty files, ahead count. Cheap,
    //  because it is bounded by the tracked paths.
    function refreshStatus(): void {
        reporter.running = true;
    }

    //  ---- keeping your place --------------------------------------------
    //  Assigning to a ListView's model rebuilds the view and sends it back
    //  to the top. Ticking a box should leave the cursor exactly where it
    //  was so the next one is one keypress away, so every assignment to
    //  `entries` is bracketed by these two.
    property string anchorPath: ""
    property real anchorY: 0

    function remember(): void {
        root.anchorPath = String(root.entries[list.currentIndex]?.path ?? "");
        root.anchorY = list.contentY;
    }

    function restore(): void {
        if (root.anchorPath === "")
            return;
        for (let i = 0; i < root.entries.length; i++) {
            if (root.entries[i].path === root.anchorPath) {
                list.currentIndex = i;
                //  Setting currentIndex scrolls to bring it into range, so
                //  the offset has to be put back afterwards.
                list.contentY = root.anchorY;
                return;
            }
        }
    }

    //  ---- reading -------------------------------------------------------

    Process {
        id: scanner

        command: [root.bin, "scan", "--json"]

        stdout: StdioCollector {
            id: scanOut

            onStreamFinished: {
                try {
                    const data = JSON.parse(scanOut.text);
                    root.entries = Array.isArray(data.entries) ? data.entries : [];
                } catch (e) {
                    root.entries = [];
                }
                Qt.callLater(root.restore);
            }
        }

        stderr: StdioCollector {
            id: scanErr

            onStreamFinished: {
                const t = String(scanErr.text).trim();
                if (t !== "")
                    root.message = t.split("\n").pop();
            }
        }

        onExited: code => {
            if (code === 127 || (code !== 0 && root.entries.length === 0))
                root.message = "mono-dots is not on your PATH";
        }
    }

    Process {
        id: reporter

        command: [root.bin, "status", "--json"]

        stdout: StdioCollector {
            id: statusOut

            onStreamFinished: {
                try {
                    root.state = JSON.parse(statusOut.text) ?? {};
                } catch (e) {
                    root.state = {};
                }
            }
        }
    }

    //  ---- acting --------------------------------------------------------

    //  One action at a time, so the output always belongs to the thing that
    //  was just asked for.
    Process {
        id: action

        stdout: StdioCollector {
            id: actionOut

            onStreamFinished: {
                const t = String(actionOut.text).trim();
                if (t !== "")
                    root.message = t.split("\n").pop();
            }
        }

        stderr: StdioCollector {
            id: actionErr

            onStreamFinished: {
                const t = String(actionErr.text).trim();
                if (t !== "")
                    root.message = t.split("\n")[0];
            }
        }

        onExited: code => {
            root.busy = false;
            if (code === 2)
                root.message = "blocked: that path looks like it holds real credentials";
            if (code === 0)
                //  The checkbox already moved, so there is nothing to
                //  re-read but the git summary.
                root.refreshStatus();
            else
                //  It refused. Go back to what is actually true.
                root.refresh();
            root.pump();
        }
    }

    //  Only one process at a time, so output always belongs to the thing
    //  just asked for - but a dropped keypress is worse than a queued one,
    //  so held presses line up rather than vanishing.
    property var queue: []

    function run(args): void {
        root.queue = root.queue.concat([args]);
        root.pump();
    }

    function pump(): void {
        if (root.busy || root.queue.length === 0)
            return;
        const next = root.queue[0];
        root.queue = root.queue.slice(1);
        root.busy = true;
        root.message = "";
        action.command = [root.bin].concat(next);
        action.running = true;
    }

    function toggleEntry(entry): void {
        if (!entry)
            return;
        const want = !entry.tracked;
        if (want) {
            //  --force only where the CLI has already told us it is risky:
            //  the content scan in `sync` still has to pass, so this cannot
            //  push a token on its own.
            const args = ["include", entry.path, "--no-sync"];
            if (String(entry.risk ?? "") !== "")
                args.push("--force");
            root.run(args);
        } else {
            root.run(["exclude", entry.path, "--no-sync"]);
        }
        //  Flip the box now and let the CLI confirm. If it refuses, onExited
        //  puts the truth back. Waiting for a process before the checkbox
        //  moves makes the whole panel feel broken.
        root.mark(entry.path, want);
    }

    function mark(path: string, tracked: bool): void {
        const out = root.entries.slice();
        for (let i = 0; i < out.length; i++) {
            if (out[i].path === path) {
                //  slice() is shallow, so the row has to be replaced rather
                //  than edited: QML does not watch inside an object it is
                //  already holding.
                out[i] = Object.assign({}, out[i], { "tracked": tracked });
                break;
            }
        }
        root.remember();
        root.entries = out;
        Qt.callLater(root.restore);
    }

    //  Health, rather than bookkeeping: whether a fresh clone of the repo
    //  would actually rebuild the desktop. Run on demand - it walks the
    //  tracked paths, so it is not something to do on every keypress.
    property int verifyProblems: -1

    Process {
        id: verifier

        command: [root.bin, "verify", "--json"]

        stdout: StdioCollector {
            id: verifyOut

            onStreamFinished: {
                try {
                    const d = JSON.parse(verifyOut.text);
                    root.verifyProblems = Number(d.problems?.length ?? 0);
                    root.message = root.verifyProblems === 0
                        ? "verify: a fresh clone would rebuild the desktop"
                        : "verify: " + String(d.problems[0]);
                } catch (e) {
                    root.verifyProblems = -1;
                    root.message = "verify failed to run";
                }
            }
        }
    }

    //  `gh auth login --web` prints a one-time code and waits for you to
    //  press Enter before it opens the browser, so it needs a terminal
    //  rather than a captured pipe.
    function connectGithub(): void {
        const term = (Config.dotsTerminal ?? []).slice();
        if (term.length === 0)
            return;
        //  A terminal closes the moment its command returns, which is no use
        //  when the command had something to say - the one-time code, a
        //  refused push, or "nothing is tracked yet". Hold it open.
        const inner = "'" + root.bin + "' remote --name '" + Config.dotsRepoName
            + "'; printf '\n[enter to close] '; read _";
        Quickshell.execDetached(term.concat(["sh", "-c", inner]));
        root.message = "finish the sign-in in the terminal, then press R";
    }

    //  ---- formatting ----------------------------------------------------

    function human(bytes): string {
        let n = Number(bytes ?? 0);
        if (n < 1024)
            return n + "B";
        const units = ["K", "M", "G"];
        for (let i = 0; i < units.length; i++) {
            n /= 1024;
            if (n < 1024 || i === units.length - 1)
                return (n >= 10 ? Math.round(n) : Math.round(n * 10) / 10) + units[i];
        }
        return Math.round(n) + "G";
    }

    readonly property int trackedCount: (root.state?.include ?? []).length
    readonly property int commitCount: Number(root.state?.commits ?? 0)

    readonly property string summary: {
        const s = root.state ?? {};
        if (root.trackedCount === 0)
            return "nothing tracked yet";
        const dirty = (s.dirty ?? []).length;
        const ahead = Number(s.ahead ?? 0);
        const parts = [root.trackedCount + " tracked"];
        parts.push(dirty === 0 ? "nothing changed" : dirty + " changed");
        if (ahead > 0)
            parts.push(ahead + " unpushed");
        if (root.commitCount === 0)
            parts.push("never committed");
        return parts.join("  ·  ");
    }

    readonly property string remoteLabel: {
        const url = String(root.state?.remote ?? "");
        if (url === "")
            return "no remote";
        //  https://github.com/nick/dotfiles.git -> nick/dotfiles
        return url.replace(/^.*github\.com[:/]/, "").replace(/\.git$/, "");
    }

    //  ---- window --------------------------------------------------------

    PanelWindow {
        id: win

        visible: root.isOpen

        WlrLayershell.namespace: "mono-dots"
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

        onVisibleChanged: {
            if (win.visible) {
                list.currentIndex = 0;
                list.contentY = 0;
                keys.forceActiveFocus();
            }
        }

        MouseArea {
            anchors.fill: parent

            onClicked: root.close()
        }

        Item {
            id: keys

            anchors.fill: parent
            focus: true

            Keys.onEscapePressed: root.close()
            Keys.onUpPressed: list.decrementCurrentIndex()
            Keys.onDownPressed: list.incrementCurrentIndex()
            Keys.onSpacePressed: root.toggleEntry(root.entries[list.currentIndex])
            Keys.onReturnPressed: root.toggleEntry(root.entries[list.currentIndex])

            Keys.onPressed: event => {
                if (event.key === Qt.Key_S) {
                    root.verifyProblems = -1;
                    root.run(["sync"]);
                    event.accepted = true;
                } else if (event.key === Qt.Key_G) {
                    root.connectGithub();
                    event.accepted = true;
                } else if (event.key === Qt.Key_R) {
                    root.refresh();
                    event.accepted = true;
                } else if (event.key === Qt.Key_V) {
                    root.message = "checking...";
                    verifier.running = true;
                    event.accepted = true;
                } else if (event.key === Qt.Key_P) {
                    //  Refresh the mirrored copies of /etc before syncing,
                    //  so a greeter edited with sudo reaches the repo.
                    root.run(["system", "pull"]);
                    event.accepted = true;
                } else if (event.key === Qt.Key_PageDown) {
                    list.currentIndex = Math.min(root.entries.length - 1, list.currentIndex + 8);
                    event.accepted = true;
                } else if (event.key === Qt.Key_PageUp) {
                    list.currentIndex = Math.max(0, list.currentIndex - 8);
                    event.accepted = true;
                }
            }

            Rectangle {
                id: panel

                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.round(parent.height * 0.12)
                width: Math.min(Config.dotsWidth, parent.width - 48)
                height: header.height + 1 + body.height + 1 + footer.height

                color: Theme.bg
                border.color: Theme.border
                border.width: 1

                MouseArea {
                    anchors.fill: parent
                }

                Item {
                    id: header

                    width: parent.width
                    height: 48

                    MonoText {
                        x: 14
                        y: 10
                        text: "dotfiles"
                        color: Theme.fgFaint
                    }

                    MonoText {
                        x: 14
                        y: 27
                        text: root.summary
                        color: Theme.fgDim
                        font.pixelSize: Config.fontSmall
                    }

                    MonoText {
                        anchors.right: parent.right
                        anchors.rightMargin: 14
                        y: 10
                        text: root.remoteLabel
                        color: root.state?.remote ? Theme.fg : Theme.fgFaint
                        font.pixelSize: Config.fontSmall
                    }

                    MonoText {
                        anchors.right: parent.right
                        anchors.rightMargin: 14
                        y: 27
                        text: {
                            if (root.busy)
                                return "working";
                            if (root.verifyProblems === 0)
                                return "reproducible";
                            if (root.verifyProblems > 0)
                                return root.verifyProblems + " problem"
                                    + (root.verifyProblems === 1 ? "" : "s");
                            return String(root.state?.branch ?? "");
                        }
                        color: root.verifyProblems > 0 ? Theme.fg : Theme.fgFaint
                        font.pixelSize: Config.fontSmall
                    }
                }

                Rectangle {
                    id: headerRule

                    anchors.top: header.bottom
                    width: parent.width
                    height: 1
                    color: Theme.border
                }

                Item {
                    id: body

                    anchors.top: headerRule.bottom
                    width: parent.width
                    height: root.entries.length === 0
                        ? 56
                        : Math.min(Config.dotsMaxHeight, list.contentHeight)
                    clip: true

                    MonoText {
                        anchors.centerIn: parent
                        visible: root.entries.length === 0
                        text: root.message !== "" ? root.message : "nothing in ~/.config"
                        color: Theme.fgFaint
                        font.pixelSize: Config.fontSmall
                    }

                    ListView {
                        id: list

                        anchors.fill: parent
                        model: root.entries
                        currentIndex: 0
                        keyNavigationEnabled: false
                        highlightMoveDuration: 0
                        boundsBehavior: Flickable.StopAtBounds
                        //  Keeps the selected row on screen when the arrow
                        //  keys walk past the edge of the view.
                        highlightRangeMode: ListView.ApplyRange
                        preferredHighlightBegin: Config.dotsRowHeight
                        preferredHighlightEnd: body.height - Config.dotsRowHeight

                        delegate: Rectangle {
                            id: row

                            required property var modelData
                            required property int index

                            width: list.width
                            height: Config.dotsRowHeight
                            color: row.index === list.currentIndex ? Theme.surface : "transparent"

                            readonly property bool risky: String(row.modelData?.risk ?? "") !== ""

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true

                                //  onPositionChanged, not onEntered: a row
                                //  rebuilt under a pointer that has not
                                //  moved counts as an "enter", which would
                                //  drag the keyboard cursor along with it.
                                onPositionChanged: list.currentIndex = row.index
                                onClicked: root.toggleEntry(row.modelData)
                            }

                            MonoText {
                                x: 14
                                anchors.verticalCenter: parent.verticalCenter
                                text: row.modelData?.tracked ? "[x]" : "[ ]"
                                color: row.modelData?.tracked ? Theme.fg : Theme.fgFaint
                                font.pixelSize: Config.fontSmall
                            }

                            MonoText {
                                x: 48
                                anchors.verticalCenter: parent.verticalCenter
                                width: 190
                                elide: Text.ElideRight
                                text: String(row.modelData?.name ?? "")
                                color: row.modelData?.tracked ? Theme.fg : Theme.fgDim
                                font.pixelSize: Config.fontSmall
                            }

                            MonoText {
                                x: 248
                                anchors.verticalCenter: parent.verticalCenter
                                horizontalAlignment: Text.AlignRight
                                width: 54
                                text: root.human(row.modelData?.bytes)
                                color: Theme.fgFaint
                                font.pixelSize: Config.fontSmall
                            }

                            MonoText {
                                x: 312
                                anchors.verticalCenter: parent.verticalCenter
                                horizontalAlignment: Text.AlignRight
                                width: 54
                                text: String(row.modelData?.files ?? 0)
                                color: Theme.fgFaint
                                font.pixelSize: Config.fontSmall
                            }

                            MonoText {
                                x: 378
                                anchors.right: parent.right
                                anchors.rightMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideRight
                                horizontalAlignment: Text.AlignRight
                                text: {
                                    if (row.risky)
                                        return "! credentials";
                                    if (row.modelData?.junk)
                                        return "regenerated";
                                    return "";
                                }
                                color: row.risky ? Theme.fg : Theme.fgFaint
                                font.pixelSize: Config.fontSmall
                            }
                        }
                    }
                }

                Rectangle {
                    id: footerRule

                    anchors.top: body.bottom
                    width: parent.width
                    height: 1
                    color: Theme.border
                }

                Item {
                    id: footer

                    anchors.top: footerRule.bottom
                    width: parent.width
                    height: 36

                    MonoText {
                        x: 14
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 28
                        elide: Text.ElideRight
                        text: {
                            if (root.message !== "" && root.entries.length > 0)
                                return root.message;
                            //  Whatever is missing, say that, not the legend.
                            if (root.trackedCount === 0)
                                return "SPACE to tick what you want, then S to commit and push";
                            if (root.commitCount === 0)
                                return "S to commit and push what you have ticked";
                            if (!root.state?.remote)
                                return "G to sign in to GitHub and create the repository";
                            return "SPACE track   S sync   V verify   P pull /etc   "
                                + "G github   R reload   ESC close";
                        }
                        color: root.message !== "" ? Theme.fgDim : Theme.fgFaint
                        font.pixelSize: Config.fontSmall
                    }
                }
            }
        }
    }
}
