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
//         f1    - next session   f2  - power menu
//         esc   - clear password / go back; shift-tab - previous field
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
    //  password is where focus lands. Tab or Shift+Tab changes user.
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

    readonly property var voidColors: ({
        "bg": "#000000", "surface": "#161616", "border": "#353535",
        "fg": "#d8d8d8", "fgDim": "#a0a0a0", "fgFaint": "#808080",
        "urgent": "#ffffff"
    })
    property var colors: root.voidColors

    function color(key: string): string {
        // Match the shell's grayscale conversion for any custom palette.
        const raw = String(root.colors[key] ?? root.voidColors[key] ?? "#808080");
        const m = /^#([0-9a-f]{6})$/i.exec(raw);
        if (!m) return String(root.voidColors[key] ?? "#808080");
        const n = parseInt(m[1], 16);
        const g = Math.round(0.2126 * ((n >> 16) & 255) + 0.7152 * ((n >> 8) & 255) + 0.0722 * (n & 255));
        const h = g.toString(16).padStart(2, "0");
        return "#" + h + h + h;
    }

    property string powerError: ""
    property string powerVerb: ""
    readonly property bool powerBusy: powerCommand.running

    function requestPower(verb: string): void {
        if (root.busy || root.leaving || root.powerBusy)
            return;
        if (["suspend", "reboot", "poweroff"].indexOf(verb) < 0)
            return;
        root.powerError = "";
        root.powerVerb = verb;
        powerCommand.running = true;
    }

    Process {
        id: powerCommand
        command: ["systemctl", root.powerVerb]
        stderr: SplitParser { onRead: line => root.powerError = String(line).trim() }
        onExited: (code, status) => {
            if (code !== 0 && root.powerError === "")
                root.powerError = "not permitted";
        }
    }

    function nextSession(): void {
        if (!root.busy && !root.leaving && root.sessions.length > 1)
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
                root.colors = parsed.name === "void" ? Object.assign({}, parsed, root.voidColors) : parsed;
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
                if (win.powerOpen)
                    powerMenu.forceActiveFocus();
                else if (root.editingUser)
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
                if (typed === "") {
                    root.errorText = "enter a username";
                    userField.forceActiveFocus();
                    return;
                }
                root.errorText = "";
                if (typed !== root.initialUser) passwordField.text = "";
                root.initialUser = typed;
                root.switchingUser = false;
                Qt.callLater(passwordField.forceActiveFocus);
            }

            function cancelSwitchUser(): void {
                userField.text = root.initialUser;
                root.switchingUser = false;
                Qt.callLater(win.initialFocus);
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
                    if (!root.busy && !root.leaving) Qt.callLater(win.initialFocus);
                }
            }

            function submit(): void {
                if (root.busy || root.leaving || root.powerBusy || win.powerOpen || !Greetd.available)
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

            property bool powerOpen: false
            property int powerIndex: 0
            property bool confirmPower: false
            readonly property var powerRows: [
                { symbol: "<-", label: "back", verb: "" },
                { symbol: "~", label: "suspend", verb: "suspend" },
                { symbol: "@>", label: "reboot", verb: "reboot" },
                { symbol: "[x]", label: "shutdown", verb: "poweroff" }
            ]

            function openPower(): void {
                if (root.busy || root.leaving || root.powerBusy) return;
                root.powerError = "";
                win.powerIndex = 0;
                win.confirmPower = false;
                win.powerOpen = true;
                Qt.callLater(powerMenu.forceActiveFocus);
            }

            function closePower(): void {
                win.confirmPower = false;
                win.powerOpen = false;
                root.powerError = "";
                Qt.callLater(win.initialFocus);
            }

            function powerEnter(): void {
                if (root.powerBusy) return;
                const entry = win.powerRows[win.powerIndex];
                if (!entry.verb) {
                    win.closePower();
                } else if (entry.verb === "suspend" || win.confirmPower) {
                    win.confirmPower = false;
                    root.requestPower(entry.verb);
                } else {
                    win.confirmPower = true;
                }
            }

            // Key handling before the native TextInput, while preserving
            // ordinary text editing, selection, and caret navigation.
            function fieldKey(event, isUser): void {
                if (event.key === Qt.Key_F1 || event.key === Qt.Key_F2 ||
                    event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab ||
                    event.key === Qt.Key_Return || event.key === Qt.Key_Enter ||
                    event.key === Qt.Key_Escape) {
                    event.accepted = true;
                    if (event.isAutoRepeat || root.busy || root.leaving) return;
                    switch (event.key) {
                    case Qt.Key_F1: root.nextSession(); break;
                    case Qt.Key_F2: win.openPower(); break;
                    case Qt.Key_Tab:
                    case Qt.Key_Backtab:
                        if (isUser) win.endSwitchUser();
                        else win.beginSwitchUser();
                        break;
                    case Qt.Key_Return:
                    case Qt.Key_Enter:
                        if (isUser) win.endSwitchUser();
                        else win.submit();
                        break;
                    case Qt.Key_Escape:
                        if (isUser) win.cancelSwitchUser();
                        else passwordField.text = "";
                        break;
                    }
                }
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

                        anchors.top: parent.bottom
                        anchors.topMargin: 1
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

            // Logo-free face, matching LockFace.qml. Keep the original
            // fade/slide handover and all authentication code above.
            Item {
                anchors.fill: parent
                opacity: win.settled && !root.leaving ? 1 : 0
                transform: Translate {
                    y: win.settled && !root.leaving ? 0 : root.leaving ? root.slide : -root.slide
                    Behavior on y {
                        NumberAnimation { duration: root.slideMs; easing.type: Easing.OutCubic }
                    }
                }
                Behavior on opacity { NumberAnimation { duration: root.slideMs } }

                Column {
                    anchors.centerIn: parent
                    width: 300
                    spacing: 8
                    visible: !win.powerOpen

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
                        color: root.color("fgFaint")
                        font.family: "Inter"
                        font.pixelSize: 12
                    }
                    Item { width: 1; height: 24 }

                    Rectangle {
                        width: parent.width
                        height: 38
                        color: root.color("bg")
                        border.width: root.editingUser ? 1 : 0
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
                        Text {
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !root.editingUser
                            text: root.initialUser
                            color: root.color("fg")
                            font.family: "Inter"
                            font.pixelSize: 13
                            textFormat: Text.PlainText
                        }
                        TextInput {
                            id: userField
                            anchors.fill: parent
                            anchors.leftMargin: userLabel.x + userLabel.width + 12
                            anchors.rightMargin: 12
                            verticalAlignment: TextInput.AlignVCenter
                            horizontalAlignment: TextInput.AlignRight
                            rightPadding: 10
                            bottomPadding: 3
                            visible: root.editingUser
                            text: root.initialUser
                            color: root.color("fg")
                            selectionColor: root.color("fg")
                            selectedTextColor: root.color("bg")
                            font.family: "Inter"
                            font.pixelSize: 13
                            clip: true
                            enabled: !root.busy && !root.leaving
                            Keys.priority: Keys.BeforeItem
                            Keys.onPressed: event => win.fieldKey(event, true)
                            cursorDelegate: underscoreCursor
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 38
                        color: root.color("bg")
                        border.width: 1
                        border.color: root.errorText !== "" ? root.color("urgent")
                            : passwordField.activeFocus ? root.color("fgDim") : root.color("border")
                        Text {
                            anchors.centerIn: parent
                            text: "[....] checking"
                            color: root.color("fgDim")
                            font.family: "monospace"
                            font.pixelSize: 11
                            visible: root.busy
                        }
                        TextInput {
                            id: passwordField
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            verticalAlignment: TextInput.AlignVCenter
                            bottomPadding: 3
                            color: root.color("fg")
                            selectionColor: root.color("fg")
                            selectedTextColor: root.color("bg")
                            font.family: "Inter"
                            font.pixelSize: 14
                            echoMode: TextInput.Password
                            passwordCharacter: "*"
                            passwordMaskDelay: 0
                            clip: true
                            enabled: !root.busy && !root.leaving
                            opacity: root.busy ? 0 : 1
                            Keys.priority: Keys.BeforeItem
                            Keys.onPressed: event => win.fieldKey(event, false)
                            cursorDelegate: underscoreCursor
                            Connections {
                                target: root
                                function onPasswordChanged() {
                                    if (root.password === "" && !root.busy && passwordField.text !== "")
                                        passwordField.text = "";
                                }
                            }
                        }
                    }

                    Item {
                        width: parent.width
                        height: 26
                        Text {
                            x: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: "session"
                            color: root.color("fgFaint")
                            font.family: "Inter"
                            font.pixelSize: 11
                        }
                        Text {
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.session ? "< " + root.session.name + " >" : "--"
                            color: root.color("fg")
                            font.family: "Inter"
                            font.pixelSize: 12
                            textFormat: Text.PlainText
                        }
                    }
                    Text {
                        width: parent.width
                        height: 28
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        text: root.errorText !== "" ? "[!] " + root.errorText
                            : Greetd.available ? "" : "[!] greetd not available"
                        color: root.color("urgent")
                        font.family: "Inter"
                        font.pixelSize: 11
                        textFormat: Text.PlainText
                    }
                }

                // A keyboard-only menu, with the same inverted row as Mono's launcher.
                FocusScope {
                    id: powerMenu
                    anchors.centerIn: parent
                    width: 300
                    height: powerColumn.implicitHeight
                    visible: win.powerOpen
                    Keys.priority: Keys.BeforeItem
                    Keys.onPressed: event => {
                        const key = event.key;
                        event.accepted = true;
                        if (key === Qt.Key_Escape || key === Qt.Key_F2) {
                            if (event.isAutoRepeat) return;
                            if (win.confirmPower) win.confirmPower = false;
                            else if (!root.powerBusy) win.closePower();
                            return;
                        }
                        if (root.powerBusy) return;
                        if (key === Qt.Key_Up || key === Qt.Key_Down || key === Qt.Key_Tab || key === Qt.Key_Backtab) {
                            const backwards = key === Qt.Key_Up || key === Qt.Key_Backtab ||
                                (key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier));
                            win.powerIndex = (win.powerIndex + (backwards ? 3 : 1)) % 4;
                            win.confirmPower = false;
                            root.powerError = "";
                        } else if (key === Qt.Key_Return || key === Qt.Key_Enter) {
                            if (!event.isAutoRepeat) win.powerEnter();
                        }
                    }
                    Rectangle {
                        anchors.fill: parent
                        color: root.color("bg")
                        border.color: root.color("border")
                        border.width: 1
                    }
                    Column {
                        id: powerColumn
                        width: parent.width
                        Item {
                            width: parent.width; height: 44
                            Text {
                                x: 14; anchors.verticalCenter: parent.verticalCenter
                                text: "power"; color: root.color("fgDim")
                                font.family: "Inter"; font.pixelSize: 12
                            }
                            Text {
                                anchors.right: parent.right; anchors.rightMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                text: "04"; color: root.color("fgFaint")
                                font.family: "Inter"; font.pixelSize: 11
                            }
                        }
                        Rectangle { width: parent.width; height: 1; color: root.color("border") }
                        Repeater {
                            model: win.powerRows
                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                width: powerColumn.width - 2; x: 1; height: 30
                                color: index === win.powerIndex ? root.color("fg") : root.color("bg")
                                Text {
                                    x: 13; anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.symbol
                                    font.family: "monospace"; font.pixelSize: 12
                                    color: index === win.powerIndex ? root.color("bg") : root.color("fgFaint")
                                }
                                Text {
                                    x: 50; anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.label
                                    font.family: "Inter"; font.pixelSize: 12
                                    color: index === win.powerIndex ? root.color("bg") : root.color("fg")
                                }
                            }
                        }
                        Rectangle { width: parent.width; height: 1; color: root.color("border") }
                        Text {
                            width: parent.width
                            padding: 12
                            wrapMode: Text.Wrap
                            text: root.powerBusy ? "[....] working" : root.powerError !== "" ? "[!] " + root.powerError
                                : win.confirmPower ? "[!] enter again to " + win.powerRows[win.powerIndex].label + " / esc cancel"
                                : "up/down: select   enter: confirm   esc: back"
                            color: root.powerError !== "" || win.confirmPower ? root.color("urgent") : root.color("fgFaint")
                            font.family: "Inter"; font.pixelSize: 11
                            textFormat: Text.PlainText
                        }
                    }
                }
            }

            // No mouse-driven actions. The compositor already hides the pointer;
            // this topmost area also blocks clicks and scrolls from reaching inputs.
            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right
                anchors.bottom: footer.top; anchors.leftMargin: 20; anchors.rightMargin: 20
                height: 1; color: root.color("border")
            }
            Item {
                id: footer
                anchors.left: parent.left; anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 44
                Text {
                    anchors.centerIn: parent
                    text: win.powerOpen ? "up/down: select     enter: confirm     esc: back"
                        : "tab: " + (root.editingUser ? "password" : "user") + "     f1: session     f2: power     enter: login"
                    color: root.color("fgFaint")
                    font.family: "Inter"; font.pixelSize: 11
                    textFormat: Text.PlainText
                }
            }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                hoverEnabled: true
                cursorShape: Qt.BlankCursor
                onPressed: mouse => mouse.accepted = true
                onWheel: wheel => wheel.accepted = true
            }
            Component.onCompleted: Qt.callLater(win.initialFocus)
        }
    }
}
