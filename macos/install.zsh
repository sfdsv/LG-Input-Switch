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
displays=$(./m1ddc display list)
print -r -- "$displays"
id=${1:-}
if [[ -z "$id" && -f display.local ]]; then id=$(<display.local); fi
if [[ -z "$id" || "$displays" != *"($id)"* ]]; then
  print -u2 'Pass the LG display UUID from the list as the first argument.'
  exit 1
fi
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
for f in switch Mac-DP.command Windows-HDMI1.command hotkeys.m; do
  if [[ -f $f && ! -L $f ]]; then
    [[ ! -e $f.bak ]] || exit 1
    mv "$f" "$f.bak"
  fi
  ln -sfn "$src/$f" "$f"
done
print -r -- "$id" > display.local
mv "$tmp/hotkeys" hotkeys
if [[ -f $plist && ! -e $plist.bak ]]; then cp "$plist" "$plist.bak"; fi
launchctl bootout "$domain/$label" 2>/dev/null || true
cp "$p" "$plist"
launchctl bootstrap "$domain" "$plist"
sleep 1
launchctl print "$domain/$label" | grep 'pid ='
