#!/system/bin/sh
D=$(/system/bin/dirname "$0")
[ ! -e "$D/disable" ] && [ ! -e "$D/remove" ] || exit 0
BB=/data/adb/ksu/bin/busybox
[ -x "$BB" ] || exit 0
"$BB" nohup /system/bin/sh "$D/fanctl.sh" _boot </dev/null >/dev/null 2>&1 &
exit 0
