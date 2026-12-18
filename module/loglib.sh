# Local module events only. No Android logcat, button events, or app list.
log_event() {
  case "$1" in fan|shoulders|tuning) ;; *) return 1;; esac
  logfile="$D/.events-$1"
  stamp=$(date '+%Y-%m-%d %H:%M:%S')
  tmpfile=$(mktemp "$D/.events-tmp.XXXXXX") || return 1
  {
    [ ! -r "$logfile" ] || tail -n 79 "$logfile"
    printf '%s | %s | %.220s\n' "$stamp" "$1" "$2" | tr -d '\r'
  } > "$tmpfile" && mv -f "$tmpfile" "$logfile" || rm -f "$tmpfile"
}
