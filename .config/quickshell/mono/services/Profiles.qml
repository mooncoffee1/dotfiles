pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

Singleton {
    id: root
    // Probe once at startup; no background polling. A missing backend is not
    // presented as a working Balanced mode. Restart shell after enabling it.
    property bool available: false
    Process {
        running: true
        command: ["sh", "-c", "busctl --system --timeout=3s get-property org.freedesktop.UPower.PowerProfiles /org/freedesktop/UPower/PowerProfiles org.freedesktop.UPower.PowerProfiles ActiveProfile >/dev/null 2>&1 || busctl --system --timeout=3s get-property net.hadess.PowerProfiles /net/hadess/PowerProfiles net.hadess.PowerProfiles ActiveProfile >/dev/null 2>&1"]
        onExited: (exitCode, exitStatus) => { root.available = exitCode === 0; }
    }
    readonly property int current: PowerProfiles.profile
    readonly property bool performanceAvailable: PowerProfiles.hasPerformanceProfile
    //  Take the value as an argument so a caller that already HAS the new
    //  profile can name it without depending on `label` having caught up.
    //  `label` and anything else bound to `current` are siblings, and QML
    //  does not order sibling re-evaluation - reading one from the other's
    //  change handler is how the OSD ended up a step behind.
    function labelFor(value: int): string {
        if (!available) return "POWER PROFILES UNAVAILABLE";
        if (value === PowerProfile.PowerSaver) return "POWER SAVER";
        if (value === PowerProfile.Performance) return "PERFORMANCE";
        return "BALANCED";
    }

    //  A three-slot gauge: how many of the three are filled is how much
    //  the machine is allowed to do. Deliberately not bracketed, so it
    //  cannot be mistaken for the notification item next to it.
    //
    //    /..  saver      //.  balanced      ///  performance
    //
    //  The full name is in the hover popup.
    function shortLabelFor(value: int): string {
        if (!available) return "...";
        if (value === PowerProfile.PowerSaver) return "/..";
        if (value === PowerProfile.Performance) return "///";
        return "//.";
    }

    //  So a bar item can highlight the loud profile without importing the
    //  UPower enum just for one comparison.
    readonly property bool isPerformance: root.current === PowerProfile.Performance
    readonly property bool isSaver: root.current === PowerProfile.PowerSaver

    readonly property string label: root.labelFor(root.current)
    readonly property string shortLabel: root.shortLabelFor(root.current)

    function cycle(reverse: bool): void {
        if (!available) return;
        const modes = performanceAvailable ? [PowerProfile.PowerSaver, PowerProfile.Balanced, PowerProfile.Performance] : [PowerProfile.PowerSaver, PowerProfile.Balanced];
        const i = modes.indexOf(current);
        PowerProfiles.profile = modes[(i + (reverse ? modes.length - 1 : 1)) % modes.length];
    }

    //  Set by name, so Config can express a profile as plain text.
    //  Accepts "power-saver", "balanced", "performance"; anything else, and
    //  performance on hardware without it, falls back to balanced.
    function setNamed(name: string): void {
        if (!available) return;
        if (name === "power-saver") {
            PowerProfiles.profile = PowerProfile.PowerSaver;
        } else if (name === "performance" && performanceAvailable) {
            PowerProfiles.profile = PowerProfile.Performance;
        } else {
            PowerProfiles.profile = PowerProfile.Balanced;
        }
    }
}
