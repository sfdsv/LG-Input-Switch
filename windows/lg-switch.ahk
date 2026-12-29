#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon
#Warn

; Display numbers are local to each PC. Run install.ps1 -Display N first.
SwitchLG(value) {
    exe := A_ScriptDir "\..\tools\winddc.exe"
    display := Trim(FileRead(A_ScriptDir "\display.local"), " `t`r`n")
    if !RegExMatch(display, "^[1-9][0-9]*$")
        throw Error("Invalid display.local")
    code := RunWait('"' exe '" --display ' display ' set input-alt ' value, A_ScriptDir, "Hide")
    if code
        FileAppend(A_Now " winddc exit code " code "`n", A_ScriptDir "\errors.local")
    return code
}

if A_Args.Length {
    if A_Args.Length = 1 && A_Args[1] = "stop"
        ExitApp(0)
    if A_Args.Length != 1 || (A_Args[1] != "mac" && A_Args[1] != "windows")
        ExitApp(2)
    ExitApp(SwitchLG(A_Args[1] = "mac" ? 208 : 144))
}

^!1::SwitchLG(208)
^!2::SwitchLG(144)
