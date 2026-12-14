// mono :: on-demand hyprpicker frontend. No idle timers or scanning.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.components
import "../../components/Navigation.js" as Nav

Scope {
    id: root
    property bool isOpen: false
    property bool picking: false
    property int generation: 0
    property int selected: 0
    property string hex: ""
    property string error: ""
    property string captured: ""
    readonly property bool resultVisible: root.isOpen && !root.picking
    readonly property var formats: {
        if (!/^#[0-9A-F]{6}$/.test(root.hex)) return [];
        const r = parseInt(root.hex.slice(1,3),16);
        const g = parseInt(root.hex.slice(3,5),16);
        const b = parseInt(root.hex.slice(5,7),16);
        const c = Qt.rgba(r/255,g/255,b/255,1);
        const hue = Math.max(0,Math.round(c.hslHue*360)) % 360;
        const sat = Math.round(c.hslSaturation*100);
        const light = Math.round(c.hslLightness*100);
        return [{name:"hex",value:root.hex}, {name:"rgb",value:`rgb(${r}, ${g}, ${b})`},
            {name:"hsl",value:`hsl(${hue}, ${sat}%, ${light}%)`}];
    }
    function close(): void {
        root.generation++;
        root.isOpen = false;
        root.picking = false;
        delay.stop();
        if (pick.running) pick.running = false;
    }
    function start(): void {
        if (pick.running || copyProc.running) return;
        root.generation++;
        root.isOpen = true;
        root.picking = true;
        root.error = "";
        root.hex = "";
        root.captured = "";
        root.selected = 0;
        delay.restart();
    }
    function move(delta: int): void {
        if (root.formats.length) root.selected = ((root.selected + delta) % root.formats.length + root.formats.length) % root.formats.length;
    }
    function copy(): void {
        if (!root.formats.length || copyProc.running) return;
        copyProc.command = ["wl-copy", "--type", "text/plain", "--", root.formats[root.selected].value];
        copyProc.running = true;
    }
    Timer {
        id: delay
        interval: 240
        repeat: false
        onTriggered: if (root.isOpen && root.picking) pick.running = true
    }
    Process {
        id: pick
        // Long option is portable across the hyprpicker flag changes.
        // exec keeps cancellation scoped to this one child; never pkill.
        command: ["sh", "-c", "command -v hyprpicker >/dev/null 2>&1 || exit 127; exec hyprpicker --no-fancy --format=hex"]
        stdout: StdioCollector {
            onStreamFinished: root.captured = text.trim()
        }
        onExited: code => {
            const token = root.generation;
            Qt.callLater(() => {
                if (token !== root.generation || !root.isOpen || !root.picking) return;
                if (code === 0 && /^#[0-9a-fA-F]{6}$/.test(root.captured)) {
                    root.hex = root.captured.toUpperCase();
                    root.picking = false;
                } else if (code === 127) {
                    root.error = "[!] hyprpicker not installed";
                    root.picking = false;
                } else root.close(); // Escape / cancelled / no valid colour.
            });
        }
    }
    Process {
        id: copyProc
        onExited: code => {
            if (!root.resultVisible) return;
            if (code === 0) root.close();
            else root.error = "[!] clipboard copy failed";
        }
    }
    PanelWindow {
        id: win
        visible: root.resultVisible
        WlrLayershell.namespace: "mono-colorpicker"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        onVisibleChanged: if (visible) keys.forceActiveFocus()
        MouseArea { anchors.fill: parent; onClicked: root.close() }
        Item {
            id: keys
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: root.close()
            Keys.onUpPressed: root.move(-1)
            Keys.onDownPressed: root.move(1)
            Keys.onTabPressed: root.move(1)
            Keys.onBacktabPressed: root.move(-1)
            Keys.onReturnPressed: event => { if (!event.isAutoRepeat) root.copy(); event.accepted = true; }
            Keys.onEnterPressed: event => { if (!event.isAutoRepeat) root.copy(); event.accepted = true; }
            Keys.onPressed: event => {
                if (event.key === Qt.Key_R && !event.isAutoRepeat) { root.start(); event.accepted = true; }
                else Nav.handle(event, delta => root.move(delta), null, () => root.selected = 0,
                    () => root.selected = Math.max(0,root.formats.length-1), null);
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.round(parent.height * 0.18)
                width: Math.min(420, parent.width - 32)
                height: content.implicitHeight + 2
                color: Theme.bg
                border.width: 1
                border.color: Theme.border
                MouseArea { anchors.fill: parent }
                Column {
                    id: content
                    x: 1; y: 1
                    width: parent.width-2
                    MonoHeader { width: content.width; title: "color picker"; detail: root.hex; backVisible: false }
                    MonoDivider { width: content.width }
                    Item {
                        width: content.width; height: 88
                        visible: root.formats.length > 0
                        Rectangle {
                            x: Config.rowInset; anchors.verticalCenter: parent.verticalCenter
                            width: 64; height: 64; color: root.hex || Theme.bg
                            border.width: 1; border.color: Theme.border
                        }
                        MonoText {
                            x: Config.rowInset + 80; anchors.verticalCenter: parent.verticalCenter
                            text: root.hex; font.family: Config.fontMono; font.pixelSize: 20; font.letterSpacing: 0
                        }
                        Action {
                            anchors.right: parent.right; anchors.rightMargin: Config.rowInset
                            anchors.verticalCenter: parent.verticalCenter
                            label: "pick again"; onActivated: root.start()
                        }
                    }
                    MonoDivider { width: content.width; visible: root.formats.length > 0 }
                    Repeater {
                        model: root.resultVisible ? root.formats : []
                        MonoListRow {
                            id: row
                            required property int index
                            required property var modelData
                            width: content.width; terminal: true
                            selected: index === root.selected
                            hovered: mouse.containsMouse
                            MonoText { x: row.contentInset; anchors.verticalCenter: parent.verticalCenter; text: row.modelData.name; color: row.ink }
                            MonoText {
                                anchors.right: parent.right; anchors.rightMargin: Config.rowInset
                                anchors.verticalCenter: parent.verticalCenter
                                text: row.modelData.value; color: row.ink; font.family: Config.fontMono; font.letterSpacing: 0
                            }
                            MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: { root.selected = row.index; root.copy(); } }
                        }
                    }
                    MonoText {
                        width: content.width; height: 36; horizontalAlignment: Text.AlignHCenter
                        visible: root.error !== ""; text: root.error; color: Theme.fg
                    }
                    MonoFooter { width: content.width; hints: "enter: copy   r: pick again   esc: close" }
                }
            }
        }
    }
}
