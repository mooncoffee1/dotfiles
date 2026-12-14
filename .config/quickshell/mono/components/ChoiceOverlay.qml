//  mono :: a list to pick from
//
//  Covers whatever it is placed over rather than opening a window of
//  its own: it is one choice and then gone.
//
//  Type to narrow, up and down to move, enter to take it, escape to
//  leave. The field holds focus the whole time, which is also what stops
//  the panel's own up/down from changing page underneath you.

import QtQuick
import qs.config
import "Navigation.js" as Nav

Item {
    id: overlay

    property string title: ""
    property bool searchable: true

    //  [{ "label": …, "detail": …, "current": bool, "value": … }]
    property var items: []

    property string filter: ""
    property int index: 0

    signal chosen(var value)

    visible: false
    z: 10

    readonly property var shown: {
        const needle = overlay.filter.toLowerCase().trim();
        if (needle === "")
            return overlay.items;
        const out = [];
        for (let i = 0; i < overlay.items.length; i++) {
            const item = overlay.items[i];
            const hay = (String(item.label ?? "") + " " + String(item.detail ?? "")).toLowerCase();
            if (hay.indexOf(needle) >= 0)
                out.push(item);
        }
        return out;
    }

    function open(): void {
        overlay.filter = "";
        //  Start on whatever is already in use, so enter on an untouched
        //  list changes nothing.
        overlay.index = 0;
        for (let i = 0; i < overlay.items.length; i++) {
            if (overlay.items[i].current === true) {
                overlay.index = i;
                break;
            }
        }
        overlay.visible = true;
        if (overlay.searchable) search.forceActiveFocus();
        else choiceKeys.forceActiveFocus();
    }

    function close(): void {
        overlay.visible = false;
    }

    function move(delta: int): void {
        const n = overlay.shown.length;
        if (n === 0)
            return;
        overlay.index = ((overlay.index + delta) % n + n) % n;
    }

    function take(): void {
        const list = overlay.shown;
        if (overlay.index < 0 || overlay.index >= list.length)
            return;
        overlay.chosen(list[overlay.index].value);
        overlay.close();
    }

    onFilterChanged: overlay.index = 0

    // Fixed menus don't need a search field to hold keyboard focus.
    Item {
        id: choiceKeys
        visible: !overlay.searchable
        Keys.onEscapePressed: overlay.close()
        Keys.onUpPressed: overlay.move(-1)
        Keys.onDownPressed: overlay.move(1)
        Keys.onReturnPressed: overlay.take()
        Keys.onEnterPressed: overlay.take()
        Keys.onPressed: event => Nav.handle(event, delta => overlay.move(delta), null, () => overlay.index = 0, () => overlay.index = Math.max(0, overlay.shown.length - 1), null)
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        opacity: 1

        MouseArea {
            anchors.fill: parent
            onClicked: overlay.close()
        }
    }

    Rectangle {
        id: card

        anchors.fill: parent
        anchors.margins: 12
        color: Theme.bg
        border.width: 1
        border.color: Theme.border

        MonoHeader {
            id: head
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 1
            title: overlay.title
            detail: String(overlay.shown.length)
            onBack: overlay.close()
        }

        MonoDivider {
            id: headLine

            anchors.top: head.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 1
            anchors.rightMargin: 1
            height: 1
            color: Theme.border
        }

        //  ---- search --------------------------------------------------
        Item {
            id: searchRow

            anchors.top: headLine.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 1
            anchors.rightMargin: 1
            height: overlay.searchable ? 40 : 0
            opacity: overlay.searchable ? 1 : 0
            clip: true

            MonoText {
                id: caret

                x: 15
                anchors.verticalCenter: parent.verticalCenter
                text: ">"
                color: Theme.fgFaint
                font.family: Config.fontMono
                font.letterSpacing: 0
            }

            MonoInput {
                id: search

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

                readOnly: !overlay.searchable
                onTextChanged: overlay.filter = search.text

                Keys.onEscapePressed: overlay.close()
                Keys.onUpPressed: overlay.move(-1)
                Keys.onDownPressed: overlay.move(1)
                Keys.onReturnPressed: overlay.take()
                Keys.onEnterPressed: overlay.take()
                Keys.onPressed: event => Nav.handle(event, delta => overlay.move(delta), () => search.clear(), () => overlay.index = 0, () => overlay.index = Math.max(0, overlay.shown.length - 1), () => search.forceActiveFocus())

                Connections {
                    target: overlay

                    function onVisibleChanged() {
                        if (overlay.visible) {
                            search.text = "";
                            if (overlay.searchable) search.forceActiveFocus();
                        }
                    }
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
            height: overlay.searchable ? 1 : 0
            color: Theme.border
        }

        //  ---- the list ------------------------------------------------
        ListView {
            id: list

            anchors.top: searchLine.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: keyFooter.top
            anchors.margins: 1
            clip: true
            model: overlay.shown
            currentIndex: overlay.index
            highlightMoveDuration: 0
            boundsBehavior: Flickable.StopAtBounds

            //  Keeps the selection on screen when you walk past the end
            //  of what is visible.
            onCurrentIndexChanged: list.positionViewAtIndex(list.currentIndex, ListView.Contain)

            delegate: MonoListRow {
                id: option

                required property var modelData
                required property int index

                width: list.width
                height: Config.launcherRowHeight
                selected: option.index === overlay.index
                terminal: true
                hovered: pick.containsMouse

                MonoText {
                    id: tick

                    x: option.contentInset
                    anchors.verticalCenter: parent.verticalCenter
                    text: (option.modelData.current ?? false) ? Config.markOn : Config.markOff
                    color: option.ink
                    font.family: Config.fontMono
                    font.letterSpacing: 0
                }

                MonoText {
                    anchors.left: tick.right
                    anchors.leftMargin: 10
                    anchors.right: detail.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: String(option.modelData.label ?? "")
                    color: option.ink
                }

                MonoText {
                    id: detail

                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: String(option.modelData.detail ?? "")
                    color: option.detailInk
                    font.pixelSize: Config.fontSmall
                }

                MouseArea {
                    id: pick

                    anchors.fill: parent
                    hoverEnabled: true

                    onClicked: {
                        overlay.index = option.index;
                        overlay.take();
                    }
                }
            }
        }

        MonoFooter {
            id: keyFooter
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 1
            hints: "enter: set   esc: back"
        }

        MonoText {
            anchors.centerIn: list
            text: "nothing matches"
            color: Theme.fgFaint
            font.pixelSize: Config.fontSmall
            visible: overlay.shown.length === 0
        }
    }
}
