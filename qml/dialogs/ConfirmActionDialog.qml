pragma ComponentBehavior: Bound

import QtQuick
import EBoatHMI

/*!
    Modal confirmation used by every maintenance action.

    Supports a second confirmation step, which is what the machine power
    commands and the exit to Windows are required to go through, and an
    optional countdown that confirms by itself. The countdown is used for the
    "return to kiosk" prompt: if nobody answers, the panel goes back to the
    operator view on its own.
*/
Item {
    id: root

    property bool open: false

    property string title: ""
    property string message: ""
    property string confirmText: qsTr("XÁC NHẬN")
    property string cancelText: qsTr("HỦY")
    property string secondTitle: ""
    property string secondMessage: ""
    property string secondConfirmText: ""
    property int stepCount: 1
    property bool destructive: false

    /*! Seconds before the dialog confirms on its own. 0 disables it. */
    property int autoConfirmSeconds: 0

    signal accepted()
    signal rejected()

    property int step: 0
    property int secondsLeft: 0

    readonly property bool finalStep: step >= stepCount - 1
    readonly property string currentTitle:
        (step > 0 && secondTitle.length > 0) ? secondTitle : title
    readonly property string currentMessage:
        (step > 0 && secondMessage.length > 0) ? secondMessage : message
    readonly property string currentConfirmText:
        (step > 0 && secondConfirmText.length > 0) ? secondConfirmText : confirmText

    visible: open
    enabled: open

    function request(config) {
        title = config.title !== undefined ? config.title : ""
        message = config.message !== undefined ? config.message : ""
        confirmText = config.confirmText !== undefined ? config.confirmText
                                                       : qsTr("XÁC NHẬN")
        cancelText = config.cancelText !== undefined ? config.cancelText : qsTr("HỦY")
        secondTitle = config.secondTitle !== undefined ? config.secondTitle : ""
        secondMessage = config.secondMessage !== undefined ? config.secondMessage : ""
        secondConfirmText = config.secondConfirmText !== undefined
                            ? config.secondConfirmText : ""
        stepCount = config.stepCount !== undefined ? config.stepCount : 1
        destructive = config.destructive === true
        autoConfirmSeconds = config.autoConfirmSeconds !== undefined
                             ? config.autoConfirmSeconds : 0

        step = 0
        secondsLeft = autoConfirmSeconds
        open = true
        if (autoConfirmSeconds > 0)
            countdown.start()
    }

    function close() {
        countdown.stop()
        open = false
        step = 0
    }

    function confirm() {
        Maintenance.notifyActivity()
        if (!finalStep) {
            // Each step needs its own deliberate press.
            step += 1
            secondsLeft = 0
            countdown.stop()
            return
        }
        root.close()
        root.accepted()
    }

    function dismiss() {
        Maintenance.notifyActivity()
        root.close()
        root.rejected()
    }

    Timer {
        id: countdown
        interval: 1000
        repeat: true
        onTriggered: {
            root.secondsLeft -= 1
            if (root.secondsLeft <= 0) {
                root.close()
                root.accepted()
            }
        }
    }

    component DialogButton: Item {
        id: button

        property string label: ""
        property color tint: Theme.textSecondary
        property bool emphasised: false

        signal activated()

        height: 56

        Rectangle {
            anchors.fill: parent
            radius: Theme.radius
            color: button.emphasised
                   ? Theme.alpha(button.tint, press.pressed ? 0.36 : 0.18)
                   : Theme.alpha(Theme.textSecondary, press.pressed ? 0.22 : 0.08)
            border.width: 1
            border.color: button.emphasised ? Theme.alpha(button.tint, 0.55)
                                            : Theme.alpha(Theme.textSecondary, 0.22)
        }

        Text {
            anchors.centerIn: parent
            text: button.label
            color: button.emphasised ? button.tint : Theme.textSecondary
            font.pixelSize: Theme.fontLabel
            font.bold: true
            font.letterSpacing: 1.3
        }

        MouseArea {
            id: press
            anchors.fill: parent
            onClicked: button.activated()
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.background, 0.88)

        MouseArea {
            anchors.fill: parent
            preventStealing: true
            onPressed: Maintenance.notifyActivity()
        }
    }

    // Fixed size on purpose: the buttons must not move under the finger when
    // a two step confirmation advances and the wording changes length.
    Rectangle {
        id: panel
        width: 460
        height: 248
        anchors.centerIn: parent
        radius: 14
        color: Theme.surface
        border.width: 1
        border.color: root.destructive ? Theme.alpha(Theme.danger, 0.45)
                                       : Theme.alpha(Theme.accent, 0.35)

        Row {
            id: header
            spacing: 9
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.leftMargin: 20
            anchors.topMargin: 20

            HmiIcon {
                name: root.destructive ? "warning" : "wrench"
                tint: root.destructive ? Theme.danger : Theme.accent
                width: 22
                height: 22
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                text: root.currentTitle
                color: Theme.textPrimary
                font.pixelSize: Theme.fontBody
                font.bold: true
                font.letterSpacing: 1.2
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        Text {
            id: stepLabel
            visible: root.stepCount > 1
            anchors.left: header.left
            anchors.top: header.bottom
            anchors.topMargin: 8
            text: qsTr("Xác nhận bước %1 / %2").arg(root.step + 1).arg(root.stepCount)
            color: root.destructive ? Theme.warning : Theme.accent
            font.pixelSize: Theme.fontNano
            font.bold: true
            font.letterSpacing: 1.2
        }

        Text {
            anchors.left: header.left
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.top: root.stepCount > 1 ? stepLabel.bottom : header.bottom
            anchors.topMargin: 10
            anchors.bottom: buttonRow.top
            anchors.bottomMargin: 10
            text: root.currentMessage
            color: Theme.textSecondary
            font.pixelSize: Theme.fontLabel
            wrapMode: Text.WordWrap
            lineHeight: 1.3
        }

        Row {
            id: buttonRow
            spacing: 10
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 20
            anchors.rightMargin: 20
            anchors.bottomMargin: 20

            readonly property int buttonWidth: Math.floor((panel.width - 50) / 2)

            DialogButton {
                width: buttonRow.buttonWidth
                label: root.cancelText
                onActivated: root.dismiss()
            }

            DialogButton {
                width: buttonRow.buttonWidth
                label: root.secondsLeft > 0
                       ? root.currentConfirmText + " (" + root.secondsLeft + ")"
                       : root.currentConfirmText
                tint: root.destructive ? Theme.danger : Theme.accent
                emphasised: true
                onActivated: root.confirm()
            }
        }
    }
}
