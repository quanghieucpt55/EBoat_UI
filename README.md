# EBoatHMI — Giao Diện Vận Hành Cano Điện

> **Nền tảng:** Qt 6.11 · Qt Quick / QML · C++17 · CMake 3.16+  
> **Màn hình mục tiêu:** YPC 1024 × 768 (4:3) — cũng hỗ trợ 1366 × 768 và 1920 × 1080  
> **Build tool:** MSVC 2022 64-bit (Windows 10/11)

---

## 1. Tổng Quan Dự Án

EBoatHMI là ứng dụng màn hình vận hành (HMI) cho cano điện, thiết kế theo phong cách **cockpit hàng hải cao cấp** (marine/automotive premium HMI). Giao diện bao gồm 5 trang chính:

| # | Trang | Mô tả |
|---|-------|--------|
| 0 | **VẬN HÀNH** | Dashboard chính — đồng hồ tốc độ, SOC pin, hình thuyền, thông số kỹ thuật |
| 1 | **BẢN ĐỒ** | Chartplotter giả lập — bản đồ, la bàn, GPS, tốc độ, hướng đi |
| 2 | **NĂNG LƯỢNG** | Quản lý năng lượng EV — SOC gauge, sơ đồ truyền động, tầm hoạt động |
| 3 | **CẢNH BÁO** | Quản lý cảnh báo hệ thống — danh sách sự kiện, tình trạng kết nối |
| 4 | **CÀI ĐẶT** | Cấu hình HMI — hiển thị, âm thanh, mô phỏng, kết nối, thông tin hệ thống |

---

## 2. Kiến Trúc & Cấu Trúc Thư Mục

