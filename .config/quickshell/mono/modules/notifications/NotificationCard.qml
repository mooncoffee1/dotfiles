//  mono :: one notification popup
//
//  Counts itself down with a thin bar along the bottom. Hovering pauses the
//  countdown so you can finish reading. Critical notifications never expire.

import QtQuick
import Quickshell.Services.Notifications
import qs.config
import qs.components
import qs.services

Rectangle {
    id: root

    required property var modelData

    readonly property bool critical: (root.modelData?.urgency ?? NotificationUrgency.Normal) === NotificationUrgency.Critical
    readonly property bool paused: Config.notifPauseOnHover && hover.containsMouse
    readonly property string notificationKey: String(root.modelData?.id ?? "")
    readonly property var timing: Notifs.deadlines[root.notificationKey] ?? null
    property real fraction: 1
    property bool hoverClaim: false
    property string claimedKey: ""

    function syncProgress(): void {
        if (!progressAnimation) return;
        progressAnimation.stop();
        const entry = root.timing;
        if (!entry) { root.fraction = root.critical ? 1 : 0; return; }
        const remaining = Math.max(0, entry.paused ? entry.remaining : entry.deadline - Date.now());
        root.fraction = Math.min(1, remaining / entry.duration);
        if (!entry.paused && remaining > 0 && Config.notifShowProgress) {
            progressAnimation.duration = Math.max(1, Math.ceil(remaining));
            progressAnimation.start();
        }
    }

    onTimingChanged: syncProgress()
    Component.onCompleted: syncProgress()
    onPausedChanged: {
        if (root.paused && !root.critical) {
            root.claimedKey = root.notificationKey;
            root.hoverClaim = true;
            Notifs.setPaused(root.claimedKey, true);
        } else if (root.hoverClaim) {
            root.hoverClaim = false;
            Notifs.setPaused(root.claimedKey, false);
        }
    }
    Component.onDestruction: {
        if (root.hoverClaim) Notifs.setPaused(root.claimedKey, false);
    }

    width: Config.notifWidth
    implicitHeight: body.implicitHeight + 24 + (progressTrack.visible ? 2 : 0)
    height: implicitHeight

    //  A critical notice reads exactly like any other - same black,
    //  same type, same weight - and says so with its border alone. The
    //  red is Theme.bad rather than Theme.urgent because a scheme is
    //  free to make urgent white, and a white border would be no signal
    //  at all next to the ordinary grey one.
    color: Theme.bg
    border.color: root.critical ? Theme.bad : Theme.border
    border.width: 1


    // Frame-synchronised linear animation, active only for a visible popup.
    // The actual expiry is scheduled by Notifs, never by this animation.
    NumberAnimation {
        id: progressAnimation
        target: root
        property: "fraction"
        to: 0
        easing.type: Easing.Linear
    }

    MouseArea {
        id: hover

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        //  Either button just gets it out of the way. Running the
        //  notification's own action turned out to be a trap: you reach
        //  for a card to dismiss it and a browser window arrives.
        onClicked: {
            root.modelData?.dismiss();
        }
    }

    Column {
        id: body

        x: 12
        y: 12
        width: parent.width - 24
        spacing: 4

        MonoText {
            width: parent.width
            text: (root.critical ? "[!] " : "") + (root.modelData?.appName ?? "").toLowerCase()
            color: Theme.fgFaint
            font.pixelSize: Config.fontSmall
            font.letterSpacing: 1
            elide: Text.ElideRight
            visible: text !== ""
        }

        MonoText {
            width: parent.width
            text: root.modelData?.summary ?? ""
            color: Theme.fg
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            visible: text !== ""
        }

        MonoText {
            width: parent.width
            text: root.modelData?.body ?? ""
            color: Theme.fgDim
            font.pixelSize: Config.fontSmall
            wrapMode: Text.Wrap
            maximumLineCount: 4
            elide: Text.ElideRight
            textFormat: Text.StyledText
            visible: text !== ""
        }

    }

    //  Time remaining.
    Item {
        id: progressTrack

        anchors.bottom: parent.bottom
        anchors.bottomMargin: 1
        x: 1
        width: parent.width - 2
        height: 2
        visible: Config.notifShowProgress && !root.critical

        Rectangle {
            width: parent.width * root.fraction
            height: parent.height
            color: root.paused ? Theme.fgDim : Theme.fgFaint
        }
    }
}
