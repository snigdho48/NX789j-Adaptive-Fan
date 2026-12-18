#!/system/bin/sh
# KernelSU Manager Action: a read-only report, never a session toggle.
D=$(/system/bin/dirname "$0")
/system/bin/sh "$D/diag.sh" summary
printf '\nRecent module events\n'
/system/bin/sh "$D/diag.sh" logs | tail -n 14
