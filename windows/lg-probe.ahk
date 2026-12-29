; winddc numbers are NOT necessarily the trailing digits in \\.\DISPLAYn.
; Match the GDI name in its list to the active display interface, then WMI.
DDCList() {
    name := "ddc-" DllCall("GetCurrentProcessId") "-" Random(100000, 999999) ".local"
    path := A_ScriptDir "\" name
    try {
        code := RunWait('"' A_ComSpec '" /d /q /c ..\tools\winddc.exe display list >' name, A_ScriptDir, "Hide")
        if code || FileGetSize(path) > 65536
            throw Error("winddc display list failed")
        return FileRead(path)
    } finally {
        if FileExist(path)
            FileDelete(path)
    }
}

Interfaces(device) {
    ids := []
    ; DISPLAY_DEVICEW is 840 bytes. Its DeviceID starts at byte 328.
    Loop 64 {
        dd := Buffer(840, 0)
        NumPut("UInt", dd.Size, dd)
        if !DllCall("EnumDisplayDevicesW", "Str", device, "UInt", A_Index-1, "Ptr", dd, "UInt", 1)
            break
        if !(NumGet(dd, 324, "UInt") & 1)
            continue
        path := StrGet(dd.Ptr + 328, 128, "UTF-16")
        if RegExMatch(path, "i)DISPLAY#([A-Z0-9]+)#([^#]+)#", &m)
            ids.Push(StrUpper("DISPLAY\" m[1] "\" m[2]))
    }
    return ids
}

MonitorRows() {
    wmi := ComObjGet("winmgmts:\\.\root\wmi")
    rows := []
    tech := Map()
    for info in wmi.ExecQuery("SELECT * FROM WmiMonitorConnectionParams WHERE Active = TRUE")
        tech[info.InstanceName] := info.VideoOutputTechnology
    for item in wmi.ExecQuery("SELECT * FROM WmiMonitorID WHERE Active = TRUE") {
        if !RegExMatch(item.InstanceName, "i)^(DISPLAY\\GSM[0-9A-F]{4}\\.+)_\d+$", &m)
            continue
        serial := ""
        for byte in item.SerialNumberID {
            if !byte
                break
            serial .= Chr(byte)
        }
        instance := StrUpper(m[1])
        edid := RegRead("HKLM\SYSTEM\CurrentControlSet\Enum\" instance "\Device Parameters", "EDID", "")
        rows.Push({id: instance, serial: serial, tech: tech.Get(item.InstanceName, -1), edid: edid})
    }
    return rows
}
