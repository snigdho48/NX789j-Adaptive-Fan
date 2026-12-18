#!/system/bin/sh
# Preserve only user fan/game preferences; never migrate session locks.
old=/data/adb/modules/nx789j_control_panel
[ -d "$old" ] || return 0
[ ! -d "$old/.fan-autostart" ] || mkdir -p "$MODPATH/.fan-autostart" || abort "Cannot preserve Auto-start."
# Preserve a valid custom curve without executing saved preferences.
. "$MODPATH/fan-policy.sh" || abort "Cannot load fan policy."
if [ -f "$old/.fan-curve" ] && [ ! -L "$old/.fan-curve" ] &&
   IFS=' ' read -r c1 c2 c3 c4 c5 extra < "$old/.fan-curve" &&
   [ -z "$extra" ] && curve_valid "$c1" "$c2" "$c3" "$c4" "$c5"; then
    printf '%s %s %s %s %s\n' "$c1" "$c2" "$c3" "$c4" "$c5" > "$MODPATH/.fan-curve" ||
        abort "Cannot preserve the CPU curve."
fi
g="$old/.game-cooling"
[ -d "$g" ] || return 0
mkdir -p "$MODPATH/.game-cooling" || abort "Cannot preserve game preferences."
for flag in .max .manual-only; do
  [ ! -d "$g/$flag" ] || mkdir -p "$MODPATH/.game-cooling/$flag" || abort "Cannot preserve game mode."
done
for f in "$g"/*; do
  [ -f "$f" ] && [ ! -L "$f" ] || continue
  key=${f##*/}
  case "$key" in .*|*[!a-zA-Z0-9_.]*) continue;; *.*) ;; *) continue;; esac
  choice=$(head -n 1 "$f")
  case "$choice" in add|exclude) printf '%s\n' "$choice" > "$MODPATH/.game-cooling/$key" || abort "Cannot preserve game choice.";; esac
done
return 0