```
EBoatHMI/
├── CMakeLists.txt              # Build config (Qt6, MSVC)
├── Main.qml                   # Application shell: status bar, nav, pages, maintenance overlay
├── main.cpp                   # Entry point — parse args, register singletons, run engine
├── appmode.h / appmode.cpp    # Singleton: kiosk vs development mode (C++)
├── maintenancemanager.h/.cpp  # Singleton: PIN auth, session, system power commands
├── telemetrymodel.h/.cpp      # Singleton: TelemetryModel — dữ liệu tàu + mô phỏng
│
├── assets/
│   ├── boat/boat_hero.png     # Ảnh thuyền 3D (hero image trên Dashboard)
│   └── logo/logo.png         # Logo ứng dụng (hiển thị ở status bar)
│
├── qml/
│   ├── Theme.qml             # Design tokens toàn cục (singleton)
│   ├── pages/
│   │   ├── DashboardPage.qml
│   │   ├── MapPage.qml
│   │   ├── EnergyPage.qml
│   │   ├── AlarmPage.qml
│   │   ├── SettingsPage.qml
│   │   └── MaintenancePage.qml  # Trang chẩn đoán kỹ thuật viên
│   ├── components/
│   │   ├── ArcGauge.qml         # Gauge tròn canvas — tốc độ, SOC, tầm hoạt động
│   │   ├── SpeedCluster.qml     # Cụm gauge tốc độ (Dashboard trái)
│   │   ├── EnergyCluster.qml    # Cụm gauge SOC (Dashboard phải, Energy trái)
│   │   ├── RangeCluster.qml     # Gauge tầm hoạt động (Energy phải)
│   │   ├── PowertrainVisual.qml # Sơ đồ PIN→BĐK→ĐỘNG CƠ với animation dòng điện
│   │   ├── EnergyStrip.qml      # Dải KPI thông số điện (Energy bottom)
│   │   ├── TelemetryStrip.qml   # Dải KPI thống kê (Dashboard bottom)
│   │   ├── BoatHero.qml         # Hiệu ứng thuyền + sóng nước + wake
│   │   ├── MapPlaceholder.qml   # Bản đồ giả lập canvas (grid, track, vessel icon)
│   │   ├── AlarmBanner.qml      # Banner cảnh báo nổi (all pages)
│   │   ├── ConnectionStatus.qml # Icon kết nối (BĐK/MH/GPS/4G/Cảnh báo)
│   │   ├── DriveSelector.qml    # Chọn số R/N/D
│   │   ├── HoldToUnlockArea.qml # Nhấn giữ logo để mở menu kỹ thuật viên
│   │   ├── HmiIcon.qml          # Icon vector nội bộ (Canvas-based)
│   │   ├── NavigationButton.qml # Nút điều hướng bottom nav bar
│   │   ├── StatusDot.qml        # Chấm trạng thái màu
│   │   ├── TechnicalPanel.qml   # Khung panel có tiêu đề
│   │   ├── ThinDivider.qml      # Đường kẻ phân cách mỏng
│   │   ├── MetricReadout.qml    # Hiển thị một chỉ số (label + value + unit)
│   │   ├── MetricCard.qml       # Card thông số
│   │   ├── NumericKeypad.qml    # Bàn phím số (nhập PIN)
│   │   ├── Panel.qml            # Panel nền có viền
│   │   ├── SectionLabel.qml     # Nhãn phân đoạn (uppercase, dim)
│   │   ├── StatusIndicator.qml  # Indicator đa trạng thái
│   │   ├── WaterWake.qml        # Hiệu ứng sóng nước
│   │   └── BatteryGauge.qml     # Gauge pin (legacy)
│   └── dialogs/
│       ├── MaintenanceOverlay.qml   # Điều phối toàn bộ luồng kỹ thuật viên
│       ├── MaintenanceMenu.qml      # Menu kỹ thuật viên (restart/windowed/exit/...)
│       ├── MaintenancePinDialog.qml # Dialog nhập PIN
│       └── ConfirmActionDialog.qml  # Dialog xác nhận 2 bước
│
├── deploy/
│   ├── EBoatHMI_Setup_v1.0.exe  # File cài đặt .exe độc lập (chuyển sang máy khác bấm chạy)
│   ├── EBoatHMI_v1.0_Portable.zip # File ZIP portable (giải nén dùng ngay, không cần cài đặt)
│   ├── EBoatHMI/                # Thư mục chạy độc lập (windeployqt + exe + WebEngine + vcruntime)
│   │   ├── appEBoatHMI.exe
│   │   ├── start_kiosk.bat      # Chạy chế độ kiosk fullscreen
│   │   ├── start_development.bat # Chạy chế độ cửa sổ (1024x768)
│   │   ├── setup_autostart.bat  # Cài tự khởi động cùng Windows
│   │   ├── remove_autostart.bat # Gỡ tự khởi động
│   │   └── README_HUONG_DAN.txt # Hướng dẫn sử dụng tiếng Việt
│   └── installer.iss            # Kịch bản đóng gói Inno Setup 6
│
└── tools/                       # Script PowerShell hỗ trợ dev
```

---

## 3. Dữ Liệu & Data Binding

### `TelemetryModel` (C++ Singleton, QML: `Telemetry`)

Mọi dữ liệu hiển thị đều đến từ singleton này. **Không hard-code giá trị trong QML.**

| Property | Kiểu | Mô tả |
|----------|------|--------|
| `speedKmh` | `double` | Tốc độ (km/h) |
| `rpm` | `double` | Vòng tua động cơ |
| `batteryPercent` | `double` | SOC pin (0–100%) |
| `batteryVoltage` | `double` | Điện áp pin (V) |
| `batteryCurrent` | `double` | Dòng pin (A) — âm = đang nạp, dương = đang xả |
| `power` | `double` | Công suất tức thời (kW) |
| `motorTemp` | `double` | Nhiệt độ động cơ (°C) |
| `controllerTemp` | `double` | Nhiệt độ bộ điều khiển (°C) |
| `headingDeg` | `double` | Hướng đi (độ, 0–360) |
| `latitude` | `double` | Vĩ độ GPS |
| `longitude` | `double` | Kinh độ GPS |
| `rangeKm` | `double` | Tầm hoạt động ước tính (km) |
| `alarmCount` | `int` | Số cảnh báo đang hoạt động |
| `activeAlarms` | `list` | Danh sách cảnh báo (`AlarmItem`) |
| `canConnected` | `bool` | Kết nối CAN bus |
| `gpsConnected` | `bool` | Kết nối GPS |
| `displayConnected` | `bool` | Kết nối màn hình HMI |
| `networkSignalLevel` | `int` | Cường độ 4G (0–4) |
| `simulated` | `bool` | Đang ở chế độ mô phỏng |

