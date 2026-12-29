# Match m1ddc's DDC services to the monitor's EDID, never to a display index.
function normalize(t) {
    t = toupper(t)
    gsub(/[[:space:]]/, "", t)
    return (t ~ /^[A-Z0-9][A-Z0-9._-]*$/ && t !~ /^0+$/ && length(t) <= 64) ? t : ""
}
function remember(   s) {
    s = normalize(sn)
    if (vendor == "GSM" && s != "") {
        count[s]++
        if ((pin == "" || ("s" s) == ("s" pin)) && (uuid == "" || uid == uuid)) {
            selected = s
            matches++
        }
    }
    vendor = sn = uid = ""
}
function byte(hex, i,   pair, chars) {
    chars = "0123456789abcdef"
    pair = substr(hex, 2*i+1, 2)
    return (index(chars,substr(pair,1,1))-1)*16 + index(chars,substr(pair,2,1))-1
}
function valid(block,   i,total) {
    if (length(block) != 256 || block ~ /[^0-9a-f]/) return 0
    for (i = 0; i < 128; i++) total += byte(block,i)
    return !(total % 256)
}
# Only direct 1.0.0.0 or 2.0.0.0 physical addresses in HDMI VSDBs.
function hdmi(hex,   n,page,block,stop,i,tag,len,addr,found) {
    n = byte(hex,126)
    if (n > 8 || length(hex) != (n+1)*256) return ""
    for (page = 1; page <= n; page++) {
        block = substr(hex, page*256+1, 256)
        if (!valid(block)) return ""
        if (byte(block,0) != 2) continue
        stop = byte(block,2)
        if (stop < 4 || stop > 127) return ""
        for (i=4; i<stop; i+=len+1) {
            tag = byte(block,i)
            len = tag % 32
            if (i+len >= stop) return ""
            if (int(tag/32)==3 && len>=5 && substr(block,i*2+3,6)=="030c00") {
                addr = substr(block,i*2+9,4)
                if ((addr!="1000" && addr!="2000") || (found!="" && found!=addr)) return ""
                found = addr
            }
        }
    }
    return found == "" ? "" : (found=="1000" ? "hdmi1" : "hdmi2")
}
function inspect(hex,   i,j,c,s,digital,port,addr) {
    hex = tolower(hex)
    if (substr(hex,1,20) != "00ffffffffffff001e6d" || !valid(substr(hex,1,256))) return
    for (i=54; i<=108; i+=18) {
        if (substr(hex,i*2+1,10)!="000000ff00") continue
        for (j=i+5; j<i+18; j++) {
            c = byte(hex,j)
            if (!c || c==10) break
            if (c<32 || c>126) return
            s = s sprintf("%c",c)
        }
        break
    }
    s = normalize(s)
    if (s=="") return
    digital = byte(hex,20)
    port = "unknown"
    if (digital>=128 && byte(hex,18)==1 && byte(hex,19)>=4) {
        if (digital%16==5) port = "dp1"
        else if (digital%16==2 || digital%16==3 || transport=="hdmi") port = "hdmi"
        if (digital%16==0 || port=="hdmi") {
            addr = hdmi(hex)
            if (addr!="") port = addr
        }
    }
    if ((s in ports) && ports[s]!=port) port = "unknown"
    ports[s] = port
}
/^\[[0-9]+\] / { remember(); uid=$NF; gsub(/[()]/,"",uid); next }
/ - Manufacturer:/ { vendor=$NF; next }
/ - AN Serial:/ { sub(/^.*AN Serial:[[:space:]]*/,""); sn=$0; next }
/<class / { transport=($0 ~ /IOPortTransportStateHDMI/) ? "hdmi" : "" }
/"EDID" = </ { sub(/^.*"EDID" = </,""); sub(/>.*/,""); inspect($0) }
END {
    remember()
    if (matches != 1 || count[selected] != 1) exit 3
    port = ports[selected]
    if (port == "") port = "unknown"
    print selected, port, (port=="unknown" || port=="hdmi" ? "unknown" : "edid")
}
