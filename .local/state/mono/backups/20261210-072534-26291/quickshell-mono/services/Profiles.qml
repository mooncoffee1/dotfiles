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
    readonly property string label: !available ? "POWER PROFILES UNAVAILABLE" : current === PowerProfile.PowerSaver ? "POWER SAVER" : current === PowerProfile.Performance ? "PERFORMANCE" : "BALANCED"
    readonly property string shortLabel: !available ? "PWR?" : current === PowerProfile.PowerSaver ? "SAVE" : current === PowerProfile.Performance ? "PERF" : "BAL"

    function cycle(reverse: bool): void {
        if (!available) return;
        const modes = performanceAvailable ? [PowerProfile.PowerSaver, PowerProfile.Balanced, PowerProfile.Performance] : [PowerProfile.PowerSaver, PowerProfile.Balanced];
        const i = modes.indexOf(current);
        PowerProfiles.profile = modes[(i + (reverse ? modes.length - 1 : 1)) % modes.length];
    }
}
