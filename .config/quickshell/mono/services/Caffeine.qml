//  mono :: keep awake
//
//  A flag the bar's IdleInhibitor watches. Holding it set stops the
//  screen blanking and the session suspending.
//
//  A hold is either open-ended or has a deadline. The deadline is a
//  wall-clock stamp rather than a countdown, so a suspend-and-resume or
//  a clock correction cannot leave the machine awake for ever: whatever
//  happened in between, the next check compares against the real time.

pragma Singleton
import Quickshell
import QtQml

Singleton {
    id: root

    property bool active: false

    //  Milliseconds since the epoch. Zero means the hold has no end.
    property double until: 0
    property double now: 0

    readonly property int minutesLeft: root.active && root.until > 0
        ? Math.max(0, Math.ceil((root.until - root.now) / 60000))
        : 0

    function hold(): void {
        root.until = 0;
        root.active = true;
    }

    function holdFor(minutes: int): void {
        root.now = Date.now();
        root.until = root.now + minutes * 60000;
        root.active = true;
    }

    function release(): void {
        root.until = 0;
        root.active = false;
    }

    function toggle(): void {
        if (root.active)
            root.release();
        else
            root.hold();
    }

    //  Anything that clears the flag directly - the lock, the power
    //  menu - should not leave a deadline behind for the next hold to
    //  inherit.
    onActiveChanged: {
        if (!root.active)
            root.until = 0;
    }

    //  Runs only while a deadline is set. An open-ended hold costs
    //  nothing, and twenty seconds is close enough for a reading that
    //  counts in minutes.
    Timer {
        running: root.active && root.until > 0
        interval: 20000
        repeat: true

        onTriggered: {
            root.now = Date.now();
            if (root.now >= root.until)
                root.release();
        }
    }
}
