//  mono :: settings / display

import QtQuick
import qs.config
import qs.components
import qs.services

PaneBody {
    id: pane

    //  Nothing in HyprOpts reads anything until this is true.
    Binding {
        target: HyprOpts
        property: "active"
        value: pane.visible
    }

    PaneHeader { text: "MONITOR" }

    ControlRow {
        label: HyprOpts.monName !== "" ? HyprOpts.monName : "display"
        detail: HyprOpts.monWidth > 0
            ? HyprOpts.monWidth + "x" + HyprOpts.monHeight
                + "  ·  scale " + HyprOpts.monScale
            : "reading..."
        enabled: false
    }

    SegmentRow {
        label: "Refresh rate"
        enabled: RefreshRate.rate > 0
        options: Config.refreshRates.map(v => ({ "text": v + " Hz", "value": v }))
        current: RefreshRate.rate

        //  mono-hz toggles between the two modes, so picking the one that
        //  is not current is the same thing as toggling.
        onPicked: value => {
            if (value !== RefreshRate.rate)
                RefreshRate.toggle();
        }
    }

    ControlRow {
        label: "Variable refresh rate"
        detail: HyprOpts.monVrr ? "on" : "off"
        enabled: false
    }

    PaneHeader { text: "BRIGHTNESS" }

    ControlSlider {
        label: "Screen"
        detail: Brightness.percent + "%"
        value: Brightness.percent / 100

        onMoved: v => Brightness.set(Math.round(v * 100))
    }

    PaneHeader { text: "NIGHT LIGHT" }

    ControlRow {
        label: "Night light"
        detail: NightLight.active ? "[ON]" : "[OFF]"
        selected: NightLight.active

        onClicked: NightLight.toggle()
    }

    ControlSlider {
        label: "Warmth"
        detail: NightLight.temperature + "K"
        //  1000K-6500K mapped onto the slider, warm at the right.
        value: 1 - (NightLight.temperature - 1000) / 5500
        enabled: NightLight.active

        onMoved: v => NightLight.setTemperature(Math.round(6500 - v * 5500))
    }

    PaneNote {
        text: "Resolution and scale are set in hypr/settings.lua. "
            + "Changing them here would be overwritten on the next reload."
    }
}
