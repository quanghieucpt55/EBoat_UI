param(
    # Các bước cách nhau bởi ';': "x,y,delaySec" (click), "wait:<sec>" hoặc "shot:<file>"
    [string]$Steps = ""
)

$exe = "d:\Projects\EBoatHMI\build\Release\appEBoatHMI.exe"
$env:PATH = "d:\Projects\EBoatHMI\build\Release;C:\Qt\6.11.2\msvc2022_64\bin;$env:PATH"
$env:QT_FORCE_STDERR_LOGGING = "1"

Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class W32c {
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)]
    public struct POINT { public int X, Y; }
    [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr hWnd, out RECT r);
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr hWnd, ref POINT p);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hWnd, IntPtr after, int X, int Y, int cx, int cy, uint f);
    [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, uint d, int e);
}
"@

function Client-Origin([IntPtr]$h) {
    $p = New-Object W32c+POINT
    [void][W32c]::ClientToScreen($h, [ref]$p)
    return $p
}

$proc = Start-Process -FilePath $exe -ArgumentList "--development" -PassThru `
    -RedirectStandardError "d:\Projects\EBoatHMI\browser_test_stderr.log" `
    -RedirectStandardOutput "d:\Projects\EBoatHMI\browser_test_stdout.log"
try {
    $h = [IntPtr]::Zero
    for ($i = 0; $i -lt 60 -and $h -eq [IntPtr]::Zero; $i++) {
        Start-Sleep -Milliseconds 250
        $proc.Refresh()
        $h = $proc.MainWindowHandle
    }
    if ($h -eq [IntPtr]::Zero) { throw "Không tìm thấy cửa sổ" }
    [void][W32c]::SetWindowPos($h, [IntPtr](-1), 20, 20, 0, 0, 0x0041)
    Start-Sleep -Seconds 4

    foreach ($s in $Steps.Split(";")) {
        $o = Client-Origin $h
        if ($s.StartsWith("wait:")) {
            Start-Sleep -Milliseconds ([int]([double]$s.Substring(5) * 1000))
        } elseif ($s.StartsWith("shot:")) {
            $file = $s.Substring(5)
            $r = New-Object W32c+RECT
            [void][W32c]::GetClientRect($h, [ref]$r)
            $bmp = New-Object System.Drawing.Bitmap $r.Right, $r.Bottom
            $g = [System.Drawing.Graphics]::FromImage($bmp)
            $g.CopyFromScreen($o.X, $o.Y, 0, 0, [System.Drawing.Size]::new($r.Right, $r.Bottom))
            $g.Dispose()
            $bmp.Save($file, [System.Drawing.Imaging.ImageFormat]::Png)
            $bmp.Dispose()
            Write-Host "saved $file"
        } else {
            $parts = $s.Split(",")
            [void][W32c]::SetForegroundWindow($h)
            Start-Sleep -Milliseconds 150
            [System.Windows.Forms.Cursor]::Position = New-Object System.Drawing.Point(($o.X + [int]$parts[0]), ($o.Y + [int]$parts[1]))
            Start-Sleep -Milliseconds 80
            [W32c]::mouse_event(0x0002, 0, 0, 0, 0)
            [W32c]::mouse_event(0x0004, 0, 0, 0, 0)
            Start-Sleep -Milliseconds ([int]([double]$parts[2] * 1000))
        }
    }
}
finally {
    Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
}
