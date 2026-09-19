pragma ComponentBehavior: Bound

import QtQuick
import EBoatHMI

/*!
    Hidden technician entry point. Whatever is placed inside is shown as
    normal; the gesture only reveals itself once a finger stays down.

    A plain tap does nothing at all, and the hold is measured against the
    wall clock rather than against a timer interval. That distinction matters:
    a QML Timer is driven by the animation framework, so under a dropped
    frame it under-counts, and a 5000 ms interval was observed still pending
    after almost six seconds of real time. Comparing Date.now() means the
    gesture can only ever fire at five full seconds or later, never earlier.

    Releasing early, dragging off the item or a cancelled grab all abort
    silently. Works with a mouse on the desktop and with touch on the panel,
    since MouseArea receives both.

    Deliberately carries no caption. Only somebody who already knows the
    gesture will find it.
*/
Item {
    id: root

    property int holdDuration: 5000

    /*! Set to false while a maintenance dialog is up, which is what stops
        the gesture from opening a second one on top of the first. */
    property bool armed: true

    readonly property bool holding: ticker.running
    readonly property real progress: progressValue

    signal unlockRequested()

    property real progressValue: 0
    property real pressedAt: 0
    property real flash: 0

    function abort() {
        ticker.stop()
        root.progressValue = 0
    }

    // Soft plate that only appears while the hold is in progress, so the
    // status bar looks untouched in normal use.
    Rectangle {
        anchors.fill: parent
        radius: 10
        color: Theme.alpha(Theme.accent, root.holding ? 0.10 : 0)

        Behavior on color {
            ColorAnimation { duration: Theme.animFast }
        }
    }

    // Completion pulse: a brief bloom instead of a sound or a caption.
    Rectangle {
        anchors.fill: parent
        radius: 10
        color: Theme.alpha(Theme.accent, root.flash * 0.35)
        border.width: 1
        border.color: Theme.alpha(Theme.accent, root.flash)
        visible: root.flash > 0.01
    }

    // The progress hint is a hairline that grows under the logo. Cheaper
    // than an animated arc and easy to miss unless you are looking for it.
    Rectangle {
        height: 2
        radius: 1
        color: Theme.accent
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 4
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.round((parent.width - 16) * root.progressValue)
        visible: width > 0.5
    }

    // Samples often enough for the hairline to look continuous; the decision
    // itself comes from the timestamps, not from the tick count.
    Timer {
        id: ticker
        interval: 50
        repeat: true

        onTriggered: {
            const elapsed = Date.now() - root.pressedAt
            root.progressValue = Math.min(1, elapsed / root.holdDuration)
            if (elapsed < root.holdDuration)
                return
            root.abort()
            pulse.restart()
            root.unlockRequested()
        }
    }

    SequentialAnimation {
        id: pulse
        NumberAnimation { target: root; property: "flash"; to: 1; duration: 90 }
        NumberAnimation { target: root; property: "flash"; to: 0; duration: 320 }
    }

    MouseArea {
        anchors.fill: parent

        // No onClicked on purpose; a normal touch must stay inert.
        onPressed: {
            if (!root.armed)
                return
            root.pressedAt = Date.now()
            root.progressValue = 0
            ticker.restart()
        }

        onReleased: root.abort()
        onCanceled: root.abort()
        onExited: root.abort()
    }

    onArmedChanged: if (!root.armed) root.abort()
}
