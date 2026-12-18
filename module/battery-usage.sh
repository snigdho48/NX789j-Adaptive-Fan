#!/system/bin/sh
# Estimated usage only. Android already groups packages sharing a UID.
PATH=/system/bin:/system/xbin
[ "$(id -u)" = 0 ] && [ "$(getprop ro.product.device)" = NX789J ] &&
[ "$(am get-current-user 2>/dev/null)" = 0 ] &&
[ "$(am get-started-user-state 0 2>/dev/null)" = RUNNING_UNLOCKED ] || exit 1
BB=/data/adb/ksu/bin/busybox
[ -x "$BB" ] || exit 1
uids=$("$BB" timeout 4 cmd package list packages -U --user 0 2>/dev/null) || exit 1
snapshot=$("$BB" timeout 7 dumpsys -t 5 batterystats --charged 2>/dev/null | "$BB" awk '
    /Estimated power use \(mAh\):/ { active=1; found=1; next }
    active && ($1=="Uid" || $1=="UID") && $2~/:$/ && $3~/^[0-9]+(\.[0-9]+)?$/ {
        saw_uid=1
        key=$2; sub(/:$/,"",key)
        if (key~/^u0a[0-9]+$/) { sub(/^u0a/,"",key); key=key+10000 }
        if (key~/^[0-9]+$/ &&  $3+0>0 && !(key in seen)) {
            seen[key]=1; print key,$3
        }
        next
    }
    active && saw_uid && /^  [^ ]/ { active=0 }
    END { if(!found) exit 1 }
') || { printf '%s\n' 'Android battery-use estimates are unavailable.'; exit 1; }
{
    printf '%s\n' "$uids"
    printf '%s\n' '@END_PACKAGES'
    printf '%s\n' "$snapshot" | "$BB" sort -k2,2nr | "$BB" head -n 12
} | "$BB" awk '
    $0=="@END_PACKAGES" { estimates=1; next }
    !estimates && $1~/^package:/ && $2~/^uid:[0-9]+$/ {
        key=$2; sub(/^uid:/,"",key); pkg=$1; sub(/^package:/,"",pkg)
        if (pkg!="android" && pkg!~/^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$/) next
        if (length(pkg)>160) next
        count[key]++; if (!(key in name) || pkg=="android") name[key]=pkg
        next
    }
    estimates && $1~/^[0-9]+$/ && $2~/^[0-9]+(\.[0-9]+)?$/ {
        printf "%s\t%s\t%s\t%d\n",$1,(($1 in name)?name[$1]:"-"),$2,count[$1]
    }'
