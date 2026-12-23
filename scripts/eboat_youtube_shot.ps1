param(
    [int]$WarmupSeconds = 10,
    [ValidateSet("online", "offline")]
    [string]$Mode = "online",
    [string]$OutFile = "d:\Projects\EBoatHMI\youtube_online_1024.png"
)

$exe = "d:\Projects\EBoatHMI\build\Desktop_Qt_6_11_2_MSVC2022_64bit_Debug\appEBoatHMI.exe"
$qtBin = "C:\Qt\6.11.2\msvc2022_64\bin"
$env:PATH = "$qtBin;$env:PATH"
$env:QT_FORCE_STDERR_LOGGING = "1"

Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class Win32 {
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left, Top, Right, Bottom; }
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);
    [DllImport("user32.dll")] public static extern void mouse_event(uint dwFlags, uint dx, uint dy, uint dwData, int dwExtraInfo);
    public const int SW_RESTORE = 9;
    public static readonly IntPtr HWND_TOPMOST = new IntPtr(-1);
    public static readonly IntPtr HWND_NOTOPMOST = new IntPtr(-2);
    public const uint SWP_NOSIZE = 0x0001;
    public const uint SWP_SHOWWINDOW = 0x0040;
    public const uint MOUSEEVENTF_LEFTDOWN = 0x0002;
    public const uint MOUSEEVENTF_LEFTUP = 0x0004;
}
"@

function Find-EboatWindow {
    $p = Get-Process -Name appEBoatHMI -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $p) { return [IntPtr]::Zero }
    return [IntPtr]$p.MainWindowHandle
}

function Click-Client([IntPtr]$hwnd, [int]$clientX, [int]$clientY) {
    $r = New-Object Win32+RECT
    [void][Win32]::GetWindowRect($hwnd, [ref]$r)
    $x = $r.Left + $clientX
    $y = $r.Top + $clientY
    [Win32]::SetWindowPos($hwnd, [Win32]::HWND_TOPMOST, 0, 0, 0, 0, [Win32]::SWP_NOSIZE -bor [Win32]::SWP_SHOWWINDOW) | Out-Null
    [Win32]::SetForegroundWindow($hwnd) | Out-Null
    Start-Sleep -Milliseconds 200
    [System.Windows.Forms.Cursor]::Position = New-Object System.Drawing.Point($x, $y)
    Start-Sleep -Milliseconds 80
    [Win32]::mouse_event([Win32]::MOUSEEVENTF_LEFTDOWN, 0, 0, 0, 0)
    [Win32]::mouse_event([Win32]::MOUSEEVENTF_LEFTUP, 0, 0, 0, 0)
    [Win32]::SetWindowPos($hwnd, [Win32]::HWND_NOTOPMOST, 0, 0, 0, 0, [Win32]::SWP_NOSIZE -bor [Win32]::SWP_SHOWWINDOW) | Out-Null
}

Add-Type -AssemblyName System.Windows.Forms

$proc = Start-Process -FilePath $exe -ArgumentList "--development" -PassThru
try {
    $hwnd = [IntPtr]::Zero
    for ($i = 0; $i -lt 40; $i++) {
        Start-Sleep -Milliseconds 250
        $hwnd = Find-EboatWindow
        if ($hwnd -ne [IntPtr]::Zero) { break }
    }
    if ($hwnd -eq [IntPtr]::Zero) { throw "Không tìm thấy cửa sổ EBoat HMI" }

    [Win32]::ShowWindow($hwnd, [Win32]::SW_RESTORE) | Out-Null
    [Win32]::SetWindowPos($hwnd, [Win32]::HWND_TOPMOST, 20, 20, 0, 0, [Win32]::SWP_NOSIZE -bor [Win32]::SWP_SHOWWINDOW) | Out-Null

    # Mạng mô phỏng: online khi (elapsed+15) mod 43 >= 8
    if ($Mode -eq "offline") {
        # Chụp trong cửa sổ mất mạng ~28–35 s (elapsed mô phỏng)
        Start-Sleep -Seconds 27
    } else {
        Start-Sleep -Seconds $WarmupSeconds
    }

    # Nút YOUTUBE / GIẢI TRÍ (index 4) — client ~767×730 @ 1024×768
    Click-Client $hwnd 767 730
    Start-Sleep -Seconds 2
    Click-Client $hwnd 767 730

    if ($Mode -eq "online") {
        Start-Sleep -Seconds 18
    } else {
        Start-Sleep -Seconds 1
    }

    $rect = New-Object Win32+RECT
    [void][Win32]::GetWindowRect($hwnd, [ref]$rect)
    $w = $rect.Right - $rect.Left
    $h = $rect.Bottom - $rect.Top
    $bmp = New-Object System.Drawing.Bitmap $w, $h
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($rect.Left, $rect.Top, 0, 0, [System.Drawing.Size]::new($w, $h))
    $g.Dispose()
    $dir = Split-Path $OutFile -Parent
    if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
    $bmp.Save($OutFile, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    Write-Host "Saved $OutFile (${w}x${h})"
}
finally {
    Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
}
