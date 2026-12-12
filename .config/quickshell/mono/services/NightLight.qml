pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Mono owns the process it launches, and adopts one a previous shell left.
Singleton {
    id: root
    property int temperature: 4500
    property bool requested: false
    property bool stopping: false

    //  An hyprsunset started by an earlier shell outlives the shell that
    //  started it, so after a restart the screen can already be warm while
    //  this service believes night light is off. Refusing to start a second
    //  instance then left the toggle doing nothing at all, with the only
    //  explanation on stderr - which is the bug this property fixes. What
    //  matters is whether the screen is warm, not who made it warm.
    property bool adopted: false

    readonly property bool active: (root.requested && sunset.running) || root.adopted

    //  Asked once per shell start, so the indicator is right immediately
    //  rather than after one toggle has already failed.
    Process {
        id: probe

        running: true
        command: ["sh", "-c", "pgrep -x -u \"$(id -u)\" hyprsunset >/dev/null"]

        onExited: code => {
            if (code === 0) {
                root.adopted = true;
                console.warn("night light: adopted an hyprsunset left running");
            }
        }
    }

    //  A running hyprsunset keeps whatever temperature it was started with,
    //  so storing a new value is not enough - the live one has to be told.
    //  Debounced, because dragging a slider would otherwise launch an
    //  hyprctl per pixel.
    function setTemperature(kelvin: int): void {
        root.temperature = Math.max(1000, Math.min(6500, Math.round(kelvin)));
        if (root.active)
            applyTemp.restart();
    }

    Timer {
        id: applyTemp

        interval: 120

        onTriggered: if (root.active)
            Quickshell.execDetached(["hyprctl", "hyprsunset", "temperature",
                String(root.temperature)])
    }

    function toggle(): void {
        if (root.stopping) return;
        if (root.active) {
            root.stopping = true;
            reset.running = true;
            return;
        }
        root.requested = true;
        sunset.command = ["sh", "-c", "if pgrep -x -u \"$(id -u)\" hyprsunset >/dev/null; then echo 'Mono night light: another hyprsunset instance is running' >&2; exit 1; fi; exec hyprsunset --temperature \"$1\"", "mono-night-light", String(root.temperature)];
        sunset.running = true;
    }

    Process {
        id: reset
        command: ["sh", "-c", "hyprctl hyprsunset identity; pkill -x -u \"$(id -u)\" hyprsunset || true"]
        stderr: SplitParser { onRead: line => console.warn(line) }
        onExited: (code, status) => {
            root.requested = false;
            root.stopping = false;
            root.adopted = false;
            sunset.running = false;
        }
    }

    Process {
        id: sunset
        stderr: SplitParser { onRead: line => console.warn(line) }
        onExited: (code, status) => {
            //  Non-zero here while we were starting means the guard refused
            //  because an instance already exists - so adopt it rather than
            //  leave the toggle inert. Not while stopping: the pkill above
            //  kills this very process, and that exit is not a refusal.
            if (root.requested && !root.stopping && code !== 0) {
                root.adopted = true;
                console.warn("night light: hyprsunset already running, adopted it");
            }
            root.requested = false;
        }
    }
}
