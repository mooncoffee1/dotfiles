//  mono :: text cursor
//
//  An underscore sitting just below the text line rather than a vertical bar through
//  the line. Every TextInput in the shell uses this as its cursorDelegate,
//  so the caret is one shape in one place: change Config.cursorWidth or
//  cursorThickness and every input follows.
//
//  TextInput positions the delegate and gives it the line height. Only the
//  width is ours; the bar sits below the line with a one-pixel gap.
//  MonoInput reserves bottom padding to keep it inside the clipped field.
//
//  Qt instantiates the delegate once and then leaves it alone: it does NOT
//  hide it when the field loses focus, and with a custom delegate the
//  built-in blink timer is switched off. So the caret has to follow focus
//  itself, or it sits there pulsing in a field nobody is typing into.
//
//  Usage:
//      TextInput {
//          id: field
//          cursorDelegate: TextCursor { active: field.activeFocus }
//      }

import QtQuick
import qs.config

Item {
    id: root

    property color color: Theme.fg
    //  Shown and blinking only while the field actually has focus. Falls
    //  back to the owning item's focus so the shape is right even if a
    //  caller forgets to pass it.
    property bool active: root.parent?.activeFocus ?? true
    property bool blink: Config.cursorBlink

    width: Config.cursorWidth
    visible: root.active

    //  Back to full brightness the moment focus returns, so a caret that
    //  was stopped mid-fade does not reappear half transparent.
    onActiveChanged: if (root.active)
        bar.opacity = 1;

    Rectangle {
        id: bar

        anchors.top: parent.bottom
        anchors.topMargin: Config.cursorOffset
        width: parent.width
        height: Config.cursorThickness
        color: root.color

        //  Static when blinking is off: the caret still shows you where you
        //  are, it just does not move.
        SequentialAnimation on opacity {
            running: root.blink && root.active && root.visible
            loops: Animation.Infinite

            NumberAnimation {
                to: 0
                duration: Config.cursorBlinkMs
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                to: 1
                duration: Config.cursorBlinkMs
                easing.type: Easing.InQuad
            }
        }
    }
}
