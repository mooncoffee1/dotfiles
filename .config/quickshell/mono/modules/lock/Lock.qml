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

    //  True while the face is sliding out, before the session is
    //  actually released.
    property bool leaving: false

    //  Deliberately two timers, not one. The session is released by
    //  whichever fires first and setting it twice is harmless - but a
    //  single timer that somehow never fires would leave you looking at
    //  a locked screen that has already accepted your password, with no
    //  way back. The backstop costs nothing and removes that.
    function finish(): void {
        root.leaving = true;
        release.restart();
        backstop.restart();
    }

    Timer {
        id: release

        interval: Config.lockSlideMs + 20

        onTriggered: {
            lock.locked = false;
            root.leaving = false;
        }
    }

    Timer {
        id: backstop

        interval: 1500

        onTriggered: {
            lock.locked = false;
            root.leaving = false;
        }
    }

    function activate(): void {
        if (lock.locked)
            return;
        console.warn("session lock: requested");
        root.password = "";
        root.errorText = "";
        root.leaving = false;
        lock.locked = true;
        ghostWatchdog.restart();
    }

    function submit(): void {
        if (root.busy || root.password === "")
            return;
        root.errorText = "";
        root.busy = true;
        if (!pam.start()) {
            root.busy = false;
            root.errorText = "Could not start authentication";
        }
    }

    PamContext {
        id: pam

        config: Config.pamConfig

        onPamMessage: {
            if (pam.responseRequired)
                pam.respond(root.password);
            else if (pam.messageIsError)
                root.errorText = pam.message;
        }

        onCompleted: result => {
            root.busy = false;
            root.password = "";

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
            root.errorText = "Authentication unavailable";
        }
    }

    //  hypridle owns automatic lock and DPMS.
    WlSessionLock {
        id: lock

        WlSessionLockSurface {
            color: Theme.bg

            LockFace {
                anchors.fill: parent
                controller: root
            }
        }
    }
}
