param(
    [string]$Exe = "d:\Projects\EBoatHMI\build\Release\appEBoatHMI.exe",
    [string]$OutDir = "d:\Projects\EBoatHMI"
)

# Demo scenario cycle (telemetrymodel.cpp, 50 s): Drive 0-10, Shore 10-18,
# Solar 18-26, Drive+Solar 26-34, Unknown charge 34-42, Idle 42-50.
$shots = @(
    @{ At = 6;  Name = "energy_drive_1024.png" },
    @{ At = 14; Name = "energy_shore_1024.png" },
    @{ At = 30; Name = "energy_drive_solar_1024.png" },
    @{ At = 38; Name = "energy_unknown_1024.png" }
)

Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class EShot {
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
    [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X,Y; }
    [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int cx, int cy, uint f);
    [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, int e);
    public static readonly IntPtr TOPMOST = new IntPtr(-1);
    public static readonly IntPtr NOTOPMOST = new IntPtr(-2);
}
"@

function Get-ClientOrigin([IntPtr]$h) {
    $pt = New-Object EShot+POINT
    [void][EShot]::ClientToScreen($h, [ref]$pt)
    return $pt
}

Stop-Process -Name appEBoatHMI -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 600
$wd = Split-Path $Exe
$env:PATH = "$wd;C:\Qt\6.11.2\msvc2022_64\bin;" + $env:PATH
$proc = Start-Process -FilePath $Exe -ArgumentList "--development" -WorkingDirectory $wd -PassThru
$t0 = Get-Date

$hwnd = [IntPtr]::Zero
for ($i = 0; $i -lt 60; $i++) {
    Start-Sleep -Milliseconds 200
    $p = Get-Process -Id $proc.Id -ErrorAction SilentlyContinue
    if ($p -and $p.MainWindowHandle -ne [IntPtr]::Zero) { $hwnd = $p.MainWindowHandle; break }
}
if ($hwnd -eq [IntPtr]::Zero) { throw "No window" }

[EShot]::ShowWindow($hwnd, 9) | Out-Null
[EShot]::SetWindowPos($hwnd, [EShot]::TOPMOST, 20, 20, 0, 0, 0x0001) | Out-Null
[EShot]::SetForegroundWindow($hwnd) | Out-Null
Start-Sleep -Milliseconds 800

# Bottom nav: 6 buttons, index 2 = NĂNG LƯỢNG
$cr = New-Object EShot+RECT
[void][EShot]::GetClientRect($hwnd, [ref]$cr)
$cw = $cr.R; $ch = $cr.B
$btnW = [Math]::Floor(($cw - 2 * 12 - 5 * 6) / 6)
$startX = [Math]::Floor(($cw - (6 * $btnW + 5 * 6)) / 2)
$o = Get-ClientOrigin $hwnd
[System.Windows.Forms.Cursor]::Position = New-Object System.Drawing.Point(($o.X + $startX + 2 * ($btnW + 6) + [Math]::Floor($btnW / 2)), ($o.Y + $ch - 34))
Start-Sleep -Milliseconds 80
[EShot]::mouse_event(0x0002, 0, 0, 0, 0)
[EShot]::mouse_event(0x0004, 0, 0, 0, 0)
[System.Windows.Forms.Cursor]::Position = New-Object System.Drawing.Point(($o.X + $cw + 40), ($o.Y + 40))

foreach ($s in $shots) {
    $wait = $s.At - ((Get-Date) - $t0).TotalSeconds
    if ($wait -gt 0) { Start-Sleep -Milliseconds ([int]($wait * 1000)) }
    $o = Get-ClientOrigin $hwnd
    $bmp = New-Object System.Drawing.Bitmap $cw, $ch
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($o.X, $o.Y, 0, 0, (New-Object System.Drawing.Size($cw, $ch)))
    $path = Join-Path $OutDir $s.Name
    $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $bmp.Dispose()
    Write-Host "saved $path (${cw}x${ch})"
}

[EShot]::SetWindowPos($hwnd, [EShot]::NOTOPMOST, 0, 0, 0, 0, 0x0001) | Out-Null
