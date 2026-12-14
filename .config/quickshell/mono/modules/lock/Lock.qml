//  mono :: lockscreen
//
//  Real ext-session-lock: the compositor keeps the screen covered even if
//  this process dies, so a crash cannot expose the session.
//
//  Locked from Hyprland with:  qs -c mono ipc call lock lock
//  Automatic locking, if desired, is managed by hypridle.

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import qs.config

Scope {
    id: root

    //  Two different things, and the difference is the whole bug below.
    //  `locked` is what we asked for. `secure` is what the compositor has
    //  confirmed: every screen actually covered. Anything deciding whether
    //  the session is protected must read `secure`.
    readonly property bool locked: lock.locked
    readonly property bool secure: lock.secure

    onLockedChanged: console.warn("session lock: locked =", root.locked)
    onSecureChanged: {
        console.warn("session lock: secure =", root.secure);
        if (root.secure)
            ghostWatchdog.stop();
    }

    //  "Only one WlSessionLock may be locked at a time. Attempting to
    //  enable a lock while another lock is enabled will do nothing."
    //
    //  Nothing - but the property still reads true. After a resume, where
    //  loginctl lock-session can fire again before the previous lock has
    //  finished tearing down, that left `locked` true with no surface on
    //  screen and no way to clear it: it only drops on a PAM success, and
    //  there was nothing to type into. Every overlay stayed refused and
    //  the session could never lock again, because activate() returns
    //  early while locked is true.
    //
    //  Ten seconds is far longer than a real confirmation takes - the
    //  compositor sends it as soon as the surfaces commit - so this can
    //  only ever fire on a request that did not take.
    Timer {
        id: ghostWatchdog

        interval: 10000

        onTriggered: {
            if (lock.locked && !lock.secure) {
                console.warn("session lock: never became secure, clearing a ghost lock");
                lock.locked = false;
            }
        }
    }

    //  Shared across every screen's lock surface.
    property string password: ""
    property string errorText: ""
    property bool busy: false

    //  On the way out. The face slides off before the session is actually
    //  released, because releasing it first means the surface is gone
    //  mid-animation and you see nothing at all.
    property bool leaving: false

    //  PAM's modules load and its first prompt arrives on start(), and on
    //  a cold stack that is most of the wait after you press enter. The
    //  first keystroke opens the transaction instead, so by the time a
    //  password has been typed the stack is loaded and sitting at the
    //  prompt, and enter only has to answer it.
    property bool primed: false
    property bool waiting: false

    onPasswordChanged: {
        if (root.password !== "")
            root.prime();
    }

    function prime(): void {
        if (root.primed || root.busy)
            return;
        root.primed = pam.start();
    }

    function activate(): void {
        if (lock.locked)
            return;
        console.warn("session lock: requested");
        root.password = "";
        root.errorText = "";
        root.leaving = false;
        root.primed = false;
        root.waiting = false;
        lock.locked = true;
        ghostWatchdog.restart();
    }

    function finish(): void {
        if (root.leaving)
            return;
        root.leaving = true;
        release.restart();
        backstop.restart();
    }

    Timer {
        id: release

        interval: Config.lockSlideMs + 20

        onTriggered: lock.locked = false
    }

    //  If anything interrupts that - a suspend part way through the
    //  animation - the session still has to come back. A lock you cannot
    //  get out of is the worst thing this file could do.
    Timer {
        id: backstop

        interval: 1500

        onTriggered: lock.locked = false
    }

    function submit(): void {
        if (root.busy || root.password === "")
            return;
        root.errorText = "";
        root.busy = true;

        //  Already sitting at the prompt: answer it.
        if (root.waiting) {
            root.waiting = false;
            pam.respond(root.password);
            return;
        }

        //  Started but the prompt has not arrived yet. onPamMessage
        //  answers it the moment it does, because busy is set now.
        if (root.primed)
            return;

        root.primed = pam.start();
        if (!root.primed) {
            root.busy = false;
            root.errorText = "Could not start authentication";
        }
    }

    PamContext {
        id: pam

        config: Config.pamConfig

        onPamMessage: {
            if (pam.responseRequired) {
                //  Before enter, the prompt waits. After it, answer at once.
                if (root.busy)
                    pam.respond(root.password);
                else
                    root.waiting = true;
            } else if (pam.messageIsError) {
                root.errorText = pam.message;
            }
        }

        onCompleted: result => {
            root.busy = false;
            root.password = "";
            root.primed = false;
            root.waiting = false;

            if (result === PamResult.Success) {
                root.errorText = "";
                root.finish();
                return;
            }

            if (result === PamResult.MaxTries)
                root.errorText = "Too many attempts";
            else if (result === PamResult.Failed)
                root.errorText = "Incorrect password";
            else
                root.errorText = "Authentication error";
        }

        onError: err => {
            root.busy = false;
            root.primed = false;
            root.waiting = false;
            root.errorText = "Authentication unavailable";
        }
    }

    //  hypridle owns automatic lock and DPMS.
    WlSessionLock {
        id: lock

        WlSessionLockSurface {
            id: surface

            color: Theme.bg

            //  The cover is opaque from the first frame and stays that
            //  way. Animating the thing that hides your desktop means
            //  your desktop is visible while it animates, which is not a
            //  trade a lockscreen gets to make - so only the face moves.
            property bool settled: false

            LockFace {
                anchors.fill: parent
                controller: root

                opacity: surface.settled && !root.leaving ? 1 : 0

                transform: Translate {
                    y: surface.settled && !root.leaving ? 0
                        : root.leaving ? Config.lockSlide : -Config.lockSlide

                    Behavior on y {
                        NumberAnimation {
                            duration: Config.lockSlideMs
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: Config.lockSlideMs
                    }
                }
            }

            //  One frame late, so the first value drawn is the one off
            //  its mark rather than the animation being over before
            //  anything reaches the screen.
            Timer {
                interval: 16
                running: true

                onTriggered: surface.settled = true
            }
        }
    }
}
