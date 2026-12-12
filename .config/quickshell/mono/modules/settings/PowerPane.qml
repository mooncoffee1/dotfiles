//  mono :: settings / power

import QtQuick
import qs.config
import qs.components
import qs.services

PaneBody {
    id: pane

    Binding {
        target: PowerExtra
        property: "active"
        value: pane.visible
    }

    PaneHeader { text: "BATTERY" }

    ControlRow {
        label: Battery.percent + "%"
        detail: {
            const state = Battery.stateText.charAt(0).toUpperCase()
                + Battery.stateText.slice(1);
            if (Battery.remaining === "")
                return state;
            return state + " / " + Battery.remaining
                + (Battery.charging ? " until full" : " left");
        }
        enabled: false
    }

    ControlRow {
        label: "Consumption"
        detail: Math.abs(PowerExtra.powerW > 0 ? PowerExtra.powerW
            : Battery.changeRate).toFixed(1) + " W"
        enabled: false
    }

    ControlRow {
        label: "Battery health"
        detail: PowerExtra.healthPercent > 0
            ? PowerExtra.healthPercent.toFixed(1) + "%  of "
                + PowerExtra.energyDesignWh.toFixed(1) + " Wh"
            : "unknown"
        enabled: false
    }

    ControlRow {
        label: "Cycle count"
        detail: PowerExtra.cycleCount >= 0 ? String(PowerExtra.cycleCount) : "unknown"
        enabled: false
    }

    PaneHeader { text: "POWER PROFILE" }

    SegmentRow {
        label: Profiles.available ? "Profile" : "no PowerProfiles daemon"
        enabled: Profiles.available
        options: Profiles.performanceAvailable
            ? [{ "text": "SAV", "value": "power-saver" },
               { "text": "BAL", "value": "balanced" },
               { "text": "PER", "value": "performance" }]
            : [{ "text": "SAV", "value": "power-saver" },
               { "text": "BAL", "value": "balanced" }]
        current: Profiles.isSaver ? "power-saver"
            : (Profiles.isPerformance ? "performance" : "balanced")

        onPicked: value => Profiles.setNamed(value)
    }

    PaneHeader { text: "IDLE" }

    ControlRow {
        label: "Stay awake"
        detail: Caffeine.active ? "[ON]" : "[OFF]"
        selected: Caffeine.active

        onClicked: Caffeine.toggle()
    }

    PaneNote {
        text: "Charging stops at the limit set by the mono-charge-limit "
            + "systemd unit, which is applied at boot and after every resume. "
            + "Edit the unit to change it."
    }
}
