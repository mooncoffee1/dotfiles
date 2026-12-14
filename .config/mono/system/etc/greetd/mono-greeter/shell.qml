//  mono :: greetd greeter
//
//  Runs as the `greeter` user under its own Hyprland instance, started by
//  greetd. Deliberately self-contained in one file: it cannot import from
//  your home directory, since it runs as another user.
//
//  Colours:  /etc/greetd/mono-greeter/colors.json   (mono-theme --greeter)
//  Sessions: /etc/greetd/mono-greeter/sessions.json
//
//  Keys:  enter - log in        tab - change user / move to password
//         f1    - next session   esc - clear password
//
//  With a remembered user the username is a line rather than a field, and
//  focus goes straight to the password.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Greetd

ShellRoot {
    id: root

    property string password: ""
    property string errorText: ""
    property bool busy: false

    //  On the way out. The face has to finish moving before the session
    //  is launched, because launching is what takes this process away -
    //  start it first and the animation is never drawn at all.
    //
    //  Same travel and timing as the lockscreen, so logging in and
    //  unlocking look like the same gesture.
    property bool leaving: false
    readonly property int slide: 90
    readonly property int slideMs: 260
    property bool configReady: false
    property string submittedUser: ""
    property string initialUser: ""

    property int sessionIndex: 0

    //  A remembered user is shown as a line, not an editable field, so the
    //  password is where focus lands and where it stays. Tab from the
    //  password field, or click the name, to change user.
    property bool switchingUser: false
    readonly property bool editingUser: root.switchingUser || String(root.initialUser).trim() === ""

    property var config: ({
            "default_user": "",
            "sessions": [
                {
                    "name": "shell",
                    "command": ["bash", "-l"],
                    "env": []
                }
            ]
        })

    //  Every session the config knows about, and the subset whose program
    //  is actually installed. Until the probe answers, show them all -
    //  failing open means a probe that goes wrong can never leave you with
    //  no way to log in.
    readonly property var allSessions: root.config.sessions ?? []
    property var available: null
    readonly property var sessions: {
        if (root.available === null || root.available.length === 0)
            return root.allSessions;
        return root.available;
    }
    readonly property var session: root.sessions[root.sessionIndex] ?? null

    property string initialSession: ""

    property var colors: ({
            "bg": "#000000",
            "surface": "#161616",
            "border": "#242424",
            "fg": "#e8e8e8",
            "fgDim": "#8a8a8a",
            "fgFaint": "#4a4a4a",
            "urgent": "#ffffff"
        })

    function color(key: string): string {
        const c = root.colors;
        if (c && c[key])
            return String(c[key]);
        return "#808080";
    }

    //  ---- power off --------------------------------------------------
    //  Two presses. A greeter is exactly the screen a stray click lands on,
    //  and there is no undo for this one.
    property bool powerArmed: false
    property string powerError: ""

    function powerOff(): void {
        if (!root.powerArmed) {
            root.powerArmed = true;
            powerDisarm.restart();
            return;
        }
        powerDisarm.stop();
        root.powerArmed = false;
        root.powerError = "";
        poweroff.running = true;
    }

    Timer {
        id: powerDisarm

        interval: 4000

        onTriggered: root.powerArmed = false
    }

    Process {
        id: poweroff

        command: ["systemctl", "poweroff"]

        stderr: SplitParser { onRead: line => root.powerError = line }

        //  polkit can refuse this from a greeter session depending on how
        //  the seat is set up, and a button that silently does nothing is
        //  the worst of the options - so say so on the screen.
        onExited: (code, status) => {
            if (code !== 0 && root.powerError === "")
                root.powerError = "not permitted";
        }
    }

    function nextSession(): void {
        if (root.sessions.length > 1)
            root.sessionIndex = (root.sessionIndex + 1) % root.sessions.length;
    }

    function loadSessions(): void {
        try {
            const parsed = JSON.parse(configFile.text());
            if (parsed && parsed.sessions && parsed.sessions.length > 0)
                root.config = parsed;
        } catch (e) {
        }
        root.initialUser = String(root.config.default_user ?? "");
        try {
            const remembered = lastUserFile.text().trim();
            if (remembered) root.initialUser = remembered;
        } catch (e) {
        }
        try {
            root.initialSession = lastSessionFile.text().trim();
        } catch (e) {
        }
        root.configReady = true;
        root.probeSessions();
    }

    //  Ask the shell which of the configured sessions can actually run.
    //  startplasma-wayland stays in sessions.json but stops being offered
    //  the moment Plasma is uninstalled.
    function probeSessions(): void {
        const probes = [];
        for (let i = 0; i < root.allSessions.length; i++) {
            const cmd = root.allSessions[i].command ?? [];
            //  systemd-cat -t tag <program>: probe the program, not the wrapper.
            let probe = String(cmd[0] ?? "");
            if (probe === "systemd-cat" && cmd.length > 1)
                probe = String(cmd[cmd.length - 1]);
            //  Single quotes stripped rather than escaped: these come from
            //  a root-owned config, and a quote in a program name is a
            //  typo, not a case to support.
            probes.push("'" + probe.split("'").join("") + "'");
        }
        if (probes.length === 0)
            return;
        sessionProbe.command = ["sh", "-c",
            "for c in " + probes.join(" ") + "; do command -v \"$c\" >/dev/null 2>&1 && echo yes || echo no; done"];
        sessionProbe.running = true;
    }

    function applyProbe(text: string): void {
        const lines = String(text).trim().split("\n");
        const out = [];
        for (let i = 0; i < root.allSessions.length; i++) {
            if (String(lines[i] ?? "").trim() === "yes")
                out.push(root.allSessions[i]);
        }
        root.available = out;
        //  Filtering can leave the index past the end of the list.
        if (root.sessionIndex >= root.sessions.length)
            root.sessionIndex = 0;
        root.selectRememberedSession();
    }

    //  Start on the session you used last; otherwise the first installed one.
    function selectRememberedSession(): void {
        const want = root.initialSession;
        if (want === "")
            return;
        for (let i = 0; i < root.sessions.length; i++) {
            if (String(root.sessions[i].name) === want) {
                root.sessionIndex = i;
                return;
            }
        }
    }

    function loadColors(): void {
        try {
            const parsed = JSON.parse(colorsFile.text());
            if (parsed && typeof parsed === "object")
                root.colors = parsed;
        } catch (e) {
        }
    }

    //  Runs before the windows exist; the reads below block, so the greeter
    //  never flashes default colours.
    Component.onCompleted: {
        root.loadSessions();
        root.loadColors();
    }

    FileView {
        id: configFile

        path: "/etc/greetd/mono-greeter/sessions.json"
        blockLoading: true
        printErrors: false

        onLoaded: root.loadSessions()
    }

    FileView {
        id: lastUserFile
        path: Quickshell.env("HOME") + "/.mono-last-user"
        blockLoading: true
        blockWrites: true
        printErrors: false
    }

    FileView {
        id: lastSessionFile
        path: Quickshell.env("HOME") + "/.mono-last-session"
        blockLoading: true
        blockWrites: true
        printErrors: false
    }

    Process {
        id: sessionProbe

        stdout: StdioCollector {
            id: probeOut

            onStreamFinished: root.applyProbe(probeOut.text)
        }
    }

    FileView {
        id: colorsFile

        path: "/etc/greetd/mono-greeter/colors.json"
        blockLoading: true
        printErrors: false
        watchChanges: true

        onLoaded: root.loadColors()
        onFileChanged: {
            colorsFile.reload();
            root.loadColors();
        }
    }

    Connections {
        target: Greetd

        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (responseRequired) {
                Greetd.respond(root.password);
                return;
            }
            if (error)
                root.errorText = String(message).toLowerCase();
        }

        function onAuthFailure(message) {
            root.errorText = message ? String(message).toLowerCase() : "authentication failed";
            root.busy = false;
            root.password = "";
        }

        function onReadyToLaunch() {
            if (!root.session) {
                root.errorText = "no session configured";
                root.busy = false;
                return;
            }
            // Authentication succeeded. Store only the username, never the password.
            lastUserFile.setText(root.submittedUser + "\n");
            lastSessionFile.setText(String(root.session.name) + "\n");
            root.password = "";
            root.leaving = true;
            handover.start();
        }

        function onError(error) {
            root.errorText = String(error).toLowerCase();
            root.busy = false;
            root.password = "";
        }
    }

    //  The launch, once the face has gone. The backstop is the same idea
    //  as the lockscreen's: if anything stops that timer, the session
    //  still has to start. A greeter that will not hand over is worse
    //  than a greeter with no animation.
    Timer {
        id: handover

        interval: root.slideMs + 20

        onTriggered: root.launch()
    }

    Timer {
        id: handoverBackstop

        interval: 1500
        running: root.leaving

        onTriggered: root.launch()
    }

    property bool launched: false

    function launch(): void {
        if (root.launched || !root.session)
            return;
        root.launched = true;
        Greetd.launch(root.session.command, root.session.env ?? [], true);
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win

            required property var modelData
            screen: win.modelData

            WlrLayershell.namespace: "mono-greeter"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            //  One frame late, so the first thing drawn is the face off
            //  its mark rather than the animation being over before
            //  anything reaches the screen.
            property bool settled: false

            Timer {
                interval: 16
                running: true

                onTriggered: win.settled = true
            }

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            color: root.color("bg")

            function initialFocus(): void {
                if (root.editingUser)
                    userField.forceActiveFocus();
                else
                    passwordField.forceActiveFocus();
            }

            function beginSwitchUser(): void {
                //  Re-sync the field: typing into it breaks the binding to
                //  initialUser, so without this it keeps a stale value.
                userField.text = root.initialUser;
                root.switchingUser = true;
                Qt.callLater(userField.forceActiveFocus);
            }

            //  Leaving the user field collapses it back to a line, showing
            //  whatever was typed. Without this the form stayed expanded
            //  for the rest of the session once Tab had been pressed.
            function endSwitchUser(): void {
                const typed = userField.text.trim();
                if (typed !== "")
                    root.initialUser = typed;
                root.switchingUser = false;
                Qt.callLater(passwordField.forceActiveFocus);
            }

            function cancelSwitchUser(): void {
                userField.text = root.initialUser;
                root.switchingUser = false;
                Qt.callLater(passwordField.forceActiveFocus);
            }

            //  The username actually submitted. Read through this rather
            //  than off userField, which is not even visible when a user is
            //  remembered and may hold a stale value.
            readonly property string activeUser: root.editingUser
                ? userField.text.trim()
                : String(root.initialUser).trim()

            Connections {
                target: root
                function onConfigReadyChanged() { Qt.callLater(win.initialFocus); }
                function onBusyChanged() {
                    if (!root.busy) Qt.callLater(win.initialFocus);
                }
            }

            function submit(): void {
                if (root.busy || !Greetd.available)
                    return;
                if (win.activeUser === "") {
                    root.errorText = "enter a username";
                    win.beginSwitchUser();
                    return;
                }
                root.errorText = "";
                root.busy = true;
                root.password = passwordField.text;
                root.submittedUser = win.activeUser;
                Greetd.createSession(root.submittedUser);
            }

            SystemClock {
                id: clock

                precision: SystemClock.Minutes
            }

            //  Underscore caret. The greeter cannot import the shell's
            //  components - it runs as another user and sees none of your
            //  home directory - so the shape is defined here once and both
            //  fields point at it.
            //
            //  Qt instantiates a cursorDelegate once and then leaves it
            //  alone - it does not hide it when the field loses focus, and
            //  with a custom delegate the built-in blink timer is off. Both
            //  fields share this one component, so without the focus check
            //  below a caret blinks in the password field while you are
            //  still typing your user name.
            Component {
                id: underscoreCursor

                Item {
                    id: caret

                    //  `parent` is the TextInput that owns this delegate.
                    readonly property bool owned: caret.parent?.activeFocus ?? false

                    width: 9
                    visible: caret.owned

                    //  Back to full brightness when focus returns, so a
                    //  caret stopped mid-fade does not come back faint.
                    onOwnedChanged: if (caret.owned)
                        bar.opacity = 1;

                    Rectangle {
                        id: bar

                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 2
                        width: parent.width
                        height: 2
                        color: root.color("fg")

                        SequentialAnimation on opacity {
                            running: caret.owned
                            loops: Animation.Infinite

                            NumberAnimation { to: 0; duration: 500; easing.type: Easing.OutQuad }
                            NumberAnimation { to: 1; duration: 500; easing.type: Easing.InQuad }
                        }
                    }
                }
            }

            Column {
                anchors.centerIn: parent
                width: 300
                spacing: 8

                opacity: win.settled && !root.leaving ? 1 : 0

                transform: Translate {
                    y: win.settled && !root.leaving ? 0
                        : root.leaving ? root.slide : -root.slide

                    Behavior on y {
                        NumberAnimation {
                            duration: root.slideMs
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: root.slideMs
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDateTime(clock.date, "HH:mm")
                    color: root.color("fg")
                    font.family: "Inter"
                    font.pixelSize: 72
                    font.weight: Font.Light
                    font.letterSpacing: 2
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDateTime(clock.date, "dddd dd MMMM").toLowerCase()
                    color: root.color("fgDim")
                    font.family: "Inter"
                    font.pixelSize: 12
                }

                //  spacer
                Item {
                    width: 1
                    height: 24
                }

                //  remembered user, shown instead of the field
                Item {
                    width: parent.width
                    height: 34
                    visible: !root.editingUser

                    Text {
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: "user"
                        color: root.color("fgFaint")
                        font.family: "Inter"
                        font.pixelSize: 11
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.initialUser
                        color: switchMouse.containsMouse ? root.color("fg") : root.color("fgDim")
                        font.family: "Inter"
                        font.pixelSize: 13
                    }

                    MouseArea {
                        id: switchMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: win.beginSwitchUser()
                    }
                }

                //  user field
                Rectangle {
                    visible: root.editingUser
                    width: parent.width
                    height: 34
                    color: root.color("surface")
                    border.width: 1
                    border.color: userField.activeFocus ? root.color("fgDim") : root.color("border")

                    Text {
                        id: userLabel

                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: "user"
                        color: root.color("fgFaint")
                        font.family: "Inter"
                        font.pixelSize: 11
                    }

                    TextInput {
                        id: userField

                        anchors.left: userLabel.right
                        anchors.leftMargin: 12
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter

                        text: root.initialUser
                        color: root.color("fg")
                        font.family: "Inter"
                        font.pixelSize: 13
                        clip: true
                        enabled: !root.busy

                        Keys.onReturnPressed: win.endSwitchUser()
                        Keys.onEnterPressed: win.endSwitchUser()
                        Keys.onTabPressed: win.endSwitchUser()
                        Keys.onEscapePressed: win.cancelSwitchUser()
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_F1) {
                                root.nextSession();
                                event.accepted = true;
                            } else if (event.key === Qt.Key_F2) {
                                root.powerOff();
                                event.accepted = true;
                            }
                        }

                        cursorDelegate: underscoreCursor
                    }
                }

                //  password field
                Rectangle {
                    width: parent.width
                    height: 34
                    color: root.color("surface")
                    border.width: 1
                    border.color: {
                        if (root.errorText !== "")
                            return root.color("urgent");
                        return passwordField.activeFocus ? root.color("fgDim") : root.color("border");
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "checking"
                        color: root.color("fgDim")
                        font.family: "Inter"
                        font.pixelSize: 11
                        font.letterSpacing: 2
                        visible: root.busy
                    }

                    TextInput {
                        id: passwordField

                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12

                        verticalAlignment: TextInput.AlignVCenter
                        color: root.color("fg")
                        font.family: "Inter"
                        font.pixelSize: 13
                        echoMode: TextInput.Password
                        passwordCharacter: "*"
                        passwordMaskDelay: 0
                        clip: true
                        focus: true
                        enabled: !root.busy
                        opacity: root.busy ? 0 : 1

                        Keys.onReturnPressed: win.submit()
                        Keys.onEnterPressed: win.submit()
                        Keys.onEscapePressed: passwordField.text = ""
                        Keys.onTabPressed: win.beginSwitchUser()
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_F1) {
                                root.nextSession();
                                event.accepted = true;
                            } else if (event.key === Qt.Key_F2) {
                                root.powerOff();
                                event.accepted = true;
                            }
                        }

                        cursorDelegate: underscoreCursor

                        //  Cleared after a failed attempt.
                        Connections {
                            target: root

                            function onPasswordChanged() {
                                if (root.password === "" && !root.busy && passwordField.text !== "")
                                    passwordField.text = "";
                            }
                        }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    topPadding: 8
                    text: {
                        if (root.errorText !== "")
                            return root.errorText;
                        return Greetd.available ? "" : "greetd not available";
                    }
                    color: root.color("urgent")
                    font.family: "Inter"
                    font.pixelSize: 11
                    visible: text !== ""
                }
            }

            //  session picker, bottom left
            Text {
                id: sessionLabel

                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.leftMargin: 20
                anchors.bottomMargin: 16
                text: root.session ? "session: " + root.session.name : ""
                color: sessionMouse.containsMouse ? root.color("fg") : root.color("fgFaint")
                font.family: "Inter"
                font.pixelSize: 11

                MouseArea {
                    id: sessionMouse

                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true

                    onClicked: root.nextSession()
                }
            }

            //  power off status, bottom centre
            //
            //  Nothing to click: this screen is driven entirely from the
            //  keyboard, so f2 arms it and f2 again does it. This text is
            //  only here to say which of those two states you are in.
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 16
                visible: root.powerArmed || root.powerError !== ""
                text: root.powerError !== ""
                    ? "power off: " + root.powerError
                    : "press f2 again to power off"
                color: root.powerError !== "" ? root.color("urgent") : root.color("fg")
                font.family: "Inter"
                font.pixelSize: 11
            }

            //  hint, bottom right
            Text {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 20
                anchors.bottomMargin: 16
                text: root.editingUser
                    ? "f1 session   tab password   f2 power   enter log in"
                    : "f1 session   tab change user   f2 power   enter log in"
                color: root.color("fgFaint")
                font.family: "Inter"
                font.pixelSize: 11
            }

            //  Hides the pointer over the greeter. Nothing here is
            //  clickable, and a cursor sitting on a login screen just
            //  invites you to look for something to click.
            //
            //  NoButton so it cannot swallow anything, and last so it is
            //  on top and the shape actually applies.
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.NoButton
                hoverEnabled: true
                cursorShape: Qt.BlankCursor
            }

            Component.onCompleted: Qt.callLater(win.initialFocus)
        }
    }
}
