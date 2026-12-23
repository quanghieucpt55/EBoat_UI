param([int]$X, [int]$Y, [string]$Shot = "")

Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class W32k {
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
    [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, uint d, int e);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int X, int Y, int cx, int cy, uint f);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
}
"@

$p = Get-Process appEBoatHMI -ErrorAction Stop | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
$h = $p.MainWindowHandle
if ([W32k]::IsIconic($h)) {
    [void][W32k]::ShowWindow($h, 9)
    Start-Sleep -Milliseconds 600
}
$cr = New-Object W32k+RECT
[void][W32k]::GetClientRect($h, [ref]$cr)
if ($cr.Right -lt 100 -or $cr.Bottom -lt 100 -or [W32k]::IsIconic($h)) {
    throw "EBoat HMI window is not visible - skipping mouse input"
}
$o = New-Object W32k+POINT
[void][W32k]::ClientToScreen($h, [ref]$o)
[void][W32k]::SetWindowPos($h, [IntPtr](-1), 0, 0, 0, 0, 0x0043)
[void][W32k]::SetForegroundWindow($h)
Start-Sleep -Milliseconds 300
[System.Windows.Forms.Cursor]::Position = New-Object System.Drawing.Point(($o.X + $X), ($o.Y + $Y))
Start-Sleep -Milliseconds 120
[W32k]::mouse_event(0x0002, 0, 0, 0, 0)
Start-Sleep -Milliseconds 60
[W32k]::mouse_event(0x0004, 0, 0, 0, 0)

if ($Shot) {
    Start-Sleep -Milliseconds 800
    $r = New-Object W32k+RECT
    [void][W32k]::GetClientRect($h, [ref]$r)
    $bmp = New-Object System.Drawing.Bitmap $r.Right, $r.Bottom
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($o.X, $o.Y, 0, 0, [System.Drawing.Size]::new($r.Right, $r.Bottom))
    $g.Dispose(); $bmp.Save($Shot); $bmp.Dispose()
    Write-Host "saved $Shot"
}
