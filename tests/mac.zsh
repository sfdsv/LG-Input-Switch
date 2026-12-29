#!/bin/zsh
set -eu
src=${0:A:h:h}/macos
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
export PATH="$tmp:$PATH"
export FIXTURE="$src/../tests/edid.awk"
cat > ioreg <<'EOF'
#!/bin/zsh
awk -v mode="${MODE:-dp1}" -v bad="${BAD_EDID:-0}" -f "$FIXTURE"
EOF
cat >m1ddc <<'EOF'
#!/bin/zsh
if [[ "$2" == list ]]; then
  print -r -- "[1] LG Demo (temporary-id)"
  print ' - Manufacturer:  GSM'
  print ' - AN Serial:     OTHER'
  print -r -- "[${DISPLAY_NUM:-3}] LG Demo (new-id)"
  print ' - Manufacturer:  GSM'
  print ' - AN Serial:     TEST123'
  if [[ -n "$DUPLICATE" ]]; then
    print '[5] LG Demo (duplicate)'
    print ' - Manufacturer:  GSM'
    print ' - AN Serial:     TEST123'
  fi
  exit 0
fi
print -r -- "$@" >> "$PWD/writes.log"
print -r -- "$@"
exit "${MOCK_DDC_EXIT:-0}"
EOF
chmod +x m1ddc ioreg
export LANHUB_HOME="$tmp/isolated hub"
mkdir -m 700 "$LANHUB_HOME"
marker="$LANHUB_HOME/input-follow-lg"
grant="$LANHUB_HOME/input-share.json"
out="$LANHUB_HOME/input-target"
for f in Mac-DP.command Windows-HDMI1.command switch; do
  ln -s "$src/$f" "$f"
done
print test-id > display.local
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
rm "$out"
print 'TEST123 dp1 hdmi1' > monitor.local
local_record="$LANHUB_HOME/input-lg-local"
peer="$LANHUB_HOME/input-lg-peer"
override="$LANHUB_HOME/input-lg-override"
[[ $(./switch detect) == 'TEST123 dp1 edid' && ! -e "$local_record" ]]
[[ $(MODE=hdmi1 ./switch detect) == 'TEST123 hdmi1 edid' ]]
[[ $(MODE=hdmi2 ./switch detect) == 'TEST123 hdmi2 edid' ]]
[[ $(MODE=indirect ./switch detect) == 'TEST123 hdmi unknown' ]]
[[ $(BAD_EDID=1 ./switch detect) == 'TEST123 unknown unknown' ]]
./switch refresh
printf 'TEST123 dp1 edid' | cmp - "$local_record"
[[ $(DISPLAY_NUM=6 ./switch mac) == 'display serial=TEST123 set input-alt 208' ]]
[[ $(./switch windows) == 'display serial=TEST123 set input-alt 144' && ! -e "$out" ]]
print 'TEST123 hdmi unknown' > "$peer"
[[ $(./switch windows) == 'display serial=TEST123 set input-alt 144' && ! -e "$out" ]]
print 'OTHER hdmi2 manual' > "$peer"
if ./switch windows 2>/dev/null; then exit 1; fi
print 'TEST123 dp1 edid' > "$peer"
if ./switch windows 2>/dev/null; then exit 1; fi
print 'TEST123 hdmi2 manual' > "$peer"
[[ $(./switch windows) == 'display serial=TEST123 set input-alt 145' ]]
printf windows | cmp - "$out"
print 'TEST123 dp1 edid' > "$peer"
before=$(wc -l < writes.log)
if MODE=hdmi ./switch mac 2>/dev/null; then exit 1; fi
if DUPLICATE=1 ./switch mac 2>/dev/null; then exit 1; fi
[[ ! -e "$local_record" && $(wc -l < writes.log) == "$before" ]]
print 'TEST123 hdmi1' > "$override"
[[ $(MODE=hdmi ./switch mac) == 'display serial=TEST123 set input-alt 144' ]]
printf mac | cmp - "$out"
[[ $(MODE=hdmi2 ./switch mac) == 'display serial=TEST123 set input-alt 145' ]]
[[ $(MODE=hdmi2 ./switch windows) == 'display serial=TEST123 set input-alt 208' ]]
printf windows | cmp - "$out"
print 'TEST123 hdmi1 manual' > "$peer"
[[ $(./switch mac) == 'display serial=TEST123 set input-alt 208' ]]
printf mac | cmp - "$out"
./switch windows >/dev/null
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
