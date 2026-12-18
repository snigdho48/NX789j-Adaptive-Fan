#!/system/bin/sh
# Seed legacy settings into the staged build only. Existing persistent settings
# stay untouched so later changes survive activation of a staged update.
umask 077
old=/data/adb/modules/nx789j_control_panel
store=/data/adb/nx789j-control-deck-prefs-v1
BB=/data/adb/ksu/bin/busybox
. "$MODPATH/fan-policy.sh" || abort "Cannot load fan policy."
. "$MODPATH/prefs.sh" || abort "Cannot load preferences."
if [ -e "$store" ] || [ -L "$store" ]; then
    prefs_ready "$store" || abort "Existing Control Deck preferences could not be verified; nothing was overwritten."
    return 0
fi
if [ -f "$old/fanctl.sh" ]; then
    prefs_seed "$old" "$MODPATH" existing || abort "Cannot preserve Control Deck preferences."
else
    prefs_seed "$old" "$MODPATH" defaults || abort "Cannot set Control Deck defaults."
fi
return 0