**Quy ước dấu `batteryCurrent`:**
- `< 0` → đang nạp (ĐANG NẠP / NGUỒN NGOÀI)
- `> 0` → đang xả (ĐANG XẢ)
- `= 0` → chờ (SẴN SÀNG)

### `AppMode` (C++ Singleton, QML: `AppMode`)

| Property | Mô tả |
|----------|--------|
| `kioskMode` | `true` nếu chạy ở chế độ kiosk (fullscreen panel) |
| `developmentMode` | `!kioskMode` |
| `systemPowerAllowed` | Cho phép lệnh tắt máy/khởi động lại |
| `escapeExitAllowed` | Phím Esc thoát fullscreen (chỉ dev mode) |
| `titleBarInMaintenance` | Hiện title bar khi windowed (dev + debug) |
| `modeName` | "KIOSK" hoặc "DEVELOPMENT" |
| `buildName` | "DEBUG" hoặc "RELEASE" |

### `Maintenance` (C++ Singleton)

Quản lý xác thực PIN kỹ thuật viên, session timeout, và các lệnh hệ thống.

---

## 4. Design System (`Theme.qml`)

### Màu sắc (semantic)

| Token | Hex/Mô tả | Dùng cho |
|-------|-----------|----------|
| `Theme.background` | `#050c14` (xanh đen) | Nền toàn màn hình |
| `Theme.surface` | `#0a1520` | Panel, nav bar |
| `Theme.panelAlt` | `#0d1c2e` | Status bar, surface alt |
| `Theme.accent` / `Theme.cyan` | `#00d4ff` | Tốc độ, điều hướng, active |
| `Theme.normal` / `Theme.green` | `#00e676` | Trạng thái tốt, pin ổn |
| `Theme.warning` / `Theme.amber` | `#ffab00` | Cảnh báo, gần ngưỡng |
| `Theme.danger` / `Theme.red` | `#ff1744` | Lỗi nghiêm trọng, pin < 20% |
| `Theme.textPrimary` | `#e8f4fd` | Chữ dữ liệu chính |
| `Theme.textSecondary` | `#5a7a96` | Nhãn, chữ phụ |

### Typography

| Token | Pixel | Dùng cho |
|-------|-------|----------|
| `Theme.fontDisplay` | 64px | Số hero lớn (tốc độ, SOC) |
| `Theme.fontTitle` | 22px | Tiêu đề trang |
| `Theme.fontBody` | 14px | Nội dung chính |
| `Theme.fontLabel` | 11px | Nhãn, đơn vị |
| `Theme.fontNano` | 9px | Siêu nhỏ |
| `Theme.fontFamily` | "Segoe UI" | Font toàn cục |

### Kích thước cố định

| Token | Giá trị | Mô tả |
|-------|---------|--------|
| `Theme.statusBarHeight` | 52px | Thanh trạng thái trên |
| `Theme.navBarHeight` | 56px | Thanh điều hướng dưới |
| `Theme.navButtonHeight` | 48px | Chiều cao nút nav |
| `Theme.radius` | 8px | Bo góc chuẩn |
| `Theme.spacing` | 16px | Spacing chuẩn |
| `Theme.animFast` | 200ms | Animation nhanh |

---

## 5. Build

### Yêu cầu

- Qt 6.10+ (tested với 6.11.2) với module `Quick` và `QuickControls2`
- MSVC 2022 64-bit (Visual Studio Build Tools)
- CMake 3.16+
- Windows 10/11

