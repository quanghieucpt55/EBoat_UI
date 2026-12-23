pragma ComponentBehavior: Bound

import QtQuick
import EBoatHMI

/*!
    Coordinates the whole technician flow so the application shell does not
    have to know about it: hold gesture, PIN entry, menu, confirmations and
    the idle prompt that sends an unattended panel back to the operator view.

    The shell only needs \c requestUnlock(), \c busy, and the two signals
    that ask it to change window mode.
*/
Item {
    id: root

    /*! True while the diagnostic overlay is showing inside the fullscreen window. */
    property bool diagnosticActive: false

    /*! True while the window has actually been switched to windowed mode. */
    property bool windowedModeActive: false

    readonly property bool busy: pinDialog.open || menu.open
                                 || actionConfirm.open || returnPrompt.open

    /*! Ask the shell to show the diagnostic page overlay (no window-mode change). */
    signal showDiagnosticRequested()

    /*! Ask the shell to exit fullscreen and switch to a normal 1024×768 window. */
    signal switchToWindowedRequested()

    /*! Ask the shell to return from windowed mode back to kiosk fullscreen. */
    signal returnToOperationRequested()

    property var pendingAction: null

    anchors.fill: parent
    visible: busy

    // ------------------------------------------------------------- entry
    function requestUnlock() {
        if (busy)
            return
        // The hold gesture always asks for the PIN, even if a session from
        // an earlier visit happens to still be open.
        pinDialog.start("auth")
    }

    /*! Used by the maintenance page, where a live session is enough. */
    function requestMenu() {
        if (busy)
            return
        if (Maintenance.authenticated)
            openMenu("")
        else
            pinDialog.start("auth")
    }

    function forceClose() {
        pinDialog.close()
        actionConfirm.close()
        returnPrompt.close()
        menu.open = false
        menu.noticeText = ""
        pendingAction = null
    }

    function pingActivity() {
        Maintenance.notifyActivity()
        // The idle-return timer only matters when the window is actually
        // windowed and exposed to the desktop. Diagnostic overlay stays
        // inside fullscreen, so a long idle there is harmless.
        if (root.windowedModeActive)
            maintenanceIdle.restart()
    }

    function openMenu(notice, isWarning) {
        menu.noticeText = notice !== undefined ? notice : ""
        menu.noticeIsWarning = isWarning === true
        menu.open = true
    }

    function ask(config, action) {
        pendingAction = action
        actionConfirm.request(config)
    }

    // -------------------------------------------------------- action results
    function reportActionResult(result, performedText, simulatedText) {
        switch (result) {
        case Maintenance.Performed:
            openMenu(performedText, false)
            break
        case Maintenance.Simulated:
            openMenu(simulatedText, true)
            break
        case Maintenance.Denied:
            openMenu(qsTr("Phiên xác thực đã hết hạn, hãy xác thực lại."), true)
            break
        default:
            openMenu(qsTr("Không thực hiện được yêu cầu. Ứng dụng vẫn đang chạy."), true)
            break
        }
    }

    // A session is only proof for as long as it lasts; if it runs out the
    // menu has to disappear with it.
    Connections {
        target: Maintenance

        function onAuthenticatedChanged() {
            if (!Maintenance.authenticated) {
                menu.open = false
                actionConfirm.close()
                root.pendingAction = null
            }
        }
    }

    Timer {
        id: maintenanceIdle
        interval: 120000
        // Only count down when the window is in windowed mode and the panel
        // is exposed to the desktop. Diagnostic overlay inside fullscreen
        // does not need this safety net.
        running: root.windowedModeActive && !returnPrompt.open
        onTriggered: {
            if (actionConfirm.open || pinDialog.open)
                return
            returnPrompt.request({
                title: qsTr("KẾT THÚC CHẾ ĐỘ BẢO TRÌ?"),
                message: qsTr("Không có thao tác nào trong 2 phút. Quay lại chế độ kiosk?"),
                confirmText: qsTr("QUAY LẠI KIOSK"),
                cancelText: qsTr("Ở LẠI"),
                autoConfirmSeconds: 15
            })
        }
    }

    MaintenancePinDialog {
        id: pinDialog
        anchors.fill: parent

        onAuthenticated: {
            if (Maintenance.factoryPinInUse) {
                root.openMenu(qsTr("Đăng nhập lần đầu: hãy đổi mã kỹ thuật ngay."), true)
            } else {
                root.openMenu("")
            }
        }

        onPinReplaced: {
            menu.open = false
            // The new secret has to be proven once before the menu returns.
            pinDialog.start("auth")
        }

        onDismissed: {
            if (!Maintenance.authenticated)
                root.forceClose()
        }
    }

    MaintenanceMenu {
        id: menu
        anchors.fill: parent

        onCloseRequested: {
            menu.open = false
            menu.noticeText = ""
            // End the session only when the app is neither in diagnostic
            // overlay mode nor in windowed mode (i.e. operator just unlocked,
            // looked at the menu and decided to dismiss it without doing anything).
            if (!root.diagnosticActive && !root.windowedModeActive)
                Maintenance.endSession()
        }

        onRestartAppRequested: {
            menu.open = false
            root.ask({
                title: qsTr("KHỞI ĐỘNG LẠI ỨNG DỤNG"),
                message: qsTr("Chạy lại EBoatHMI với đúng tham số hiện tại? Tiến trình cũ chỉ đóng sau khi tiến trình mới khởi chạy thành công."),
                confirmText: qsTr("KHỞI ĐỘNG LẠI")
            }, function() {
                const result = Maintenance.restartApplication()
                root.reportActionResult(result,
                                        qsTr("Đã khởi chạy tiến trình mới, đang đóng tiến trình hiện tại."),
                                        "")
            })
        }

        onDiagnosticRequested: {
            menu.open = false
            menu.noticeText = ""
            root.showDiagnosticRequested()
        }

        onSwitchToWindowedRequested: {
            menu.open = false
            menu.noticeText = ""
            root.switchToWindowedRequested()
        }

        onExitRequested: {
            menu.open = false
            root.ask({
                title: qsTr("THOÁT VỀ WINDOWS"),
                message: qsTr("Thoát EBoatHMI và trở về Windows?"),
                confirmText: qsTr("THOÁT"),
                stepCount: 2,
                destructive: true,
                secondTitle: qsTr("XÁC NHẬN LẦN HAI"),
                secondMessage: qsTr("Thoát EBoatHMI và trở về Windows? Màn hình vận hành sẽ không còn hiển thị."),
                secondConfirmText: qsTr("THOÁT NGAY")
            }, function() {
                // Mo desktop truoc khi dong app de tranh man hinh den o che do kiosk.
                AppMode.ensureDesktopShell()
                const result = Maintenance.exitApplication()
                root.reportActionResult(result, qsTr("Đang thoát về Windows."), "")
            })
        }

        onRebootRequested: {
            menu.open = false
            root.ask({
                title: qsTr("KHỞI ĐỘNG LẠI MÁY"),
                message: qsTr("Khởi động lại toàn bộ máy tính của panel? Màn hình vận hành sẽ mất trong lúc máy khởi động."),
                confirmText: qsTr("KHỞI ĐỘNG LẠI"),
                stepCount: 2,
                destructive: true,
                secondTitle: qsTr("XÁC NHẬN LẦN HAI"),
                secondMessage: qsTr("Xác nhận khởi động lại máy ngay bây giờ?"),
                secondConfirmText: qsTr("KHỞI ĐỘNG LẠI NGAY")
            }, function() {
                const result = Maintenance.rebootMachine()
                root.reportActionResult(result,
                                        qsTr("Máy sẽ khởi động lại ngay."),
                                        qsTr("Chỉ mô phỏng. Lệnh nguồn hệ thống bị vô hiệu ngoài chế độ kiosk."))
            })
        }

        onShutdownRequested: {
            menu.open = false
            root.ask({
                title: qsTr("TẮT MÁY"),
                message: qsTr("Tắt toàn bộ máy tính của panel? Cần bật lại bằng tay tại chỗ."),
                confirmText: qsTr("TẮT MÁY"),
                stepCount: 2,
                destructive: true,
                secondTitle: qsTr("XÁC NHẬN LẦN HAI"),
                secondMessage: qsTr("Xác nhận tắt máy ngay bây giờ?"),
                secondConfirmText: qsTr("TẮT NGAY")
            }, function() {
                const result = Maintenance.shutdownMachine()
                root.reportActionResult(result,
                                        qsTr("Máy sẽ tắt ngay."),
                                        qsTr("Chỉ mô phỏng. Lệnh nguồn hệ thống bị vô hiệu ngoài chế độ kiosk."))
            })
        }

        onChangePinRequested: {
            menu.open = false
            pinDialog.start("change")
        }
    }

    ConfirmActionDialog {
        id: actionConfirm
        anchors.fill: parent

        onAccepted: {
            const action = root.pendingAction
            root.pendingAction = null
            if (action)
                action()
        }

        onRejected: {
            root.pendingAction = null
            root.openMenu("")
        }
    }

    ConfirmActionDialog {
        id: returnPrompt
        anchors.fill: parent

        onAccepted: root.returnToOperationRequested()
        onRejected: maintenanceIdle.restart()
    }
}
