#!/usr/bin/env bash
# App Store screenshot capture. Walks Scripts/asc/shots.json: launches the app
# with each shot's own launch arguments, lets the scene play, and captures it —
# nothing to stage by hand. Output lands canonically named at
#   <OUT>/<platform>/<shot>-<platform>.png
# ready for the upload (make asc-screenshots).
#   PLATFORM=iphone|duo|ipad   (default iphone)
#   OUT=shots                  (default ./shots)
#   ONLY=<shot>                just that one
# EVERY SHOT STARTS FROM A FRESH INSTALL: the app is removed from the simulator
# and put back before each one, because it remembers its setup, its library and
# the editor's canvas between launches, and a shot must not show the one before
# it. That wipes the app's data ON THAT SIMULATOR — tracks built there included.
# Duo: each shot's posture is set through DeviceHub's own buttons
# (Scripts/duo-posture.sh) — simctl has no posture — so DeviceHub must be
# showing the booted Duo. The Mac is not shot from here: a window capture needs
# Screen Recording permission, and the Mac set is not wanted yet.
set -euo pipefail
cd "$(dirname "$0")/.."

PLATFORM="${PLATFORM:-iphone}"
OUT="${OUT:-shots}"
ONLY="${ONLY:-}"
BUNDLE="fi.misaki.skid"

# The devices the store wants, with the sizes it accepts — a capture at any
# other size uploads and then fails processing, so every shot is checked.
case "$PLATFORM" in
    iphone) pattern='iPhone 1[6-9] Pro Max'; expect='1320x2868' ;;
    duo) pattern='iPhone Duo'; expect='1398x2034|2853x2007' ;;
    ipad) pattern='iPad Pro 13-inch'; expect='2064x2752' ;;
    *) echo "PLATFORM must be iphone | duo | ipad" >&2; exit 2 ;;
esac

png_size() {  # $1 = file → "WxH"
    python3 -c "
import struct, sys
d = open(sys.argv[1], 'rb').read(33)
w, h = struct.unpack('>II', d[16:24])
print(f'{w}x{h}')" "$1"
}

# The newest matching simulator, a booted one first (the Duo's must be the one
# DeviceHub shows, for its posture buttons).
udid="$(xcrun simctl list devices available -j | PATTERN="$pattern" python3 -c '
import json, os, re, sys
pattern = re.compile(os.environ["PATTERN"])
found = []
for runtime, devices in json.load(sys.stdin)["devices"].items():
    version = re.search(r"iOS-(\d+)-(\d+)", runtime)
    if not version:
        continue
    for device in devices:
        if pattern.search(device["name"]):
            found.append((device["state"] == "Booted", (int(version[1]), int(version[2])), device["udid"]))
print(sorted(found, reverse=True)[0][2] if found else "")
')"
[ -n "$udid" ] || { echo "No simulator matching '$pattern'." >&2; exit 1; }
xcrun simctl boot "$udid" 2>/dev/null || true
xcrun simctl bootstatus "$udid" >/dev/null 2>&1 || true

make build-ios >/dev/null
app="$(find .build-xcode/Build/Products/Debug-iphonesimulator -maxdepth 1 -name '*.app' -print -quit)"
[ -d "$app" ] || { echo "No built app in .build-xcode." >&2; exit 1; }

# A device with two screens (the Duo) must be told which to capture: the one
# whose size the posture calls for. simctl names them only in its refusal.
capture() {  # $1 = file, $2 = Closed | Open | ""
    local file="$1" posture="$2" refusal display
    if refusal="$(xcrun simctl io "$udid" screenshot "$file" 2>&1)"; then return 0; fi
    case "$posture" in
        Open) display="$(printf '%s\n' "$refusal" | sed -n 's/.*--display=\([0-9]*\).*2007x2853.*/\1/p')" ;;
        *) display="$(printf '%s\n' "$refusal" | sed -n 's/.*--display=\([0-9]*\).*1398x2034.*/\1/p')" ;;
    esac
    [ -n "$display" ] || { printf '%s\n' "$refusal" >&2; return 1; }
    xcrun simctl io "$udid" screenshot --display="$display" "$file" >/dev/null 2>&1
}

mkdir -p "$OUT/$PLATFORM"
posture_now=""
failed=0
# One line per shot: name, posture, wait, then the arguments.
while IFS=$'\t' read -r name posture wait args; do
    [ -z "$ONLY" ] || [ "$ONLY" = "$name" ] || continue
    if [ "$PLATFORM" = duo ] && [ "$posture" != "$posture_now" ]; then
        Scripts/duo-posture.sh "$posture"
        posture_now="$posture"
        sleep 2
    fi
    xcrun simctl uninstall "$udid" "$BUNDLE" 2>/dev/null || true
    xcrun simctl install "$udid" "$app"
    # shellcheck disable=SC2086  # the arguments are words, split on purpose
    xcrun simctl launch "$udid" "$BUNDLE" $args >/dev/null
    sleep "$wait"
    file="$OUT/$PLATFORM/$name-$PLATFORM.png"
    capture "$file" "$([ "$PLATFORM" = duo ] && echo "$posture")"
    size="$(png_size "$file")"
    if printf '%s' "$size" | grep -Eqx "$expect"; then
        echo "✓ $file ($size)"
    else
        echo "✗ $file is $size, the store takes $expect" >&2
        failed=1
    fi
done < <(PLATFORM="$PLATFORM" python3 -c '
import json, os
doc = json.load(open("Scripts/asc/shots.json"))
for name in doc["store"]:
    shot = doc["shots"][name]
    if os.environ["PLATFORM"] not in shot.get("platforms", [os.environ["PLATFORM"]]):
        continue
    print(name, shot.get("duo", "Closed"), shot.get("wait", 4), " ".join(shot["args"]), sep="\t")
')
xcrun simctl terminate "$udid" "$BUNDLE" 2>/dev/null || true
[ "$PLATFORM" != duo ] || Scripts/duo-posture.sh Closed || true
exit "$failed"
