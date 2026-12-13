// Mono graphical Polkit agent. Authentication is delegated to Quickshell's
// native Polkit/PAM backend; no password is sent through IPC or shell commands.
import QtQuick
import QtQml
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Polkit
import qs.config
import qs.components

Scope {
    id: root
    property bool sessionLocked: false
    readonly property var flow: agent.flow
    readonly property bool showDialog: agent.isActive && flow !== null && !flow.isCompleted && !sessionLocked
    readonly property bool responseRequired: showDialog && flow.isResponseRequired

    //  Each new prompt starts untrusted again: a second prompt in the same
    //  dialog is a fresh race with focus, not a continuation.
    onResponseRequiredChanged: if (!root.responseRequired) root.everFocused = false
    property bool submitting: false
    property string failure: ""

    //  True once the field has actually held keyboard focus. Until then
    //  anything in it was typed while focus was elsewhere, so it is a
    //  fragment of a password rather than a password.
    property bool everFocused: false

    PolkitAgent {
        id: agent
        path: "/org/mono/PolkitAgent"
    }

    IpcHandler {
        target: "monoPolkit"
        function registered(): bool { return agent.isRegistered; }
    }

    function restorePromptFocus(): void {
        if (!win.visible || !root.showDialog)
            return;
        //  The password field lives inside a FocusScope and carries
        //  focus: true, so once the scope is focused the field is the
        //  item that actually receives keys. Asking the field directly
        //  also pulls the scope in, which is what we want the moment the
        //  prompt appears.
        if (root.responseRequired && response.enabled && field.visible) {
            if (!response.activeFocus)
                response.forceActiveFocus();
        } else if (!keys.activeFocus) {
            keys.forceActiveFocus();
        }
    }
    function clearAndFocus(): void {
        response.clear();
        root.restorePromptFocus();
    }

    // Focus recovery, not focus policy: this only runs while a prompt is
    // on screen and the field does not have focus, so in the normal case
    // it stops after the first tick and never wakes the shell again.
    // Never clears typed text and never submits.
    Timer {
        interval: 400
        repeat: true
        running: win.visible && root.showDialog && root.responseRequired
                 && !root.submitting && !response.activeFocus
        onTriggered: root.restorePromptFocus()
    }
    function cancel(): void {
        root.everFocused = false;
        response.clear();
        if (flow && !flow.isCompleted && !flow.isCancelled)
            flow.cancelAuthenticationRequest();
    }
    function submit(): void {
        if (!root.responseRequired || root.submitting || !flow)
            return;

        //  Never send a response the field did not fully receive.
        //
        //  This is what burned three real attempts against the account:
        //  the dialog takes keyboard focus a moment after it appears, so
        //  a password typed straight away loses its first characters.
        //  What is left is not empty - the old guard only caught empty -
        //  it is a short, wrong password, and PAM counts it as a genuine
        //  failure. Three of those and pam_faillock locks every service
        //  on the machine, which looks exactly like the system having
        //  forgotten your password.
        //
        //  So the field discards anything typed before it had focus (see
        //  onActiveFocusChanged), and submitting is refused until it has.
        if (!root.everFocused) {
            root.failure = "Not ready yet - type it again.";
            root.clearAndFocus();
            return;
        }

        //  Never send an empty response to PAM.
        //
        //  An empty submission is not an attempt that failed - it is Enter
        //  pressed before anything was typed, or the field not having had
        //  focus so the keystrokes went somewhere else entirely. Passing it
        //  on records a real authentication failure against the account,
        //  under pam_unix(polkit-1:auth), for something that was never
        //  tried. Enough of those and it looks like the system has stopped
        //  recognising your password.
        if (response.text.length === 0) {
            root.failure = "Type your password first.";
            root.clearAndFocus();
            return;
        }

        root.submitting = true;
        const value = response.text;
        response.clear();
        root.failure = "";
        flow.submit(value);
    }
    function nextIdentity(): void {
        if (!flow || root.submitting || flow.identities.length < 2)
            return;
        const identities = flow.identities;
        let index = 0;
        for (let i = 0; i < identities.length; ++i) {
            if (identities[i] === flow.selectedIdentity) { index = i; break; }
        }
        response.clear();
        root.failure = "";
        flow.selectedIdentity = identities[(index + 1) % identities.length];
        root.clearAndFocus();
    }
    onFlowChanged: {
        root.submitting = false;
        root.failure = "";
        response.clear();
        if (root.sessionLocked && flow) {
            // Do not cancel reentrantly during agent request construction.
            Qt.callLater(function() { if (root.sessionLocked) root.cancel(); });
        } else {
            Qt.callLater(root.restorePromptFocus);
        }
    }
    onSessionLockedChanged: {
        if (sessionLocked) {
            response.clear();
            Qt.callLater(function() { if (root.sessionLocked) root.cancel(); });
        }
    }
    Connections {
        target: root.flow
        function onIsResponseRequiredChanged() {
            if (root.responseRequired) {
                root.submitting = false;
                root.clearAndFocus();
            }
        }
        function onAuthenticationFailed() {
            root.failure = "Authentication failed. Try again.";
            root.submitting = false;
            root.clearAndFocus();
        }
        function onInputPromptChanged() {
            if (root.responseRequired && !root.submitting)
                root.clearAndFocus();
        }
    }

    PanelWindow {
        id: win
        visible: root.showDialog
        WlrLayershell.namespace: "mono-polkit"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        onVisibleChanged: {
            if (visible) Qt.callLater(root.restorePromptFocus);
            else response.clear();
        }
        //  No backdrop here on purpose. The dim is a layer rule now -
        //  `dim_around` in rules.lua - which dims what is *behind* this
        //  surface rather than painting over it from inside.
        //
        //  Painted here it was part of the surface, so any movement of the
        //  surface dragged the darkening across the screen with it. The
        //  launcher and the pickers already dim this way.
        MouseArea {
            anchors.fill: parent
            onClicked: {
                if (root.responseRequired && !root.submitting) response.forceActiveFocus();
                else keys.forceActiveFocus();
            }
        }
        //  A FocusScope, not a plain Item: it owns focus for the dialog and
        //  hands it to whichever child declares focus: true - the password
        //  field. A plain Item would keep stealing focus back from it.
        FocusScope {
            id: keys
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: root.cancel()
            Keys.onReturnPressed: root.submit()
            Keys.onEnterPressed: root.submit()
            Rectangle {
                id: panel
                anchors.centerIn: parent
                width: Math.min(450, Math.max(180, parent.width - 32))
                height: content.implicitHeight + 40
                color: Theme.bg
                border.width: 1
                border.color: Theme.border

                //  The surface is a full-screen transparent sheet with a
                //  dim backdrop, so a compositor slide would drag the whole
                //  screen across. What should move is this box.
                //
                //  A Translate rather than an x binding: the panel is
                //  centred by anchors, and anchors win over x.
                //
                //  140ms deliberately. Focus is handed to the password
                //  field immediately by restorePromptFocus, so typing works
                //  from the first frame - but a prompt that takes any
                //  longer than this to settle is one you can start typing
                //  into while it is still moving.
                opacity: win.visible ? 1 : 0

                transform: Translate {
                    x: win.visible ? 0 : 48

                    Behavior on x {
                        NumberAnimation {
                            duration: 140
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: 140
                        easing.type: Easing.OutCubic
                    }
                }
                MouseArea { anchors.fill: parent }
                Column {
                    id: content
                    x: 20; y: 20
                    width: parent.width - 40
                    spacing: 12
                    MonoText { text: "AUTHENTICATION"; color: Theme.fgDim; font.pixelSize: Config.fontSmall }
                    Rectangle { width: parent.width; height: 1; color: Theme.border }
                    MonoText { text: "Authentication required"; font.pixelSize: Config.fontSize + 5; width: parent.width; wrapMode: Text.Wrap }
                    MonoText {
                        width: parent.width
                        text: root.flow ? root.flow.message : ""
                        wrapMode: Text.Wrap
                        color: Theme.fgDim
                    }
                    MonoText {
                        width: parent.width
                        text: root.flow ? root.flow.actionId : ""
                        wrapMode: Text.WrapAnywhere
                        color: Theme.fgFaint
                        font.pixelSize: Config.fontSmall
                    }
                    Rectangle {
                        width: parent.width; height: identityLabel.implicitHeight + 16
                        color: Theme.bgAlt; border.width: 1; border.color: Theme.border
                        MonoText {
                            id: identityLabel
                            anchors.left: parent.left; anchors.right: parent.right
                            anchors.margins: 8; anchors.verticalCenter: parent.verticalCenter
                            text: {
                                const f = root.flow;
                                if (!f || !f.selectedIdentity) return "USER";
                                return "USER / " + (f.selectedIdentity.string || f.selectedIdentity.displayName || String(f.selectedIdentity.id)) + (f.identities.length > 1 ? "  [change]" : "");
                            }
                            elide: Text.ElideRight
                        }
                        MouseArea { anchors.fill: parent; enabled: !!root.flow && root.flow.identities.length > 1 && !root.submitting; onClicked: root.nextIdentity() }
                    }
                    MonoText {
                        width: parent.width; wrapMode: Text.Wrap
                        text: root.responseRequired ? (root.flow.inputPrompt || "Response") : "Waiting for authentication…"
                        color: Theme.fgDim
                    }
                    Rectangle {
                        id: field
                        width: parent.width; height: 38
                        color: Theme.bgAlt; border.width: 1
                        border.color: response.activeFocus ? Theme.borderActive : Theme.border
                        visible: root.responseRequired
                        //  An invisible item cannot take focus, so a focus
                        //  request made before the prompt arrives is dropped
                        //  on the floor. Ask again at the moment we appear.
                        onVisibleChanged: if (visible) Qt.callLater(root.restorePromptFocus)
                        TextInput {
                            id: response
                            //  Focused item within the FocusScope above.
                            focus: true
                            anchors.fill: parent; anchors.margins: 10
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.fg; selectionColor: Theme.fgDim; selectedTextColor: Theme.bg
                            font.family: Config.fontFamily; font.pixelSize: Config.fontSize
                            enabled: root.responseRequired && !root.submitting
                            echoMode: root.responseRequired && root.flow.responseVisible ? TextInput.Normal : TextInput.Password
                            passwordCharacter: "*"
                            passwordMaskDelay: 0
                            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                            selectByMouse: false
                            clip: true
                            cursorDelegate: TextCursor { active: response.activeFocus }
                            //  Anything typed before focus arrived is a
                            //  fragment. Throwing it away costs a retype;
                            //  sending it costs an authentication failure.
                            onActiveFocusChanged: {
                                if (response.activeFocus && !root.everFocused) {
                                    response.clear();
                                    root.everFocused = true;
                                }
                            }

                            onAccepted: root.submit()
                            Keys.onEscapePressed: root.cancel()
                        }
                    }
                    MonoText {
                        width: parent.width; wrapMode: Text.Wrap
                        visible: text.length > 0
                        text: root.flow && root.flow.supplementaryMessage ? root.flow.supplementaryMessage : root.failure
                        color: root.failure || (root.flow && root.flow.supplementaryIsError) ? "#e05252" : Theme.fgDim
                    }
                    Row {
                        width: parent.width; spacing: 8
                        Rectangle {
                            width: (parent.width - 8) / 2; height: 36
                            color: cancelMouse.containsMouse ? Theme.surface : Theme.bg
                            border.width: 1; border.color: Theme.border
                            MonoText { anchors.centerIn: parent; text: "Cancel"; color: Theme.fgDim }
                            MouseArea { id: cancelMouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.cancel() }
                        }
                        Rectangle {
                            width: (parent.width - 8) / 2; height: 36
                            color: root.responseRequired && !root.submitting ? Theme.fg : Theme.surface
                            MonoText { anchors.centerIn: parent; text: root.submitting ? "Waiting…" : "Authenticate"; color: root.responseRequired && !root.submitting ? Theme.bg : Theme.fgDim }
                            MouseArea { anchors.fill: parent; enabled: root.responseRequired && !root.submitting; onClicked: root.submit() }
                        }
                    }
                    MonoText { text: "ESC — Cancel  /  ENTER — Authenticate"; color: Theme.fgFaint; font.pixelSize: Config.fontSmall }
                }
            }
        }
    }
}
