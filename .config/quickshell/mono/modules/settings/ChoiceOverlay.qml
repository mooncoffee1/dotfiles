//  mono :: settings / a list to pick from
//
//  Covers the page rather than opening a window of its own: a second
//  toplevel would get its own entry in the bar and its own place in the
//  stack, for something that is one choice and then gone.
//
//  The dim is a rectangle inside the page, not a compositor dim - the
//  settings window is an ordinary window, so there is no layer rule to
//  hang dim_around on.

import QtQuick
import qs.config
import qs.components

Item {
    id: overlay

    property string title: ""

    //  [{ "label": …, "detail": …, "current": bool, "value": … }]
    property var items: []

    signal chosen(var value)

    visible: false
    z: 10

    function open(): void {
        overlay.visible = true;
        keys.forceActiveFocus();
    }

    function close(): void {
        overlay.visible = false;
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        opacity: 0.88

        MouseArea {
            anchors.fill: parent
            onClicked: overlay.close()
        }
    }

    Item {
        id: keys

        anchors.fill: parent
        focus: overlay.visible

        Keys.onEscapePressed: overlay.close()
    }

    Rectangle {
        id: card

        anchors.centerIn: parent
        width: Math.min(parent.width - 72, 460)
        implicitHeight: Math.min(parent.height - 72, inner.implicitHeight + 2)
        height: implicitHeight
        color: Theme.bg
        border.width: 1
        border.color: Theme.border

        Column {
            id: inner

            x: 1
            y: 1
            width: parent.width - 2
            spacing: 0

            Item {
                width: parent.width
                height: 40

                MonoText {
                    x: 16
                    anchors.verticalCenter: parent.verticalCenter
                    text: overlay.title
                    color: Theme.fgDim
                    font.letterSpacing: 1
                }

                MonoText {
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    text: "esc"
                    color: Theme.fgFaint
                    font.pixelSize: Config.fontSmall
                }
            }

            Rectangle { width: parent.width; height: 1; color: Theme.border }

            Repeater {
                model: overlay.items

                Rectangle {
                    id: option

                    required property var modelData

                    width: inner.width
                    height: 34
                    color: pick.containsMouse ? Theme.surface : "transparent"

                    MonoText {
                        id: tick

                        x: 16
                        anchors.verticalCenter: parent.verticalCenter
                        text: (option.modelData.current ?? false) ? ">" : " "
                        color: Theme.fg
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
                        color: (option.modelData.current ?? false) ? Theme.fg : Theme.fgDim
                    }

                    MonoText {
                        id: detail

                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        text: String(option.modelData.detail ?? "")
                        color: Theme.fgFaint
                        font.pixelSize: Config.fontSmall
                    }

                    MouseArea {
                        id: pick

                        anchors.fill: parent
                        hoverEnabled: true

                        onClicked: {
                            overlay.chosen(option.modelData.value);
                            overlay.close();
                        }
                    }
                }
            }
        }
    }
}
