' Winlogon Shell an: mo EBoat HMI, khong hien cua so CMD.
' Khi app thoat -> goi EBoatOpenDesktop (cung chay an qua task).
Option Explicit

Dim sh, fso, dir, exe
Set sh = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")

dir = fso.GetParentFolderName(WScript.ScriptFullName)
If Right(dir, 1) <> "\" Then dir = dir & "\"
sh.CurrentDirectory = dir

Dim env
Set env = sh.Environment("PROCESS")
env("PATH") = dir & ";" & env("PATH")
env("QTWEBENGINE_CHROMIUM_FLAGS") = "--enable-gpu-rasterization --enable-zero-copy --ignore-gpu-blocklist --enable-features=CanvasOopRasterization"

exe = dir & "appEBoatHMI.exe"
If fso.FileExists(exe) Then
  ' 1 = hien cua so GUI app; True = doi den khi app thoat
  sh.Run """" & exe & """ --ypc", 1, True
Else
  sh.Run "schtasks /Run /TN EBoatOpenDesktop", 0, False
  WScript.Quit 1
End If

' App da thoat: mo desktop day du (task chay an)
sh.Run "schtasks /Run /TN EBoatOpenDesktop", 0, False
WScript.Quit 0
