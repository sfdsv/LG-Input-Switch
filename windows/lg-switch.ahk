#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon
#Warn

; Ignore links and directories in place of LANHub's small control files.
ProfileEntry(path, directory := false) {
    attr := DllCall("GetFileAttributesW", "Str", path, "UInt")
    return attr != 0xFFFFFFFF && (attr & 0x410) = (directory ? 0x10 : 0)
}

NotifyLANHub(screen) {
    home := EnvGet("LANHUB_HOME")
    base := EnvGet("LOCALAPPDATA")
    roots := home != "" ? [home] : [base "\Programs\LANHub", base "\LANHub"]
    for root in roots {
        if !RegExMatch(root, "i)^[a-z]:\\") || !ProfileEntry(root, true)
            continue
        marker := root "\input-follow-lg"
        if !ProfileEntry(marker) || !ProfileEntry(root "\input-share.json")
            continue
        if FileGetSize(marker) > 64 || !(Trim(FileRead(marker, "UTF-8"), " `t`r`n") == "windows")
            continue
        dest := root "\input-target"
        if FileExist(dest) && !ProfileEntry(dest)
            return
        ; Create the temporary file on the same volume and atomically replace.
        buf := Buffer(520)
        if !DllCall("GetTempFileNameW", "Str", root, "Str", "LGK", "UInt", 0, "Ptr", buf, "UInt")
            return
        tmp := StrGet(buf, "UTF-16")
        try {
            FileAppend(screen, tmp, "UTF-8-RAW")
            DllCall("MoveFileExW", "Str", tmp, "Str", dest, "UInt", 1)
        } finally {
            if FileExist(tmp)
                FileDelete(tmp)
        }
        return
    }
}

; Display numbers are local to each PC. Run install.ps1 -Display N first.
SwitchLG(value) {
    exe := A_ScriptDir "\..\tools\winddc.exe"
    display := Trim(FileRead(A_ScriptDir "\display.local"), " `t`r`n")
    if !RegExMatch(display, "^[1-9][0-9]*$")
        throw Error("Invalid display.local")
    code := RunWait('"' exe '" --display ' display ' set input-alt ' value, A_ScriptDir, "Hide")
    ; A busy or unavailable LANHub profile must never change the DDC result.
    if code {
        try FileAppend(A_Now " winddc exit code " code "`n", A_ScriptDir "\errors.local")
    } else {
        try NotifyLANHub(value = 208 ? "mac" : "windows")
    }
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
