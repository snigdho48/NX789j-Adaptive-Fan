#!/system/bin/sh
# Local owner-profile configuration; never controls hardware.
PATH=/system/bin:/system/xbin
umask 077
D=$(/system/bin/dirname "$0")
. "$D/fan-policy.sh" || exit 1
BB=/data/adb/ksu/bin/busybox
. "$D/prefs.sh" && prefs_open || { printf '%s\n' 'Could not open Control Deck preferences.'; exit 1; }
. "$D/game-policy.sh" || exit 1
state() {
  [ ! -d "$G/.max" ] && printf 'adaptive\n' || printf 'max\n'
  [ ! -d "$G/.manual-only" ] && printf 'auto\n' || printf 'manual\n'
}
[ "$(id -u)" = 0 ] && [ "$(getprop ro.product.device)" = NX789J ] &&
[ "$(getprop ro.product.vendor.device)" = NX789J ] &&
[ "$(am get-current-user)" = 0 ] && [ -x "$BB" ] &&
[ ! -e "$D/disable" ] && [ ! -e "$D/remove" ] || exit 1
case "$1" in
 state) state ;;
 max_on|max_off|auto_on|auto_off)
   mkdir -p "$G" || exit 1
   case "$1" in
      max_on) mkdir -p "$G/.max" || exit 1 ;;
      max_off) [ ! -d "$G/.max" ] || rmdir "$G/.max" || exit 1 ;;
      auto_off) mkdir -p "$G/.manual-only" || exit 1 ;;
      auto_on) [ ! -d "$G/.manual-only" ] || rmdir "$G/.manual-only" || exit 1 ;;
   esac
   state ;;
 assets)
   shift
   [ "$#" -ge 1 ] && [ "$#" -le 12 ] || exit 2
   for key in "$@"; do
      [ "$key" = android ] || game_key "$key" || exit 2
   done
   CLASSPATH="$D/game-catalog.jar" "$BB" timeout 7 /system/bin/app_process /system/bin GameCatalog assets "$@" 2>/dev/null
   ;;
 catalog)
   tab=$(printf '\t')
   list=$(game_space)
   listing=$(CLASSPATH="$D/game-catalog.jar" "$BB" timeout 6 /system/bin/app_process /system/bin GameCatalog 2>/dev/null)
   if [ "$?" != 0 ] || [ -z "$listing" ]; then
      # Fallback on firmware where the label reader is unavailable. Package IDs only.
      echo '@package-fallback'
      listing=$("$BB" timeout 3 cmd package query-activities --user 0 --brief --components -a android.intent.action.MAIN -c android.intent.category.LAUNCHER |
        "$BB" awk -F / 'NF==2 && $1 ~ /^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$/ && !seen[$1]++ {print $1 "\t?\t" $1}')
   fi
   printf '%s\n' "$listing" | while IFS="$tab" read -r key classification title; do
      game_key "$key" || continue
      mode=$(game_choice "$key")
      if [ "$classification" = 1 ] || in_game "$key" "$list"; then classification=1; fi
      printf '%s\t%s\t%s\t%s\n' "$key" "$classification" "$mode" "$title"
   done ;;
 add|exclude|reset)
   game_key "$2" || exit 2
   mkdir -p "$G" || exit 1
   case "$1" in
      reset) rm -f "$G/$2" || exit 1 ;;
      *) temp=$(mktemp "$G/.choice.XXXXXX") || exit 1
         trap 'rm -f "$temp"' EXIT
         printf '%s\n' "$1" > "$temp" && mv -f "$temp" "$G/$2" || exit 1 ;;
   esac
   game_choice "$2" ;;
 *) exit 2 ;;
esac
