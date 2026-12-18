#!/system/bin/sh
PATH=/system/bin:/system/xbin
export PATH
D=$(/system/bin/dirname "$0")
case "$1" in
 summary)
    printf 'REDMAGIC Control Deck\nModel: %s\nROM: %s\n\n' "$(getprop ro.product.model)" "$(getprop ro.evolution.build.version)"
    printf 'Fan: '; head -n 1 "$D/.fan-status" 2>/dev/null || echo 'Not started'
    ;;
 logs)
    for name in fan; do
      f="$D/.events-$name"
      [ ! -r "$f" ] || tail -n 80 "$f"
    done | sort | tail -n 120
    ;;
 *) exit 2 ;;
esac
