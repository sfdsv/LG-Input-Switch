#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon
#Warn All, StdOut
#Include lg-monitor.ahk

; Ignore links and directories in place of LANHub's small control files.
ProfileEntry(path, directory := false) {
    attr := DllCall("GetFileAttributesW", "Str", path, "UInt")
    return attr != 0xFFFFFFFF && (attr & 0x410) = (directory ? 0x10 : 0)
}

HubRoot() {
    home := EnvGet("LANHUB_HOME")
    base := EnvGet("LOCALAPPDATA")
    roots := home != "" ? [home] : [base "\Programs\LANHub", base "\LANHub"]
    first := ""
    for root in roots {
        if !RegExMatch(root, "i)^[a-z]:\\") || !ProfileEntry(root, true)
            continue
        if ProfileEntry(root "\input-follow-lg")
            return root
        if first = ""
            first := root
    }
    return first
}

ControlLine(root, controlName) {
    if root = "" || !FileExist(root "\" controlName)
        return ""
    path := root "\" controlName
    if !ProfileEntry(path) || FileGetSize(path) > 128
        return "invalid"
    line := Trim(FileRead(path, "UTF-8"), " `t`r`n")
    return line != "" ? line : "invalid"
}

WriteControl(root, controlName, value) {
    if root = ""
        return
    dest := root "\" controlName
    if FileExist(dest) && !ProfileEntry(dest)
        return
    if value = "" {
        if ProfileEntry(dest)
            FileDelete(dest)
        return
    }
    buf := Buffer(520)
    if !DllCall("GetTempFileNameW", "Str", root, "Str", "LGK", "UInt", 0, "Ptr", buf, "UInt")
        return
    tmp := StrGet(buf, "UTF-16")
    try {
        FileAppend(value, tmp, "UTF-8-RAW")
        DllCall("MoveFileExW", "Str", tmp, "Str", dest, "UInt", 1)
    } finally {
        if FileExist(tmp)
            FileDelete(tmp)
    }
}

NotifyLANHub(root, screen, record) {
    if root = "" || !ProfileEntry(root "\input-share.json")
        return
    if ControlLine(root, "input-follow-lg") == "windows" && ControlLine(root, "input-lg-local") == record
        WriteControl(root, "input-target", screen)
}

ResolvePorts(lg, cfg, override, peer) {
    own := lg.port
    localKnown := own = "dp1" || own = "hdmi1" || own = "hdmi2"
    if own = "hdmi" {
        if RegExMatch(override, "^([A-Z0-9._-]+) (hdmi[12])$", &m) && m[1] == lg.serial {
            own := m[2]
            localKnown := true
        } else if override = "" && RegExMatch(cfg.windows, "^hdmi[12]$")
            own := cfg.windows
        else
            own := "unknown"
    }
    other := "unknown"
    confirmed := false
    if RegExMatch(peer, "^([A-Z0-9._-]+) (dp1|hdmi[12]) (edid|manual)$", &m) && m[1] == lg.serial {
        if m[2] = "dp1" && m[3] != "edid"
            throw Error("Invalid peer port")
        other := m[2]
        confirmed := true
    } else if peer == lg.serial " hdmi unknown" && RegExMatch(cfg.mac, "^hdmi[12]$")
        other := cfg.mac
    else if peer = "" && cfg.mac != "auto"
        other := cfg.mac
    if other = own
        throw Error("Conflicting LG ports")
    return {mac: other, windows: own, linked: confirmed && localKnown}
}

ReadLocal(root) {
    try {
        cfg := MonitorConfig()
        if cfg.serial = "" && !FileExist(A_ScriptDir "\display.local")
            throw Error("Please run install.ps1 -Auto before switching")
        lg := DetectLG(cfg.serial)
    } catch Error as err {
        try WriteControl(root, "input-lg-local", "")
        throw err
    }
    try WriteControl(root, "input-lg-local", lg.record)
    return {monitor: lg, config: cfg}
}

Refresh(*) {
    try ReadLocal(HubRoot())
}

TopologyChanged(*) {
    SetTimer(Refresh, -1500)
}

SwitchLG(screen) {
    Critical("On")
    try {
        root := HubRoot()
        info := ReadLocal(root)
        ports := ResolvePorts(info.monitor, info.config, ControlLine(root, "input-lg-override"), ControlLine(root, "input-lg-peer"))
        values := Map("dp1", 208, "hdmi1", 144, "hdmi2", 145)
        port := screen = "mac" ? ports.mac : ports.windows
        if !values.Has(port)
            throw Error("Unknown LG port. Calibrate the HDMI socket first.")
        exe := A_ScriptDir "\..\tools\winddc.exe"
        code := RunWait('"' exe '" --display ' info.monitor.display ' set input-alt ' values[port], A_ScriptDir, "Hide")
        if code {
            try FileAppend(A_Now " winddc exit code " code "`n", A_ScriptDir "\errors.local")
        } else if ports.linked {
            try NotifyLANHub(root, screen, info.monitor.record)
        }
        return code
    } catch Error as err {
        try FileAppend(A_Now " " err.Message "`n", A_ScriptDir "\errors.local")
        return 3
    } finally {
        Critical("Off")
    }
}

if A_Args.Length {
    if A_Args.Length = 1 && A_Args[1] = "stop"
        ExitApp(0)
    if A_Args.Length != 1 || (A_Args[1] != "mac" && A_Args[1] != "windows")
        ExitApp(2)
    ExitApp(SwitchLG(A_Args[1]))
}

OnMessage(0x007E, TopologyChanged) ; WM_DISPLAYCHANGE
OnMessage(0x0219, TopologyChanged) ; WM_DEVICECHANGE
SetTimer(Refresh, -100)

^!1::SwitchLG("mac")
^!2::SwitchLG("windows")
