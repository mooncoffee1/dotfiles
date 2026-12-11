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

    readonly property bool locked: lock.locked

    //  Shared across every screen's lock surface.
    property string password: ""
    property string errorText: ""
    property bool busy: false

    function activate(): void {
        if (!lock.locked) {
            root.password = "";
            root.errorText = "";
            lock.locked = true;
        }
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
                lock.locked = false;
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
