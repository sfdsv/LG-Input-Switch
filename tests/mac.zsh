#!/bin/zsh
set -eu
src=${0:A:h:h}/macos
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
export LANHUB_HOME="$tmp/isolated hub"
mkdir -m 700 "$LANHUB_HOME"
marker="$LANHUB_HOME/input-follow-lg"
grant="$LANHUB_HOME/input-share.json"
out="$LANHUB_HOME/input-target"
for f in Mac-DP.command Windows-HDMI1.command switch; do
  ln -s "$src/$f" "$f"
done
print test-id > display.local
printf '#!/bin/zsh\necho "$@"\nexit "${MOCK_DDC_EXIT:-0}"\n' > m1ddc
chmod +x m1ddc
[[ $(./Mac-DP.command) == 'display test-id set input-alt 208' ]]
[[ $(./Windows-HDMI1.command) == 'display test-id set input-alt 144' ]]
[[ $(./switch status) == 'display test-id get input' ]]
if ./switch invalid; then exit 1; fi
[[ ! -e "$out" ]]
print mac > "$marker"
./switch mac >/dev/null
[[ ! -e "$out" ]]
print '{}' > "$grant"
print windows > "$marker"
./switch windows >/dev/null
[[ ! -e "$out" ]]
print mac > "$marker"
./switch status >/dev/null
[[ ! -e "$out" ]]
./Mac-DP.command >/dev/null
printf mac | cmp - "$out"
./Windows-HDMI1.command >/dev/null
printf windows | cmp - "$out"
if MOCK_DDC_EXIT=23 ./switch mac >/dev/null; then exit 1; else [[ $? == 23 ]]; fi
printf windows | cmp - "$out"
# A broken control file must not turn a successful display switch into an error.
mv "$out" "$tmp/untouched"
ln -s "$tmp/untouched" "$out"
./switch mac >/dev/null
[[ -L "$out" ]]
printf windows | cmp - "$tmp/untouched"
leftovers=("$LANHUB_HOME"/.input-target.*(N))
(( ${#leftovers} == 0 ))
clang -Wall -Werror -framework Carbon -framework AppKit "$src/hotkeys.m" -o hotkeys
print 'Mac mapping, LANHub notifications and hotkey build passed'
