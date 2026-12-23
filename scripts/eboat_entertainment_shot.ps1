param(
    [ValidateSet("hub", "web")]
    [string]$Mode = "hub",
    [string]$OutFile = "d:\Projects\EBoatHMI\entertainment_hub_1024.png"
)

$exe = "d:\Projects\EBoatHMI\build\Desktop_Qt_6_11_2_MSVC2022_64bit_Debug\appEBoatHMI.exe"
$env:PATH = "C:\Qt\6.11.2\msvc2022_64\bin;$env:PATH"
$env:QML2_IMPORT_PATH = "C:\Qt\6.11.2\msvc2022_64\qml"
$env:QT_PLUGIN_PATH = "C:\Qt\6.11.2\msvc2022_64\plugins"
$env:QT_FORCE_STDERR_LOGGING = "1"

Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class EntShot {
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int cx, int cy, uint f);
    [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, int e);
    [DllImport("user32.dll")] public static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, int dwExtraInfo);
    public static readonly IntPtr TOPMOST = new IntPtr(-1);
    public static readonly IntPtr NOTOPMOST = new IntPtr(-2);
}
"@

function Click-At([IntPtr]$hwnd, [int]$x, [int]$y) {
    $r = New-Object EntShot+RECT
    [void][EntShot]::GetWindowRect($hwnd, [ref]$r)
    [EntShot]::SetWindowPos($hwnd, [EntShot]::TOPMOST, 20, 20, 0, 0, 0x0001) | Out-Null
    [EntShot]::SetForegroundWindow($hwnd) | Out-Null
    Start-Sleep -Milliseconds 200
    [System.Windows.Forms.Cursor]::Position = New-Object System.Drawing.Point(($r.L + $x), ($r.T + $y))
    Start-Sleep -Milliseconds 60
    [EntShot]::mouse_event(0x0002, 0, 0, 0, 0)
    [EntShot]::mouse_event(0x0004, 0, 0, 0, 0)
    [EntShot]::SetWindowPos($hwnd, [EntShot]::NOTOPMOST, 0, 0, 0, 0, 0x0001) | Out-Null
}

Stop-Process -Name appEBoatHMI -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 1
$proc = Start-Process -FilePath $exe -ArgumentList "--development" -PassThru -WorkingDirectory (Split-Path $exe)
try {
    $hwnd = [IntPtr]::Zero
    for ($i = 0; $i -lt 40; $i++) {
        Start-Sleep -Milliseconds 250
        $p = Get-Process -Id $proc.Id -ErrorAction SilentlyContinue
        if ($p -and $p.MainWindowHandle -ne [IntPtr]::Zero) { $hwnd = $p.MainWindowHandle; break }
    }
    if ($hwnd -eq [IntPtr]::Zero) { throw "No window" }

    [EntShot]::ShowWindow($hwnd, 9) | Out-Null
    [EntShot]::SetWindowPos($hwnd, [EntShot]::TOPMOST, 20, 20, 0, 0, 0x0001) | Out-Null
    Start-Sleep -Seconds 3

    # Dev shortcut: 5 = GIẢI TRÍ
    [EntShot]::SetForegroundWindow($hwnd) | Out-Null
    Start-Sleep -Milliseconds 200
    [EntShot]::keybd_event(0x35, 0, 0, 0)
    [EntShot]::keybd_event(0x35, 0, 0x0002, 0)
    Start-Sleep -Seconds 2

    if ($Mode -eq "web") {
        Click-At $hwnd 520 360
        Start-Sleep -Seconds 2
        Click-At $hwnd 520 360
        Start-Sleep -Seconds 16
    }

    $p2 = Get-Process -Id $proc.Id -ErrorAction SilentlyContinue
    if ($p2 -and $p2.MainWindowHandle -ne [IntPtr]::Zero) { $hwnd = $p2.MainWindowHandle }
    [EntShot]::ShowWindow($hwnd, 9) | Out-Null
    [EntShot]::SetWindowPos($hwnd, [EntShot]::TOPMOST, 20, 20, 0, 0, 0x0001) | Out-Null
    Start-Sleep -Milliseconds 400

    $r = New-Object EntShot+RECT
    [void][EntShot]::GetWindowRect($hwnd, [ref]$r)
    $w = $r.R - $r.L; $h = $r.B - $r.T
    if ($w -lt 200 -or $h -lt 200) { throw "Bad window size ${w}x${h}" }
    $bmp = New-Object System.Drawing.Bitmap $w, $h
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($r.L, $r.T, 0, 0, [System.Drawing.Size]::new($w, $h))
    $g.Dispose()
    $bmp.Save($OutFile, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    Write-Host "Saved $OutFile (${w}x${h})"
}
finally {
    Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
}
