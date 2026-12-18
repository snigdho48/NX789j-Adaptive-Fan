#!/system/bin/sh
# Prototype transport only. Never writes fan sysfs or changes a ROM setting.
PATH=/system/bin:/system/xbin
[ "$(id -u)" = 0 ] || exit 1
[ "$(getprop ro.product.device)" = NX789J ] &&
[ "$(getprop ro.product.vendor.device)" = NX789J ] || exit 1
[ "$(am get-current-user)" = 0 ] &&
[ "$(am get-started-user-state 0)" = RUNNING_UNLOCKED ] || exit 1
AUTH=content://org.lineageos.nubia.parts.deckfan
BB=/data/adb/ksu/bin/busybox
[ -x "$BB" ] || exit 1
call() { "$BB" timeout 3 /system/bin/content call --user 0 --uri "$AUTH" "$@"; }
probe() {
    reply=$(call --method ping 2>/dev/null) || return 1
    printf '%s\n' "$reply" | grep -q 'interfaceVersion=1}'
}
case "$1:$#" in
 probe:1) probe || { printf '%s\n' 'No matching NubiaParts fan broker.'; exit 1; };;
 minimum:2)
    case "$2" in [0-5]) ;; *) exit 2;; esac
    probe || { printf '%s\n' 'No matching NubiaParts fan broker.'; exit 1; }
    reply=$(call --method minimum --arg "$2") || exit 1
    printf '%s\n' "$reply" | grep -q 'queued=true}'
    ;;
 *) exit 2;;
esac
