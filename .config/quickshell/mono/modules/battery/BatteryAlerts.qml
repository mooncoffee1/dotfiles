//  mono :: battery alerts
//
//  Escalating warnings as the battery drains, with the actions that go with
//  them. Thresholds and what each one does live in Config.batteryAlertLevels.
//
//  Three rules it follows, which is most of why this file exists:
//
//    - It only fires while actually discharging. Passing 30% on the way UP
//      is good news and says nothing.
//    - Each level fires once per discharge run. Plugging in rearms them all,
//      so unplug-plug-unplug warns again from the top.
//    - At any moment only the LOWEST crossed level fires. Booting at 9%
//      gives you the critical warning, not three notifications at once.

import QtQuick
import Quickshell
import qs.config
import qs.services

Scope {
    id: root

    //  Lowest threshold already announced during this discharge run.
    //  101 means "nothing announced yet", since no level can be above 100.
    property int lastAnnounced: 101

    //  Nothing fires for the first few seconds: reading the battery level
    //  for the first time at startup is not the same as crossing it.
    property bool armed: false

    readonly property bool discharging: Battery.available && !Battery.charging && Battery.onBattery

    Timer {
        interval: 8000
        running: true
        onTriggered: root.armed = true
    }

    Connections {
        target: Battery

        function onPercentChanged() { root.evaluate(); }
        function onChargingChanged() { root.evaluate(); }
        function onOnBatteryChanged() { root.evaluate(); }
    }

    function evaluate(): void {
        if (!Config.batteryAlerts)
            return;

        if (!root.discharging) {
            //  On AC: rearm everything for the next time you unplug.
            root.lastAnnounced = 101;
            return;
        }

        if (!root.armed)
            return;

        const levels = root.sortedLevels;
        const pct = Battery.percent;

        //  Ascending, so the first match is the most severe level reached.
        for (let i = 0; i < levels.length; i++) {
            const level = levels[i];
            const at = Number(level.at);
            if (pct <= at && root.lastAnnounced > at) {
                root.lastAnnounced = at;
                root.fire(level);
                return;
            }
        }
    }

    readonly property var sortedLevels: {
        const out = (Config.batteryAlertLevels ?? []).slice();
        out.sort((a, b) => Number(a.at) - Number(b.at));
        return out;
    }

    function fire(level): void {
        const pct = Battery.percent;
        const left = String(Battery.remaining ?? "").trim();

        //  The headline is where the battery actually is. A level's label is
        //  how bad that is, and the threshold it tripped goes in the body -
        //  a title reading "Battery at 30%" while the body said 26% was just
        //  telling you two different numbers.
        const title = String(level.label ?? "Battery") + " " + pct + "%";

        const parts = ["below " + Number(level.at) + "%"];
        if (left !== "")
            parts.push(left + " remaining");

        Quickshell.execDetached([
            "notify-send",
            "-a", "mono",
            "-u", String(level.urgency ?? "normal"),
            title,
            parts.join("  ·  ")
        ]);

        //  0 means leave the brightness alone.
        const brightness = Number(level.brightness ?? 0);
        if (brightness > 0 && Brightness.available)
            Brightness.set(brightness);

        //  Empty means leave the power profile alone.
        const profile = String(level.profile ?? "");
        if (profile !== "" && Profiles.available)
            Profiles.setNamed(profile);

        //  Played WITHOUT media.role=event on purpose: Do Not Disturb mutes
        //  alert sounds, and a critical battery warning is the one sound
        //  that should still get through.
        if (level.sound === true && Config.batteryAlertSound !== "")
            Quickshell.execDetached(["paplay", Config.batteryAlertSound]);
    }
}
