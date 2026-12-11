//  mono :: picker
//
//  The launcher's look, reused for anything you pick from a list: clipboard
//  history, emoji, and whatever you add later. Type to filter, Enter to
//  take, Escape to close.
//
//  `entries` is an array of plain objects:
//      { glyph: "😀", label: "grinning face", detail: "emotion", value: ... }
//  `glyph` and `detail` are optional.

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config

PanelWindow {
    id: root

    property bool isOpen: false
    property string prompt: "search"
    property string emptyText: "nothing here"
    property var entries: []
    //  Width of the left column, when entries have a glyph.
    property int glyphWidth: 34
    property string layerNamespace: "mono-picker"

    signal accepted(var entry)
    signal cancelled

    visible: root.isOpen

    WlrLayershell.namespace: root.layerNamespace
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

    readonly property var results: {
        const q = root.query.trim().toLowerCase();
        const out = [];
        for (let i = 0; i < root.entries.length; i++) {
            const e = root.entries[i];
            if (!e)
                continue;
            if (q === "") {
                out.push(e);
                continue;
            }
            const hay = (String(e.label ?? "") + " " + String(e.detail ?? "")).toLowerCase();
            if (hay.indexOf(q) >= 0)
                out.push(e);
        }
        return out;
    }

    function move(delta: int): void {
        const count = root.results.length;
        if (count === 0)
            return;
        root.selected = ((root.selected + delta) % count + count) % count;
        list.positionViewAtIndex(root.selected, ListView.Contain);
    }

    function accept(): void {
        const entry = root.results[root.selected];
        if (!entry)
            return;
        root.accepted(entry);
    }

    onVisibleChanged: {
        input.text = "";
        root.query = "";
        root.selected = 0;
        if (root.visible)
            input.forceActiveFocus();
    }

    MouseArea {
        anchors.fill: parent

        onClicked: root.cancelled()
    }

    Rectangle {
        id: panel

        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * 0.18)
        width: Config.pickerWidth
        height: header.height + (listBox.visible ? listBox.height + 1 : 0) + (empty.visible ? empty.height + 1 : 0)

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
                text: root.prompt
                color: Theme.fgFaint
            }

            TextInput {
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

                cursorDelegate: Rectangle {
                    width: 2
                    color: Theme.fg

                    SequentialAnimation on opacity {
                        loops: Animation.Infinite
                        running: input.activeFocus

                        NumberAnimation {
                            to: 0
                            duration: 500
                            easing.type: Easing.OutQuad
                        }
                        NumberAnimation {
                            to: 1
                            duration: 500
                            easing.type: Easing.InQuad
                        }
                    }
                }

                onTextChanged: {
                    root.query = input.text;
                    root.selected = 0;
                }

                Keys.onEscapePressed: root.cancelled()
                Keys.onReturnPressed: root.accept()
                Keys.onEnterPressed: root.accept()
                Keys.onDownPressed: root.move(1)
                Keys.onUpPressed: root.move(-1)
                Keys.onTabPressed: root.move(1)
                Keys.onBacktabPressed: root.move(-1)
            }

            MonoText {
                id: countLabel

                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                text: String(root.results.length)
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }

        Rectangle {
            anchors.top: header.bottom
            width: parent.width
            height: 1
            color: Theme.border
            visible: listBox.visible || empty.visible
        }

        Item {
            id: empty

            anchors.top: header.bottom
            anchors.topMargin: 1
            width: parent.width
            height: 56
            visible: root.results.length === 0

            MonoText {
                anchors.centerIn: parent
                text: root.emptyText
                color: Theme.fgFaint
                font.pixelSize: Config.fontSmall
            }
        }

        Item {
            id: listBox

            anchors.top: header.bottom
            anchors.topMargin: 1
            width: parent.width
            height: Math.min(Config.pickerMaxHeight, list.contentHeight)
            visible: root.results.length > 0
            clip: true

            ListView {
                id: list

                anchors.fill: parent
                model: root.results
                currentIndex: root.selected
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 0

                delegate: Rectangle {
                    id: row

                    required property var modelData
                    required property int index

                    width: list.width
                    height: Config.pickerRowHeight
                    color: row.index === root.selected ? Theme.fg : "transparent"

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true

                        onEntered: root.selected = row.index
                        onClicked: {
                            root.selected = row.index;
                            root.accept();
                        }
                    }

                    MonoText {
                        id: glyph

                        x: 14
                        anchors.verticalCenter: parent.verticalCenter
                        width: visible ? root.glyphWidth : 0
                        text: row.modelData?.glyph ?? ""
                        color: row.index === root.selected ? Theme.bg : Theme.fg
                        font.pixelSize: Config.fontSize + 4
                        visible: (row.modelData?.glyph ?? "") !== ""
                    }

                    MonoText {
                        id: rowLabel

                        anchors.left: glyph.visible ? glyph.right : parent.left
                        anchors.leftMargin: glyph.visible ? 8 : 14
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, row.width - (glyph.visible ? root.glyphWidth + 40 : 40) - detail.width)
                        text: row.modelData?.label ?? ""
                        color: row.index === root.selected ? Theme.bg : Theme.fg
                        elide: Text.ElideRight
                    }

                    MonoText {
                        id: detail

                        anchors.right: parent.right
                        anchors.rightMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData?.detail ?? ""
                        color: row.index === root.selected ? Theme.bg : Theme.fgFaint
                        font.pixelSize: Config.fontSmall
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}
