pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Mono owns only the process it launches. No polling and no startup daemon.
Singleton {
    id: root
    property int temperature: 4500
    property bool requested: false
    property bool stopping: false
    readonly property bool active: requested && sunset.running

    function toggle(): void {
        if (root.stopping) return;
        if (sunset.running) {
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
        command: ["hyprctl", "hyprsunset", "identity"]
        stderr: SplitParser { onRead: line => console.warn(line) }
        onExited: (code, status) => {
            root.requested = false;
            root.stopping = false;
            sunset.running = false;
        }
    }

    Process {
        id: sunset
        stderr: SplitParser { onRead: line => console.warn(line) }
        onExited: (code, status) => {
            if (root.requested && code !== 0)
                console.warn("Mono night light exited: " + code);
            root.requested = false;
        }
    }
}
