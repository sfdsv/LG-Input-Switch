#Include lg-probe.ahk

SerialID(text) {
    text := StrUpper(RegExReplace(text, "\s"))
    return RegExMatch(text, "^(?!0+$)[A-Z0-9][A-Z0-9._-]{0,63}$") ? text : ""
}

; Accept a root HDMI CEC physical address only in a well-formed HDMI VSDB.
; A laptop socket number, WMI UID and the current VCP reading are not inputs.
HDMIAddress(edid) {
    if !RegExMatch(edid, "i)^00FFFFFFFFFFFF001E6D[0-9A-F]+$") || Mod(StrLen(edid), 256)
        return ""
    n := EDIDByte(edid, 126)
    if !n || n > 8 || StrLen(edid) != 256 * (1 + n)
        return ""
    found := ""
    Loop n + 1 {
        page := SubStr(edid, 256 * (A_Index - 1) + 1, 256)
        sum := 0
        Loop 128
            sum += EDIDByte(page, A_Index - 1)
        if Mod(sum, 256)
            return ""
        if A_Index = 1 || EDIDByte(page, 0) != 2
            continue
        end := EDIDByte(page, 2)
        if end > 127 || end < 4
            return ""
        pos := 4
        while pos < end {
            tag := EDIDByte(page, pos)
            size := tag & 31
            if pos + size >= end
                return ""
            if (tag >> 5) = 3 && size >= 5 && SubStr(page, pos*2+3, 6) = "030C00" {
                addr := SubStr(page, pos*2+9, 4)
                if (addr != "1000" && addr != "2000") || (found != "" && found != addr)
                    return ""
                found := addr
            }
            pos += size + 1
        }
    }
    return found = "" ? "" : (found = "1000" ? "hdmi1" : "hdmi2")
}

EDIDByte(page, offset) {
    return Integer("0x" SubStr(page, offset * 2 + 1, 2))
}

DetectLG(pin := "", requestedNumber := "") {
    selected := []
    for item in MonitorRows() {
        serial := SerialID(item.serial)
        if serial = "" || (pin != "" && serial != pin)
            continue
        item.serial := serial
        selected.Push(item)
    }
    if !selected.Length
        throw Error("No matching LG with a valid serial")
    current := ""
    matches := []
    Loop Parse DDCList(), "`n", "`r" {
        if RegExMatch(A_LoopField, "i)^\s*Display\s+([1-9]\d*):", &m)
            current := m[1]
        if current = "" || !RegExMatch(A_LoopField, "i)Device:\s*(\\\\\.\\DISPLAY\d+)\s*$", &m)
            continue
        ids := Interfaces(m[1])
        if ids.Length = 1 {
            for item in selected {
                if item.id != ids[1]
                    continue
                for dup in selected {
                    if dup != item && dup.serial = item.serial
                        throw Error("Duplicate LG serial")
                }
                if requestedNumber = "" || requestedNumber = current
                    matches.Push({display: current, row: item, device: m[1]})
            }
        }
        current := ""
    }
    if matches.Length != 1
        throw Error("No unique active LG display in winddc")
    result := matches[1]
    row := result.row
    result.serial := row.serial
    port := "unknown"
    if row.tech = 10
        port := "dp1"
    if row.tech = 5 {
        addr := HDMIAddress(row.edid)
        port := addr = "" ? "hdmi" : addr
    }
    result.port := port
    source := port = "unknown" || port = "hdmi" ? "unknown" : "edid"
    result.record := row.serial " " port " " source
    return result
}

MonitorConfig() {
    controlName := A_ScriptDir "\monitor.local"
    if !FileExist(controlName) {
        if FileExist(A_ScriptDir "\display.local")
            return {serial: "", mac: "dp1", windows: "hdmi1"}
        return {serial: "", mac: "auto", windows: "auto"}
    }
    line := Trim(FileRead(controlName, "UTF-8"), " `r`n`t")
    if !RegExMatch(line, "^([A-Z0-9._-]{1,64}) (auto|dp1|hdmi[12]) (auto|dp1|hdmi[12])$", &m) || SerialID(m[1]) = ""
        throw Error("Invalid monitor.local")
    return {serial: m[1], mac: m[2], windows: m[3]}
}
