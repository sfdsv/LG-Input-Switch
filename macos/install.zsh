#!/bin/zsh
set -eu
src=${0:A:h}
dest=${LG_SWITCH_DIR:-$HOME/workspace/LG-Switch}
label=local.lg-switch
plist=$HOME/Library/LaunchAgents/$label.plist
domain=gui/$UID
mkdir -p "$dest" "$HOME/Library/LaunchAgents"
cd "$dest"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
if [[ ! -x ./m1ddc ]]; then
  git clone https://github.com/waydabber/m1ddc.git "$tmp/ddc"
  git -C "$tmp/ddc" checkout --detach 13d3c78010cf0d6e04cbfd5875cf55c2eaa2d5c7
  make -C "$tmp/ddc" m1ddc
  cp "$tmp/ddc"/{m1ddc,LICENSE} .
fi
source "$src/monitor.zsh"
if (( ! $# )); then
  ./m1ddc display list detailed
  print 'Pass --auto or an LG UUID to bind its serial and enable shortcuts.'
  exit 0
fi
uuid=$1
shift
[[ $uuid != --auto ]] || uuid=''
if [[ -f monitor.local ]]; then
  read_config || { print -u2 'Invalid monitor.local'; exit 1; }
elif [[ -f display.local ]]; then
  print -u2 'Migrating the old DP1/HDMI1 profile. Recalibrate if cables changed.'
  mac_port=dp1
  win_port=hdmi1
fi
previous=$pin
if [[ -n $uuid ]]; then
  [[ $uuid =~ '^[0-9A-Fa-f-]{36}$' ]] || { print -u2 'Invalid UUID'; exit 2; }
  pin=''
fi
record=$(detect_lg "$uuid") || { print -u2 'No unique LG monitor with an EDID serial.'; exit 3; }
pin=${record%% *}
if [[ -n $previous && $pin != "$previous" ]]; then mac_port=auto; win_port=auto; fi
while (( $# )); do
  [[ $# -ge 2 && $2 == (dp1|hdmi1|hdmi2|auto) ]] || { print -u2 'Invalid LG port'; exit 2; }
  case $1 in
    --mac-port) mac_port=$2 ;;
    --windows-port) win_port=$2 ;;
    *) print -u2 'Expected --mac-port or --windows-port'; exit 2 ;;
  esac
  shift 2
done
[[ $mac_port == auto || $mac_port != $win_port ]] || { print -u2 'Conflicting LG ports'; exit 2; }
print -r -- "LG probe: $record"
clang -Wall -framework Carbon -framework AppKit "$src/hotkeys.m" -o "$tmp/hotkeys"
p=$tmp/agent.plist
plutil -create xml1 "$p"
plutil -insert Label -string "$label" "$p"
plutil -insert ProgramArguments -json '[]' "$p"
plutil -insert ProgramArguments.0 -string "$dest/hotkeys" "$p"
plutil -insert WorkingDirectory -string "$dest" "$p"
plutil -insert RunAtLoad -bool true "$p"
plutil -insert ProcessType -string Interactive "$p"
plutil -lint "$p"
for f in switch monitor.zsh display.awk Mac-DP.command Windows-HDMI1.command hotkeys.m; do
  if [[ -f $f && ! -L $f ]]; then
    [[ ! -e $f.bak ]] || exit 1
    mv "$f" "$f.bak"
  fi
  ln -sfn "$src/$f" "$f"
done
config=$(mktemp "$dest/.monitor.local.XXXXXXXX")
print -r -- "$pin $mac_port $win_port" > "$config"
mv -f "$config" monitor.local
mv "$tmp/hotkeys" hotkeys
if [[ -f $plist && ! -e $plist.bak ]]; then cp "$plist" "$plist.bak"; fi
launchctl bootout "$domain/$label" 2>/dev/null || true
cp "$p" "$plist"
launchctl bootstrap "$domain" "$plist"
sleep 1
launchctl print "$domain/$label" | grep 'pid ='
