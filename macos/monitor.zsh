# Sourced by install.zsh and switch. Global state is limited to this invocation.
profile="${LANHUB_HOME:-$HOME/Library/Application Support/LANHub}"
pin=''
mac_port=auto
win_port=auto

read_config() {
  [[ -f monitor.local && ! -L monitor.local ]] || return 1
  local line=$(<monitor.local)
  [[ "$line" =~ '^([A-Z0-9][A-Z0-9._-]{0,63}) (auto|dp1|hdmi[12]) (auto|dp1|hdmi[12])$' ]] || return 1
  pin=$match[1]
  mac_port=$match[2]
  win_port=$match[3]
}

detect_lg() {
  local uuid="${1:-}" listing
  if [[ -n $uuid ]]; then
    listing=$(./m1ddc display list detailed) || return 3
  else
    listing=$(./m1ddc display list all detailed) || return 3
  fi
  { print -r -- "$listing"; ioreg -lrw0 -k EDID; } |
    LC_ALL=C /usr/bin/awk -v pin="$pin" -v uuid="$uuid" -f "$src/display.awk"
}

trusted_home() {
  [[ "$profile" == /* && -d "$profile" && -O "$profile" && ! -L "$profile" ]] &&
    [[ $(/usr/bin/stat -f %Lp "$profile") == 700 ]]
}

control_line() {
  local file="$profile/$1"
  [[ -f "$file" && ! -L "$file" && -O "$file" && $(/usr/bin/stat -f %z "$file") -le 128 ]] || return 1
  local line=$(<"$file")
  print -r -- "${line%$'\r'}"
}

write_control() {
  local out="$profile/$1" tmp
  [[ ! -L "$out" && ( ! -e "$out" || ( -f "$out" && -O "$out" ) ) ]] || return 1
  if [[ -z "$2" ]]; then
    [[ ! -f "$out" ]] || /bin/unlink "$out"
    return
  fi
  tmp=$(/usr/bin/mktemp "$profile/.$1.XXXXXXXX") || return 1
  {
    print -rn -- "$2" > "$tmp" && /bin/mv -f "$tmp" "$out"
  } always {
    [[ ! -e "$tmp" ]] || /bin/unlink "$tmp"
  }
}

# Only raw detection goes on disk. LANHub merges the local calibration when
# advertising the endpoint, so a stale override cannot turn DP into HDMI.
resolve_lg() {
  local record own other='' peer='' override='' safe=no known=yes published=no
  trusted_home && safe=yes
  if ! read_config || ! record=$(detect_lg); then
    [[ $safe != yes ]] || write_control input-lg-local '' 2>/dev/null
    print -u2 'Missing or ambiguous LG monitor. Check the saved serial.'
    return 3
  fi
  if [[ $safe == yes ]]; then
    write_control input-lg-local "$record" 2>/dev/null && published=yes
  fi
  id="serial=$pin"
  case $1 in
    refresh) return 0 ;;
    status) exec ./m1ddc display "$id" get input ;;
  esac
  own=${${record#* }%% *}
  if [[ $safe == yes ]]; then
    if [[ -e "$profile/input-lg-peer" || -L "$profile/input-lg-peer" ]]; then
      peer=$(control_line input-lg-peer) || peer=invalid
      [[ -n $peer ]] || peer=invalid
    fi
    if [[ -e "$profile/input-lg-override" || -L "$profile/input-lg-override" ]]; then
      override=$(control_line input-lg-override) || override=invalid
      [[ -n $override ]] || override=invalid
    fi
  fi
  if [[ "$own" == hdmi ]]; then
    if [[ "$override" == "$pin "hdmi[12] ]]; then
      own=${override#* }
    elif [[ -z "$override" && "$mac_port" == hdmi[12] ]]; then
      own=$mac_port
      known=no
    else
      own=unknown
    fi
  fi
  linked=no
  if [[ "$peer" =~ '^([A-Z0-9._-]+) (dp1|hdmi[12]) (edid|manual)$' && "$match[1]" == "$pin" ]]; then
    [[ $match[2] != dp1 || $match[3] == edid ]] || return 3
    other=$match[2]
    [[ $published == yes && $known == yes && $own != unknown ]] && linked=yes
  elif [[ "$peer" == "$pin hdmi unknown" && $win_port == hdmi[12] ]]; then
    other=$win_port
  elif [[ -z "$peer" && "$win_port" != auto ]]; then
    other=$win_port
  fi
  [[ $own != "$other" ]] || { print -u2 'Conflicting LG ports'; return 3; }
  local port=$own
  [[ $1 == mac ]] || port=$other
  case $port in
    dp1) target=208 ;;
    hdmi1) target=144 ;;
    hdmi2) target=145 ;;
    *) print -u2 'Unknown LG port. Calibrate the HDMI socket first.'; return 3 ;;
  esac
}
