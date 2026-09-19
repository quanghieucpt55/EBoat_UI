pragma ComponentBehavior: Bound

import QtQuick
import EBoatHMI

/*!
    Modal PIN entry for technician access.

    Two purposes share one dialog so the keypad, the masking, the lockout
    display and the idle timeout only exist once:

      "auth"    one entry, checked against the stored digest
      "change"  three entries: current PIN, new PIN, new PIN again

    The entered digits live in \c entry and the two stashes only, and all of
    them are cleared the moment the values have been handed to C++ or the
    dialog is dismissed. Nothing here ever prints a PIN: no console.log, no
    error text that quotes the input, no message that says which digit was
    wrong.
*/
Item {
    id: root

    property bool open: false
    property string purpose: "auth"

    signal authenticated()
    signal pinReplaced()
    signal dismissed()

    // Entry state. Kept flat and wiped by clearSecrets().
    property string entry: ""
    property string stashCurrent: ""
    property string stashNew: ""
    property int step: 0
    property string errorText: ""

    readonly property bool changing: purpose === "change"
    readonly property bool blocked: Maintenance.lockedOut
    readonly property bool canAccept: !blocked && entry.length >= Maintenance.minPinLength

    visible: open
    enabled: open

    function clearSecrets() {
        entry = ""
        stashCurrent = ""
        stashNew = ""
    }

    function start(requestedPurpose) {
        purpose = requestedPurpose
        clearSecrets()
        step = 0
        errorText = ""
        open = true
        idleTimer.restart()
    }

    function close() {
        clearSecrets()
        step = 0
        errorText = ""
        open = false
        idleTimer.stop()
    }

    function cancel() {
        root.close()
        root.dismissed()
    }

    function appendDigit(digit) {
        idleTimer.restart()
        Maintenance.notifyActivity()
        if (blocked || entry.length >= Maintenance.maxPinLength)
            return
        errorText = ""
        entry += digit
    }

    function removeDigit() {
        idleTimer.restart()
        Maintenance.notifyActivity()
        errorText = ""
        entry = entry.slice(0, -1)
    }

    function describe(result) {
        switch (result) {
        case Maintenance.PinWrong:    return qsTr("Mã kỹ thuật không đúng")
        case Maintenance.PinMismatch: return qsTr("Hai lần nhập không khớp")
        case Maintenance.PinTooShort: return qsTr("Mã mới phải có 4 đến 8 chữ số")
        case Maintenance.PinTooLong:  return qsTr("Mã mới phải có 4 đến 8 chữ số")
        case Maintenance.PinTooWeak:  return qsTr("Mã mới quá đơn giản, hãy chọn mã khác")
        case Maintenance.PinLocked:   return qsTr("Đã tạm khóa nhập mã")
        default:                      return qsTr("Không thể đổi mã")
        }
    }

    function submit() {
        if (!canAccept)
            return
        idleTimer.restart()

        if (!changing) {
            const candidate = entry
            entry = ""
            const granted = Maintenance.authenticate(candidate)
            if (granted) {
                root.close()
                root.authenticated()
            } else {
                // Same wording for every failure; the dialog never hints at
                // length or at which position was wrong.
                errorText = qsTr("Mã kỹ thuật không đúng")
            }
            return
        }

        if (step === 0) {
            stashCurrent = entry
            entry = ""
            step = 1
            return
        }

        if (step === 1) {
            stashNew = entry
            entry = ""
            step = 2
            return
        }

        const result = Maintenance.changePin(stashCurrent, stashNew, entry)
        entry = ""
        stashNew = ""

        if (result === Maintenance.PinAccepted) {
            clearSecrets()
            root.close()
            root.pinReplaced()
            return
        }

        errorText = describe(result)

        if (result === Maintenance.PinWrong || result === Maintenance.PinLocked) {
            // The current PIN itself was refused, so the whole change starts
            // over and the stash goes with it.
            clearSecrets()
            step = 0
        } else {
            // The current PIN was fine, so keep it and only ask for the new
            // one again. Dropping it here would send an empty current PIN on
            // the next attempt and count as a failed authentication.
            step = 1
        }
    }

    // Closes itself if the dialog is left standing on the panel.
    Timer {
        id: idleTimer
        interval: 60000
        onTriggered: root.cancel()
    }

    // Scrim. Also the barrier that keeps the interface behind inert: the
    // MouseArea accepts every press and does nothing with it.
    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.background, 0.88)

        MouseArea {
            anchors.fill: parent
            preventStealing: true
            onPressed: Maintenance.notifyActivity()
        }
    }

    Rectangle {
        id: panel
        width: 344
        height: 542
        anchors.centerIn: parent
        radius: 14
        color: Theme.surface
        border.width: 1
        border.color: Theme.alpha(Theme.accent, 0.35)

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 20
            width: parent.width - 40
            spacing: 0

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 9

                HmiIcon {
                    name: root.changing ? "key" : "lock"
                    tint: Theme.accent
                    width: 22
                    height: 22
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: root.changing ? qsTr("ĐỔI MÃ KỸ THUẬT") : qsTr("XÁC THỰC KỸ THUẬT")
                    color: Theme.textPrimary
                    font.pixelSize: Theme.fontBody
                    font.bold: true
                    font.letterSpacing: 1.6
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Item { width: 1; height: 12 }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                color: Theme.textSecondary
                font.pixelSize: Theme.fontMicro
                text: {
                    if (!root.changing)
                        return qsTr("Nhập mã kỹ thuật để tiếp tục")
                    if (root.step === 0)
                        return qsTr("Bước 1 / 3 — nhập mã hiện tại")
                    if (root.step === 1)
                        return qsTr("Bước 2 / 3 — nhập mã mới, 4 đến 8 chữ số")
                    return qsTr("Bước 3 / 3 — nhập lại mã mới")
                }
            }

            Item { width: 1; height: 16 }

            // Masked entry. One dot per digit, nothing else.
            Item {
                width: parent.width
                height: 34

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radius
                    color: Theme.alpha(Theme.background, 0.6)
                    border.width: 1
                    border.color: Theme.alpha(Theme.textSecondary, 0.25)
                }

                Row {
                    anchors.centerIn: parent
                    spacing: 12

                    Repeater {
                        model: root.entry.length

                        Rectangle {
                            width: 11
                            height: 11
                            radius: 5.5
                            color: Theme.textPrimary
                        }
                    }
                }

                Text {
                    visible: root.entry.length === 0
                    anchors.centerIn: parent
                    text: "– – – –"
                    color: Theme.alpha(Theme.textSecondary, 0.5)
                    font.pixelSize: Theme.fontLabel
                    font.letterSpacing: 2
                }
            }

            Item { width: 1; height: 8 }

            // One line reserved for feedback so the keypad never shifts.
            Item {
                width: parent.width
                height: 34

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    color: Theme.danger
                    font.pixelSize: Theme.fontMicro
                    text: {
                        if (root.blocked) {
                            return qsTr("Đã khóa nhập, thử lại sau %1 giây")
                                     .arg(Maintenance.lockoutSecondsRemaining)
                        }
                        if (root.errorText.length === 0)
                            return ""
                        if (root.purpose === "auth" && Maintenance.remainingAttempts < 3) {
                            return root.errorText + qsTr(" — còn %1 lần thử")
                                                      .arg(Maintenance.remainingAttempts)
                        }
                        return root.errorText
                    }
                }
            }

            NumericKeypad {
                anchors.horizontalCenter: parent.horizontalCenter
                acceptEnabled: root.canAccept
                enabled: !root.blocked
                opacity: root.blocked ? 0.35 : 1
                onDigitPressed: (digit) => root.appendDigit(digit)
                onBackspacePressed: root.removeDigit()
                onAccepted: root.submit()
            }
        }

        // Cancel sits away from the keypad so it is hard to hit by accident.
        Item {
            id: cancelButton
            width: parent.width - 40
            height: 52
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 16

            Rectangle {
                anchors.fill: parent
                radius: Theme.radius
                color: Theme.alpha(Theme.textSecondary, cancelPress.pressed ? 0.22 : 0.08)
                border.width: 1
                border.color: Theme.alpha(Theme.textSecondary, 0.22)
            }

            Text {
                anchors.centerIn: parent
                text: qsTr("HỦY")
                color: Theme.textSecondary
                font.pixelSize: Theme.fontLabel
                font.bold: true
                font.letterSpacing: 1.4
            }

            MouseArea {
                id: cancelPress
                anchors.fill: parent
                onClicked: root.cancel()
            }
        }
    }
}
