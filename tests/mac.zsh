#!/bin/zsh
set -eu
src=${0:A:h:h}/macos
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
for f in Mac-DP.command Windows-HDMI1.command switch; do
  ln -s "$src/$f" "$f"
done
print test-id > display.local
printf '#!/bin/zsh\necho "$@"\n' > m1ddc
chmod +x m1ddc
[[ $(./Mac-DP.command) == 'display test-id set input-alt 208' ]]
[[ $(./Windows-HDMI1.command) == 'display test-id set input-alt 144' ]]
[[ $(./switch status) == 'display test-id get input' ]]
if ./switch invalid; then exit 1; fi
clang -Wall -Werror -framework Carbon -framework AppKit "$src/hotkeys.m" -o hotkeys
print 'Mac mapping and hotkey build passed'
