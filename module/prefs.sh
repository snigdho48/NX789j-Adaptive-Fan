#!/system/bin/sh
# Shared root-private preferences. Session state stays in the module directory.
prefs_seed() {
    src=$1 dest=$2
    mkdir -p "$dest/.game-cooling" || return 1
    if [ "$3" = defaults ]; then
        mkdir "$dest/.fan-autostart" "$dest/.game-cooling/.max" || return 1
        return 0
    fi
    if [ -d "$src/.fan-autostart" ] && [ ! -L "$src/.fan-autostart" ]; then
        mkdir "$dest/.fan-autostart" || return 1
    fi
    if [ -f "$src/.fan-curve" ] && [ ! -L "$src/.fan-curve" ] &&
       IFS=' ' read -r c1 c2 c3 c4 c5 extra < "$src/.fan-curve" &&
       [ -z "$extra" ] && curve_valid "$c1" "$c2" "$c3" "$c4" "$c5"; then
        printf '%s %s %s %s %s\n' "$c1" "$c2" "$c3" "$c4" "$c5" > "$dest/.fan-curve" || return 1
    fi
    g="$src/.game-cooling"
    [ -d "$g" ] && [ ! -L "$g" ] || return 0
    for flag in .max .manual-only; do
        if [ -d "$g/$flag" ] && [ ! -L "$g/$flag" ]; then
            mkdir "$dest/.game-cooling/$flag" || return 1
        fi
    done
    for f in "$g"/*; do
        [ -f "$f" ] && [ ! -L "$f" ] || continue
        key=${f##*/}
        [ "${#key}" -le 160 ] && printf '%s\n' "$key" | grep -Eq '^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$' || continue
        choice=$(head -n 1 "$f")
        case "$choice" in
            add|exclude) printf '%s\n' "$choice" > "$dest/.game-cooling/$key" || return 1 ;;
        esac
    done
    return 0
}

prefs_ready() {
    [ -d "$1" ] && [ ! -L "$1" ] && [ "$("$BB" stat -c %u:%a "$1" 2>/dev/null)" = 0:700 ] &&
    [ -f "$1/.ready" ] && [ ! -L "$1/.ready" ] &&
    [ -d "$1/.game-cooling" ] && [ ! -L "$1/.game-cooling" ]
}

prefs_open() {
    readonly PREFS_DIR=/data/adb/nx789j-control-deck-prefs-v1
    [ "$(id -u)" = 0 ] && [ -x "$BB" ] || return 1
    [ "$(getprop ro.product.device)" = NX789J ] &&
    [ "$(getprop ro.product.vendor.device)" = NX789J ] || return 1
    prefs_ready "$PREFS_DIR" && return 0
    [ ! -e "$PREFS_DIR" ] && [ ! -L "$PREFS_DIR" ] || return 1
    # Publish only a complete directory. The lock-free rename cannot replace a winning seed.
    ptmp=$("$BB" mktemp -d "/data/adb/.nx789j-deck-prefs.XXXXXX") || return 1
    if prefs_seed "$D" "$ptmp" existing && : > "$ptmp/.ready"; then
        "$BB" mv -T "$ptmp" "$PREFS_DIR" 2>/dev/null && return 0
    fi
    "$BB" rm -rf -- "$ptmp"
    prefs_ready "$PREFS_DIR"
}
