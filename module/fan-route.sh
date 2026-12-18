#!/system/bin/sh
# Select once before acquiring the shared session lock. Never switch during a session.
fan_route() {
    action=$1
    marker="$PREFS_DIR/.nubiaparts-bridge-v1-seen"
    if [ "$(pm path --user 0 org.lineageos.nubia.parts 2>/dev/null)" != "package:$NATIVE_APK" ]; then
        say 'ROM fan owner could not be verified; dashboard only.' >&2
        return 1
    fi
    details=$("$BB" timeout 3 dumpsys -t 2 package org.lineageos.nubia.parts 2>/dev/null) || {
        say 'Could not inspect the ROM fan interface; dashboard only.' >&2
        return 1
    }
    if ! printf '%s\n' "$details" | grep -Fq 'Package [org.lineageos.nubia.parts]'; then
        say 'Could not verify the ROM package; dashboard only.' >&2
        return 1
    fi
    if printf '%s\n' "$details" | grep -Fq 'org.lineageos.nubia.parts.deckfan'; then
        if ! run_bridge_probe; then
            say 'ROM fan bridge is present but did not answer; no direct fan writes.' >&2
            return 1
        fi
        if [ "$action" = start ] && ! mkdir -p "$marker"; then
            say 'Could not record safe fan ownership; no fan writes.' >&2
            return 1
        fi
        printf '%s\n' bridge
    elif [ -e "$marker" ] || [ -L "$marker" ]; then
        say 'Previously verified ROM bridge is unavailable; no direct fan writes.' >&2
        return 1
    else
        printf '%s\n' legacy
    fi
}
