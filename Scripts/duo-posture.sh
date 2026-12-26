#!/usr/bin/env bash
# Fold or unfold the iPhone Duo simulator: simctl has no posture, DeviceHub's device strip
# does, as unnamed buttons told apart by their help text. Needs DeviceHub showing the Duo.
#   duo-posture.sh Closed | Open   (Open is landscape, the way the device opens)
set -euo pipefail
posture="${1:-}"
case "$posture" in
    Closed | Open) ;;
    *) echo "usage: duo-posture.sh Closed | Open" >&2; exit 2 ;;
esac
osascript - "$posture" <<'APPLESCRIPT' | grep -q true || {
on run argv
    set wanted to item 1 of argv
    tell application "System Events" to tell process "DeviceHub"
        set duo to first window whose name begins with "iPhone Duo"
    end tell
    return my press(duo, 1, wanted)
end run
on press(element, depth, wanted)
    if depth > 8 then return false
    tell application "System Events"
        try
            set children to UI elements of element
        on error
            return false
        end try
        repeat with child in children
            try
                if (class of child as text) is "button" and (help of child) is wanted then
                    click child
                    return true
                end if
            end try
            if my press(child, depth + 1, wanted) then return true
        end repeat
    end tell
    return false
end press
APPLESCRIPT
    echo "DeviceHub shows no iPhone Duo window with a $posture button; open the Duo there." >&2
    exit 1
}
