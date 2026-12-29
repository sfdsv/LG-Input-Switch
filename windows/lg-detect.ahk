#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon
#Warn All, StdOut
#Include lg-monitor.ahk

; Read-only. Keep diagnostics separate from the resident shortcut process.
ReadProbe() {
    try {
        requestedNumber := A_Args.Length ? A_Args[1] : ""
        pin := requestedNumber = "" ? MonitorConfig().serial : ""
        lg := DetectLG(pin, requestedNumber)
        FileAppend(lg.record "`n", "*")
    } catch Error as err {
        FileAppend(err.Message "`n", "**")
        ExitApp(1)
    }
}
ReadProbe()
