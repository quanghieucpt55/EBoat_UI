' Chay .cmd/.bat an (khong hien cua so CMD).
' Usage: wscript.exe //nologo //B run_hidden.vbs C:\path\script.cmd
Option Explicit
If WScript.Arguments.Count < 1 Then WScript.Quit 1

Dim sh, scriptPath, i, extra, cmdline
Set sh = CreateObject("WScript.Shell")
scriptPath = WScript.Arguments(0)
extra = ""
For i = 1 To WScript.Arguments.Count - 1
  extra = extra & " " & WScript.Arguments(i)
Next

cmdline = "cmd.exe /c call """ & scriptPath & """" & extra
' 0 = an cua so, True = doi script xong
sh.Run cmdline, 0, True
WScript.Quit 0
