//  mono :: control centre / sound
//
//  What pavucontrol was for, in the same card as the other two: pick the
//  output, pick the input, and set each application's volume on its own.
//
//  Every node is handed to the tracker and only then classified.
//  Filtering on media.class to decide what to track is the wrong way
//  round - properties are empty until a node is bound, so the filter
//  matches nothing, so nothing gets tracked, so the properties stay
//  empty and the application list is permanently blank.
//
//  The tracker is bound to the card being open, so nothing is held while
//  the card is closed.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.config
import qs.components

Item {
    id: panel

    property bool shown: false

    property string filter: ""
    property int index: 0

    property string note: ""

    visible: panel.shown
    z: 10

    readonly property var allNodes: Pipewire.nodes?.values ?? []

    PwObjectTracker {
        objects: panel.shown ? panel.allNodes : []
    }

    function classOf(n): string {
        return String(n?.properties?.["media.class"] ?? "");
    }

    function nodesOf(wanted: string): var {
        const out = [];
        for (let i = 0; i < panel.allNodes.length; i++) {
            if (panel.classOf(panel.allNodes[i]) === wanted)
                out.push(panel.allNodes[i]);
        }
        return out;
    }

    //  Four HDMI outputs on a laptop with nothing in the port are four
    //  ways to mute yourself by accident. PipeWire lists them anyway -
    //  the card is there, the port just has nothing in it - so the ones
    //  whose active port reports "not available" are left out.
    property var unavailable: ({})

    function usable(n): bool {
        return panel.unavailable[panel.nameOf(n)] !== true;
    }

    readonly property var sinks: panel.shown
        ? panel.nodesOf("Audio/Sink").filter(n => panel.usable(n)) : []
    readonly property var sources: panel.shown
        ? panel.nodesOf("Audio/Source").filter(n => panel.usable(n)) : []
    readonly property var playback: panel.shown ? panel.nodesOf("Stream/Output/Audio") : []
    readonly property var capture: panel.shown ? panel.nodesOf("Stream/Input/Audio") : []

    function deviceName(n): string {
        const d = String(n?.description ?? "").trim();
        if (d !== "")
            return d;
        const nick = String(n?.nickname ?? "").trim();
        return nick !== "" ? nick : String(n?.name ?? "unknown");
    }

    //  An application names itself three different ways depending on what
    //  wrote the stream. Take the first that is actually there.
    function streamName(n): string {
        const p = n?.properties ?? ({});
        const app = String(p["application.name"] ?? "").trim();
        if (app !== "")
            return app;
        const binary = String(p["application.process.binary"] ?? "").trim();
        if (binary !== "")
            return binary;
        const d = String(n?.description ?? "").trim();
        return d !== "" ? d : String(n?.name ?? "stream");
    }

    function streamDetail(n): string {
        return String(n?.properties?.["media.name"] ?? "").trim();
    }

    function setVolume(n, v: real): void {
        if (n?.audio)
            n.audio.volume = Math.max(0, Math.min(1, v));
    }

    function toggleMute(n): void {
        if (n?.audio)
            n.audio.muted = !n.audio.muted;
    }

    //  Loud is worth a colour: past 100% PipeWire is amplifying, which is
    //  where clipping comes from.
    function volumeColour(v: real, muted: bool): color {
        if (!Config.meterColorCoded)
            return Theme.fg;
        if (muted)
            return Theme.fgFaint;
        if (v > 0.99)
            return Theme.urgent;
        return Theme.fg;
    }

    function matches(text: string): bool {
        const needle = panel.filter.toLowerCase().trim();
        return needle === "" || text.toLowerCase().indexOf(needle) >= 0;
    }

    //  One flat list with its headings in it, because a ListView wants a
    //  model rather than four of them stacked.
    readonly property var entries: {
        if (!panel.shown)
            return [];
        const out = [];
        const section = (label, nodes, build) => {
            const rows = [];
            for (let i = 0; i < nodes.length; i++) {
                const row = build(nodes[i]);
                if (panel.matches(row.label))
                    rows.push(row);
            }
            if (rows.length === 0)
                return;
            out.push({ "kind": "head", "label": label, "node": null, "which": "", "key": "" });
            for (const row of rows)
                out.push(row);
        };

        section("output", panel.sinks, n => ({
            "kind": "device", "label": panel.deviceName(n), "node": n,
            "which": "output", "key": panel.nameOf(n)
        }));
        section("input", panel.sources, n => ({
            "kind": "device", "label": panel.deviceName(n), "node": n,
            "which": "input", "key": panel.nameOf(n)
        }));
        section("playing", panel.playback, n => ({
            "kind": "stream", "label": panel.streamName(n), "node": n,
            "which": "output", "key": ""
        }));
        section("recording", panel.capture, n => ({
            "kind": "stream", "label": panel.streamName(n), "node": n,
            "which": "input", "key": ""
        }));
        return out;
    }

    function heightOf(kind: string): int {
        return kind === "head" ? 26 : 50;
    }

    readonly property int listHeight: {
        let total = 0;
        for (let i = 0; i < panel.entries.length; i++)
            total += panel.heightOf(String(panel.entries[i].kind));
        return Math.max(32, total);
    }

    function firstOf(which: string): int {
        for (let i = 0; i < panel.entries.length; i++) {
            if (panel.entries[i].kind !== "head" && panel.entries[i].which === which)
                return i;
        }
        return 0;
    }

    function open(section: string): void {
        panel.filter = "";
        panel.shown = true;
        ports.running = true;
        //  The list is built from properties that only populate once the
        //  tracker has bound, so the jump waits a beat for it.
        settle.section = section;
        settle.restart();
    }

    function close(): void {
        panel.shown = false;
    }

    onFilterChanged: panel.index = 0

    Timer {
        id: settle

        property string section: "output"

        interval: 120

        onTriggered: panel.index = panel.firstOf(settle.section)
    }

    function move(delta: int): void {
        const n = panel.entries.length;
        if (n === 0)
            return;
        let i = panel.index;
        for (let step = 0; step < n; step++) {
            i = (i + delta + n) % n;
            if (panel.entries[i].kind !== "head") {
                panel.index = i;
                return;
            }
        }
    }

    function take(): void {
        const e = panel.entries[panel.index];
        if (!e || e.kind === "head")
            return;
        if (e.kind === "device")
            panel.makeDefault(e);
        else
            panel.toggleMute(e.node);
    }

    //  Setting the default only decides where the NEXT stream goes.
    //  Everything already playing stays where it was, which is why the
    //  music carried on out of the old device and the switch looked like
    //  it had done nothing. So whatever is playing is moved as well.
    function makeDefault(e): void {
        if (!e || !e.node)
            return;
        const name = panel.nameOf(e.node);
        if (name === "") {
            panel.note = "that device has no name to switch to";
            clearNote.restart();
            return;
        }

        //  Keeps Quickshell's own idea of the default in step, and
        //  marks the row at once so the panel answers the click rather
        //  than sitting there until pipewire comes round.
        if (e.which === "output") {
            Pipewire.preferredDefaultAudioSink = e.node;
            panel.pickedSink = name;
        } else {
            Pipewire.preferredDefaultAudioSource = e.node;
            panel.pickedSource = name;
        }

        const id = Number(e.node?.id);
        switcher.command = ["sh", "-c", panel.script, "sh",
            e.which === "output" ? "sink" : "source",
            name,
            Number.isFinite(id) && id > 0 ? String(id) : ""];
        switcher.running = true;
    }

    //  Which ports are actually plugged in. Read once when the card
    //  opens: a port appears or disappears when a cable moves, not while
    //  you are looking at the list.
    readonly property string portScript:
        "{ pactl list sinks 2>/dev/null; pactl list sources 2>/dev/null; } | awk '"
        + "/^(Sink|Source) #/ { name = \"\"; inports = 0; next } "
        + "/^[ \t]+Name:[ \t]/ { name = $2; next } "
        + "/^[ \t]+Ports:/ { inports = 1; next } "
        + "/^[ \t]+Active Port:[ \t]/ { "
        + "key = name \"\t\" $3; "
        + "if ((key in avail) && avail[key] == \"no\") print name; "
        + "inports = 0; next } "
        + "inports && /:/ { p = $1; sub(/:$/, \"\", p); "
        + "avail[name \"\t\" p] = (index($0, \"not available\") ? \"no\" : \"yes\") }"
        + "'"

    Process {
        id: ports

        command: ["sh", "-c", panel.portScript]

        stdout: StdioCollector {
            id: portsOut

            onStreamFinished: {
                const out = ({});
                const lines = String(portsOut.text).split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const name = lines[i].trim();
                    if (name !== "")
                        out[name] = true;
                }
                panel.unavailable = out;
            }
        }
    }

    Timer {
        id: clearNote

        interval: 2500

        onTriggered: panel.note = ""
    }

    //  Run through sh so a missing tool is an exit code and a sentence
    //  rather than a process that never starts and a card that says
    //  nothing. $1 is sink or source, $2 the device name, $3 its node id
    //  for the wpctl fallback, which can only set the default.
    readonly property string script:
        "if command -v pactl >/dev/null 2>&1; then "
        + "pactl \"set-default-$1\" \"$2\" || exit $?; "
        + "n=0; "
        + "if [ \"$1\" = sink ]; then "
        + "for i in $(pactl list short sink-inputs | cut -f1); do "
        + "pactl move-sink-input \"$i\" \"$2\" >/dev/null 2>&1 && n=$((n+1)); done; "
        + "else "
        + "for i in $(pactl list short source-outputs | cut -f1); do "
        + "pactl move-source-output \"$i\" \"$2\" >/dev/null 2>&1 && n=$((n+1)); done; "
        + "fi; "
        + "echo \"moved=$n\"; exit 0; fi; "
        + "if [ -n \"$3\" ] && command -v wpctl >/dev/null 2>&1; then exec wpctl set-default \"$3\"; fi; "
        + "echo 'neither pactl nor wpctl is installed' >&2; exit 127"

    Process {
        id: switcher

        stdout: StdioCollector {
            id: switchOut
        }

        stderr: StdioCollector {
            id: switchErr
        }

        onExited: code => {
            const why = String(switchErr.text).trim();
            if (code !== 0) {
                //  It did not take, so stop claiming it did.
                panel.pickedSink = "";
                panel.pickedSource = "";
                panel.note = why !== "" ? why : "could not switch (exit " + code + ")";
            } else {
                //  Saying how many streams moved is the difference between
                //  "it worked" and "it says it worked".
                const m = String(switchOut.text).match(/moved=(\d+)/);
                const n = m ? Number(m[1]) : 0;
                panel.note = n > 0
                    ? "switched, " + n + (n === 1 ? " stream moved" : " streams moved")
                    : "switched - nothing was playing";
            }
            clearNote.restart();
        }
    }

    //  By name, not by identity: the default comes back as a different
    //  wrapper around the same node, so comparing the objects says "not
    //  this one" about the device you are actually listening to.
    function nameOf(n): string {
        return String(n?.name ?? "").trim();
    }

    //  Read as properties rather than inside the function below. A
    //  binding that reaches Pipewire through a call is at the mercy of
    //  dependency capture; these two are plainly dependencies, so every
    //  row re-evaluates the moment the default moves.
    readonly property string liveSink: panel.nameOf(Pipewire.defaultAudioSink)
    readonly property string liveSource: panel.nameOf(Pipewire.defaultAudioSource)

    //  What was just clicked, shown straight away rather than waiting
    //  for pipewire to agree. Cleared when it does agree, or when the
    //  switch turns out to have failed.
    property string pickedSink: ""
    property string pickedSource: ""

    onLiveSinkChanged: {
        if (panel.liveSink !== "" && panel.liveSink === panel.pickedSink)
            panel.pickedSink = "";
    }

    onLiveSourceChanged: {
        if (panel.liveSource !== "" && panel.liveSource === panel.pickedSource)
            panel.pickedSource = "";
    }


    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        opacity: 0.9

        MouseArea {
            anchors.fill: parent
            onClicked: panel.close()
        }
    }

    Rectangle {
        id: card

        anchors.centerIn: parent
        width: Math.min(parent.width - 32, 520)
        height: Math.min(parent.height - 48, 44 + 1 + 40 + 1 + panel.listHeight + 2)
        color: Theme.bg
        border.width: 1
        border.color: Theme.border

        Item {
            id: head

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 1
            height: 42

            MonoText {
                x: 15
                anchors.verticalCenter: parent.verticalCenter
                text: "sound"
                color: Theme.fgDim
                font.letterSpacing: 1
            }

            MonoText {
                anchors.right: parent.right
                anchors.rightMargin: 15
                anchors.verticalCenter: parent.verticalCenter
                text: panel.note !== "" ? panel.note
                    : panel.playback.length + panel.capture.length + " streaming"
                color: panel.note !== "" ? Theme.fgDim : Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }

        Rectangle {
            id: headLine

            anchors.top: head.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 1
            anchors.rightMargin: 1
            height: 1
            color: Theme.border
        }

        Item {
            id: searchRow

            anchors.top: headLine.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 1
            anchors.rightMargin: 1
            height: 38

            MonoText {
                id: caret

                x: 15
                anchors.verticalCenter: parent.verticalCenter
                text: ">"
                color: Theme.fgFaint
                font.family: Config.fontMono
                font.letterSpacing: 0
            }

            TextInput {
                id: field

                anchors.left: caret.right
                anchors.leftMargin: 10
                anchors.right: parent.right
                anchors.rightMargin: 15
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.fg
                font.family: Config.fontFamily
                font.pixelSize: Config.fontSize
                selectByMouse: true
                clip: true

                onTextChanged: panel.filter = field.text

                Keys.onEscapePressed: panel.close()
                Keys.onUpPressed: panel.move(-1)
                Keys.onDownPressed: panel.move(1)
                Keys.onReturnPressed: panel.take()
                Keys.onEnterPressed: panel.take()

                Connections {
                    target: panel

                    function onShownChanged() {
                        if (panel.shown) {
                            field.text = "";
                            field.forceActiveFocus();
                        }
                    }
                }

                MonoText {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "type to narrow  ·  click a bar to set it  ·  right-click mutes"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                    visible: field.text === ""
                }
            }
        }

        Rectangle {
            id: searchLine

            anchors.top: searchRow.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 1
            anchors.rightMargin: 1
            height: 1
            color: Theme.border
        }

        ListView {
            id: list

            anchors.top: searchLine.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 1
            clip: true
            model: panel.entries
            currentIndex: panel.index
            highlightMoveDuration: 0
            boundsBehavior: Flickable.StopAtBounds

            onCurrentIndexChanged: list.positionViewAtIndex(list.currentIndex, ListView.Contain)

            delegate: Item {
                id: row

                required property var modelData
                required property int index

                readonly property string kind: String(row.modelData.kind ?? "")
                readonly property var node: row.modelData.node
                readonly property bool muted: row.node?.audio?.muted ?? false
                readonly property real level: row.node?.audio?.volume ?? 0
                readonly property string key: String(row.modelData.key ?? "")
                readonly property bool here: row.kind === "device" && row.key !== ""
                    && row.key === (row.modelData.which === "output"
                        ? (panel.pickedSink !== "" ? panel.pickedSink : panel.liveSink)
                        : (panel.pickedSource !== "" ? panel.pickedSource : panel.liveSource))

                width: list.width
                height: panel.heightOf(row.kind)

                Rectangle {
                    anchors.fill: parent
                    visible: row.kind !== "head"
                    color: row.index === panel.index || touch.containsMouse
                        ? Theme.surface : "transparent"
                }

                //  ---- a heading ------------------------------------
                MonoText {
                    anchors.left: parent.left
                    anchors.leftMargin: 15
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 4
                    visible: row.kind === "head"
                    text: String(row.modelData.label ?? "")
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                    font.letterSpacing: 2
                }

                //  ---- a device: pick it, and set its level ----------
                Column {
                    anchors.left: parent.left
                    anchors.leftMargin: 15
                    anchors.right: parent.right
                    anchors.rightMargin: 15
                    anchors.verticalCenter: parent.verticalCenter
                    visible: row.kind === "device"
                    spacing: 3

                    Item {
                        width: parent.width
                        height: devName.implicitHeight

                        MonoText {
                            id: devName

                            anchors.left: parent.left
                            anchors.right: devUse.visible ? devUse.left : parent.right
                            anchors.rightMargin: 10
                            elide: Text.ElideRight
                            text: String(row.modelData.label ?? "")
                            color: row.here ? Theme.fg : Theme.fgDim
                        }

                        MonoText {
                            id: devUse

                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            visible: row.here
                            text: "in use"
                            color: Theme.good
                            font.pixelSize: Config.fontSmall
                        }

                        //  Only this line selects the device. The bar
                        //  below has its own clicks and must keep them.
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                panel.index = row.index;
                                panel.makeDefault(row.modelData);
                            }
                        }
                    }

                    VolumeControl {
                        width: parent.width
                        value: row.level
                        label: row.muted ? "mute" : Math.round(row.level * 100) + "%"
                        fill: panel.volumeColour(row.level, row.muted)

                        onAdjusted: v => panel.setVolume(row.node, v)
                        onToggled: panel.toggleMute(row.node)
                    }
                }

                //  ---- a stream with its own level -------------------
                Column {
                    anchors.left: parent.left
                    anchors.leftMargin: 15
                    anchors.right: parent.right
                    anchors.rightMargin: 15
                    anchors.verticalCenter: parent.verticalCenter
                    visible: row.kind === "stream"
                    spacing: 3

                    Item {
                        width: parent.width
                        height: title.implicitHeight

                        MonoText {
                            id: title

                            width: parent.width * 0.55
                            elide: Text.ElideRight
                            text: String(row.modelData.label ?? "")
                            color: row.muted ? Theme.fgFaint : Theme.fg
                        }

                        MonoText {
                            anchors.right: parent.right
                            width: parent.width * 0.42
                            horizontalAlignment: Text.AlignRight
                            elide: Text.ElideRight
                            text: panel.streamDetail(row.node)
                            color: Theme.fgFaint
                            font.pixelSize: Config.fontSmall
                        }
                    }

                    VolumeControl {
                        width: parent.width
                        value: row.level
                        label: row.muted ? "mute" : Math.round(row.level * 100) + "%"
                        fill: panel.volumeColour(row.level, row.muted)

                        onAdjusted: v => panel.setVolume(row.node, v)
                        onToggled: panel.toggleMute(row.node)
                    }
                }

                //  Hover only. Every row now has something inside it
                //  that wants clicks of its own - a bar, a name - and a
                //  MouseArea drawn over the top would take them all.
                MouseArea {
                    id: touch

                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.NoButton
                }
            }
        }

        MonoText {
            anchors.centerIn: list
            text: "nothing here yet"
            color: Theme.fgFaint
            font.pixelSize: Config.fontSmall
            visible: panel.entries.length === 0
        }
    }
}