### Build Debug (development)

```powershell
# Mở Visual Studio Build Tools CMD, hoặc dùng vcvars64.bat
cmake -B build/Debug -S . -G "Ninja" -DCMAKE_BUILD_TYPE=Debug
cmake --build build/Debug --parallel
```

### Build Release (kiosk YPC)

```powershell
cmake -B build/Release -S . -G "Ninja" `
      -DCMAKE_BUILD_TYPE=Release `
      -DEBOATHMI_PRODUCTION_MODE=ON
cmake --build build/Release --parallel
```

`EBOATHMI_PRODUCTION_MODE=ON` → define `EBOATHMI_KIOSK_DEFAULT` → mặc định fullscreen kiosk khi chạy không có argument.

### Đóng gói cho YPC

```powershell
windeployqt --qmldir qml build/Release/appEBoatHMI.exe
# Copy thêm vcruntime140.dll, msvcp140.dll vào cùng thư mục nếu cần
```

---

## 6. Chế Độ Chạy

### Development mode (cửa sổ 1024×768)

```batch
appEBoatHMI.exe --development
# hoặc dùng start_dev.bat
```

### Kiosk mode (fullscreen, không title bar)

```batch
appEBoatHMI.exe --kiosk
# hoặc dùng start_kiosk.bat
# hoặc build với EBOATHMI_PRODUCTION_MODE=ON → mặc định là kiosk
```

### Chuyển sang cửa sổ (từ kiosk, dành cho kỹ thuật viên)

1. **Nhấn giữ logo** "Cano Điện" ở góc trên trái ~2 giây
2. Nhập **PIN kỹ thuật viên** (mặc định: `1234` — đổi ngay sau lần đầu)
3. Chọn **"CHUYỂN VỀ CỬA SỔ"** trong menu
4. Cửa sổ thu nhỏ về 1024×768 có title bar → có thể truy cập taskbar/desktop
5. Để quay lại: mở menu → **"QUAY LẠI VẬN HÀNH"**

---

## 7. Trang Kỹ Thuật Viên (Menu Bảo Trì)

Truy cập bằng cách nhấn giữ logo. Các chức năng:

| Mục | Mô tả |
|-----|--------|
| TRANG CHẨN ĐOÁN | Xem log, trạng thái CAN/GPS/4G, phiên bản |
| CHUYỂN VỀ CỬA SỔ | Thu nhỏ HMI để dùng Windows |
| THOÁT VỀ WINDOWS | Đóng ứng dụng (xác nhận 2 lần) |
| KHỞI ĐỘNG LẠI MÁY | Reboot (chỉ khi `--allow-system-power`) |
| TẮT MÁY | Shutdown (chỉ khi `--allow-system-power`) |
| ĐỔI MÃ KỸ THUẬT | Thay PIN (bắt buộc đổi PIN mặc định `1234`) |

**Session:** Tự động hết hạn sau 5 phút không hoạt động. Khi windowed mode, idle 2 phút sẽ hỏi có muốn quay lại kiosk không.

---

## 8. Các Component Quan Trọng

### `ArcGauge.qml`

Gauge tròn dùng Canvas HTML5-style. Các property:

```qml
ArcGauge {
    value: Telemetry.speedKmh    // giá trị hiện tại
    minValue: 0                  // min
    maxValue: 50                 // max
    progressColor: Theme.accent  // màu arc active
    trackColor: "#1a2a3a"        // màu arc nền
    thickness: 14                // độ dày arc (px)
    tickCount: 7                 // số vạch chia
    // Giá trị hiển thị và label xử lý bên ngoài component
}
```

**Lưu ý kỹ thuật:** Track vẽ bằng **filled donut path** (không phải stroke) để tránh artifact ở hai đầu arc. Progress dùng stroke với `lineCap="round"`.

### `PowertrainVisual.qml`

