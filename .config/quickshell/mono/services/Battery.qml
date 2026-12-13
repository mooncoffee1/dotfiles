pragma Singleton

//  mono :: battery
//
//  UPower's display device, which is the laptop battery on a single-battery
//  machine. `percentage` is reported as a 0-1 ratio, but this guards against
//  a 0-100 value too so the bar can't show "8700%".

import Quickshell
import Quickshell.Services.UPower

Singleton {
    id: root

    readonly property var device: UPower.displayDevice

    readonly property bool available: (root.device?.isPresent ?? false) && (root.device?.isLaptopBattery ?? false)
    readonly property bool onBattery: UPower.onBattery

    readonly property real ratio: {
        const raw = root.device?.percentage ?? 0;
        return raw > 1.0001 ? raw / 100 : raw;
    }
    readonly property int percent: Math.round(root.ratio * 100)

    readonly property int state: root.device?.state ?? UPowerDeviceState.Unknown
    readonly property bool charging: root.state === UPowerDeviceState.Charging || root.state === UPowerDeviceState.PendingCharge
    readonly property bool full: root.state === UPowerDeviceState.FullyCharged
    readonly property bool low: root.available && !root.charging && root.percent <= 15
    readonly property bool critical: root.available && !root.charging && root.percent <= 5

    //  Watts in or out. Negative while discharging on most hardware.
    readonly property real changeRate: root.device?.changeRate ?? 0
    readonly property real timeToEmpty: root.device?.timeToEmpty ?? 0
    readonly property real timeToFull: root.device?.timeToFull ?? 0

    readonly property bool healthSupported: root.device?.healthSupported ?? false
    readonly property real health: root.device?.healthPercentage ?? 0

    //  "charging", "discharging", "fully charged", ...
    readonly property string stateText: UPowerDeviceState.toString(root.state).toLowerCase()

    //  "2h 15m" for whichever direction applies, or "" if unknown.
    readonly property string remaining: {
        const secs = root.charging ? root.timeToFull : root.timeToEmpty;
        if (!secs || secs <= 0)
            return "";
        const h = Math.floor(secs / 3600);
        const m = Math.floor((secs % 3600) / 60);
        return h > 0 ? `${h}h ${m}m` : `${m}m`;
    }
}
