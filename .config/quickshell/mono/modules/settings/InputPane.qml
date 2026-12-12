//  mono :: settings / input
//
//  Written straight to the running compositor with `hyprctl keyword`, so
//  changes take effect immediately - and are lost on the next Hyprland
//  config reload, which the note at the bottom says out loud.

import QtQuick
import qs.config
import qs.components
import qs.services

PaneBody {
    id: pane

    Binding {
        target: HyprOpts
        property: "active"
        value: pane.visible
    }

    PaneHeader { text: "TOUCHPAD" }

    ControlRow {
        label: "Natural scrolling"
        detail: HyprOpts.boolOf("input:touchpad:natural_scroll") ? "[ON]" : "[OFF]"
        selected: HyprOpts.boolOf("input:touchpad:natural_scroll")

        onClicked: HyprOpts.setOption("input:touchpad:natural_scroll",
            HyprOpts.boolOf("input:touchpad:natural_scroll") ? "false" : "true")
    }

    ControlRow {
        label: "Tap to click"
        detail: HyprOpts.boolOf("input:touchpad:tap-to-click") ? "[ON]" : "[OFF]"
        selected: HyprOpts.boolOf("input:touchpad:tap-to-click")

        onClicked: HyprOpts.setOption("input:touchpad:tap-to-click",
            HyprOpts.boolOf("input:touchpad:tap-to-click") ? "false" : "true")
    }

    ControlRow {
        label: "Disable while typing"
        detail: HyprOpts.boolOf("input:touchpad:disable_while_typing") ? "[ON]" : "[OFF]"
        selected: HyprOpts.boolOf("input:touchpad:disable_while_typing")

        onClicked: HyprOpts.setOption("input:touchpad:disable_while_typing",
            HyprOpts.boolOf("input:touchpad:disable_while_typing") ? "false" : "true")
    }

    PaneHeader { text: "POINTER" }

    SegmentRow {
        label: "Acceleration"
        options: [{ "text": "adaptive", "value": "adaptive" },
                  { "text": "flat", "value": "flat" }]
        current: String(HyprOpts.values["input:accel_profile"] ?? "adaptive")

        onPicked: value => HyprOpts.setOption("input:accel_profile", value)
    }

    PaneHeader { text: "KEYBOARD" }

    SegmentRow {
        label: "Repeat delay"
        options: [{ "text": "200", "value": 200 }, { "text": "300", "value": 300 },
                  { "text": "400", "value": 400 }, { "text": "600", "value": 600 }]
        current: HyprOpts.intOf("input:repeat_delay", 600)

        onPicked: value => HyprOpts.setOption("input:repeat_delay", value)
    }

    SegmentRow {
        label: "Repeat rate"
        options: [{ "text": "25", "value": 25 }, { "text": "40", "value": 40 },
                  { "text": "50", "value": 50 }]
        current: HyprOpts.intOf("input:repeat_rate", 25)

        onPicked: value => HyprOpts.setOption("input:repeat_rate", value)
    }

    PaneNote {
        text: "These are written to the running compositor. They last until "
            + "Hyprland reloads its config - put anything you want kept into "
            + "hypr/mono/input.lua."
    }
}