Sơ đồ PIN → BỘ ĐIỀU KHIỂN → ĐỘNG CƠ với:
- Animation hạt (particle) chuyển động theo chiều nạp/xả
- Icon kỹ thuật vẽ bằng Canvas
- Hiển thị công suất tức thời
- Nhãn "NGUỒN NGOÀI" khi đang nạp

### `MaintenanceOverlay.qml`

Điều phối toàn bộ luồng technician:
```
HoldToUnlock → PIN Dialog → Menu → Confirm Dialog
                                 → Windowed Mode
                                 → Diagnostic Overlay
                                 → Return Prompt (idle timeout)
```

---

## 9. Vấn Đề Đã Xử Lý & Ghi Chú Quan Trọng

### Quy ước dấu `batteryCurrent`
- **`EnergyCluster.qml`, `PowertrainVisual.qml`, `EnergyStrip.qml`** đều dùng: âm = nạp, dương = xả.
- Nếu sửa logic liên quan đến sạc/xả, cần nhất quán quy ước này.

### Chế độ kiosk không kích hoạt (đã fix)
- **Nguyên nhân:** Build Release mà không có `-DEBOATHMI_PRODUCTION_MODE=ON`.
- **Fix:** Thêm flag này vào cmake configure cho Release build.

### Windowed mode vẫn fullscreen (đã fix)
- **Nguyên nhân 1:** Production Release giữ `FramelessWindowHint` khi windowed → trông như fullscreen.
- **Nguyên nhân 2:** Race condition — set `Window.Hidden` rồi ngay lập tức set `Window.Windowed`, OS chưa kịp xử lý.
- **Fix:** Dùng Timer 150ms để delay transition + luôn bỏ `FramelessWindowHint` ở windowed mode.

### ArcGauge bị vát góc (đã fix)
- **Nguyên nhân:** Track vẽ bằng `ctx.stroke()` với `lineCap="butt"` tạo đường cắt phẳng ở 2 đầu.
- **Fix:** Vẽ track bằng **filled annular sector** (donut): `outerArc + innerArc ngược + closePath + fill`.

### MaintenanceManager log capture
- `MaintenanceManager::installLogCapture()` có thể che QML errors khi debug.
- Nếu app crash không rõ lý do, thử comment out dòng này trong `main.cpp`.

### Deploy & Đóng gói chuyển sang máy khác
- **File Setup `.exe`:** `deploy/EBoatHMI_Setup_v1.0.exe` (chỉ cần gửi file này sang máy khác, bấm cài đặt/chạy).
- **File Portable `.zip`:** `deploy/EBoatHMI_v1.0_Portable.zip` (giải nén ra là chạy ngay, không cần cài đặt).
- **Thư mục chạy trực tiếp:** `deploy/EBoatHMI/`
  + Chạy Kiosk: `start_kiosk.bat` (hoặc chạy trực tiếp `appEBoatHMI.exe`).
  + Chạy Cửa sổ: `start_development.bat`.
  + Tự khởi động cùng Windows: `setup_autostart.bat`.
  + Hủy tự khởi động: `remove_autostart.bat`.

---

## 10. Roadmap / Việc Chưa Làm

- [ ] Kết nối dữ liệu thực từ CAN bus (hiện đang dùng `TelemetryModel` mô phỏng)
- [ ] Kết nối GPS thực (NMEA 0183 / NMEA 2000)
- [ ] Kết nối 4G modem thực
- [ ] Bản đồ thực (OpenCPN tiles hoặc tích hợp QtLocation)
- [ ] Lưu log cảnh báo ra file / gửi qua 4G
- [ ] OTA update firmware

---

## 11. Thông Tin Phát Triển

- **Dự án bắt đầu:** 2026
- **Framework:** Qt 6.11.2 Quick / QML
- **IDE phát triển:** Qt Creator + Cursor AI
- **Target hardware:** YPC marine display panel (1024×768, Windows 10)
- **Version hiện tại:** v1.0.0

---

*README này được tạo tự động để hỗ trợ tiếp tục phát triển dù có thay đổi công cụ AI.*
