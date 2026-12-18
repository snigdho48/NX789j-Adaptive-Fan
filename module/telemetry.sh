#!/system/bin/sh
PATH=/system/bin:/system/xbin
export PATH
B=/data/adb/ksu/bin/busybox
awk() { if [ -x "$B" ]; then "$B" awk "$@"; else /system/bin/awk "$@"; fi; }
kv() { printf '%s=%s\n' "$1" "$2"; }
fanfile() {
    for path in "$@"; do
      [ -e "$path" ] || continue
      value=$(cat "$path" 2>/dev/null) || continue
      value=$(printf '%s\n' "$value" | awk '
       /^[[:space:]]*[0-9]+[[:space:]]*$/ {print $1; exit}
       {l=tolower($0); if (l~/rpm[[:space:]]*[:=][[:space:]]*[0-9]+[[:space:]]*$/) {
         sub(/^.*rpm[[:space:]]*[:=][[:space:]]*/,"",l);print l+0;exit
       } if (l~/^[[:space:]]*[0-9]+[[:space:]]+rpm[[:space:]]*$/){print $1;exit}}
      ')
      [ -n "$value" ] || continue
      printf '%s\n' "$value"; return 0
    done
    return 1
}
tempsys() {
    for f in /sys/class/thermal/thermal_zone*/type; do
      [ -r "$f" ] || continue
      t=$(cat "$f" 2>/dev/null) || continue
      case "$t" in
        cpu*|cpuss*|CPU*) kind=cpu ;;
        gpu*|GPU*|gpuss*) kind=gpu ;;
        *) continue ;;
      esac
      value=$(cat "$(dirname "$f")/temp" 2>/dev/null) || continue
      printf '%s %s\n' "$kind" "$value"
    done | awk '
      $2 ~ /^[0-9]+$/ {v=$2+0;if(v>=1000)v/=1000;if(v>=0 && v<=125 && (!( $1 in max) || v>max[$1])) max[$1]=v}
      END {for(k in max) printf "%s=%.1f\n",k,max[k]}'
}
stat_cpu() { awk '/^cpu /{t=0; for(i=2;i<=9;i++)t+=$i; print t,$5+$6;exit}' /proc/stat; }
fan_snapshot() {
kv level "$(fanfile /sys/kernel/fan/fan_speed_level)"
kv rpm "$(fanfile /sys/kernel/fan/fan_speed_count /sys/kernel/fan/fan_speed_rpm /sys/kernel/fan/fan_rpm)"
kv enabled "$(fanfile /sys/kernel/fan/fan_enable)"
for name in fan_speed_level fan_speed_count; do
    path=/sys/kernel/fan/$name
    if [ ! -e "$path" ]; then value=missing
    elif cat "$path" >/dev/null 2>&1; then value=readable
    else value=blocked; fi
    case "$name" in fan_speed_level) kv level_access "$value";; *) kv rpm_access "$value";; esac
done
}
[ "$(getprop ro.product.model)" = NX789J ] || exit 1
if [ "${1:-}" = fan ]; then fan_snapshot; exit 0; fi
battery=$(dumpsys -t 3 battery 2>/dev/null | awk 'tolower($1)=="temperature:" && $2~/^-?[0-9]+$/ {print $2;exit}')
kv battery "$battery"
dump=$(dumpsys -t 3 thermalservice 2>/dev/null)
thermal=$(printf '%s\n' "$dump" | awk 'tolower($0) ~ /^[[:space:]]*thermal[[:space:]]+status[[:space:]]*:/ {
 sub(/^.*:/,""); if($1~/^[0-6]$/){ print $1;exit }
}')
kv thermal "$thermal"
therm=$(printf '%s\n' "$dump" | awk '
 /^[[:space:]]*Current temperatures from HAL:[[:space:]]*$/ {active=1;next}
 active && !/Temperature\{/ && NF {exit}
 active && /Temperature\{mValue=/ && /mType=[013],/ {
    s=$0;sub(/^.*mValue=/,"",s);sub(/,.*/,"",s)
    t=$0;sub(/^.*mType=/,"",t);sub(/,.*/,"",t)
    if(s~/^-?[0-9]+(\.[0-9]+)?$/ && (s+0)>=0 && (s+0)<=125 && (!(t in max)||(s+0)>max[t])) max[t]=s+0
 }
 END {if(0 in max) printf "cpu=%.1f\n",max[0];if(1 in max) printf "gpu=%.1f\n",max[1];if(3 in max) printf "skin=%.1f\n",max[3]}')
printf '%s\n' "$therm"
missing_cpu=0; missing_gpu=0
printf '%s\n' "$therm" | grep -q '^cpu=' || missing_cpu=1
printf '%s\n' "$therm" | grep -q '^gpu=' || missing_gpu=1
if [ "$missing_cpu:$missing_gpu" != 0:0 ]; then
    fallback=$(tempsys)
    if [ "$missing_cpu" = 1 ]; then printf '%s\n' "$fallback" | grep '^cpu='; fi
    if [ "$missing_gpu" = 1 ]; then printf '%s\n' "$fallback" | grep '^gpu='; fi
fi
fan_snapshot
n=0
for file in /sys/class/input/event*/device/name; do
    name=$(cat "$file" 2>/dev/null) || continue
    case "$name" in nubia_tgk_aw_sar0_ch0|nubia_tgk_aw_sar1_ch0) n=$((n+1));; esac
done
kv min "$(settings --user 0 get system min_refresh_rate)"
kv peak "$(settings --user 0 get system peak_refresh_rate)"
awk '/^MemTotal:/ {t=$2} /^MemAvailable:/ {a=$2} END {
 if(t>0&&a>0&&a<=t) printf "ram_used=%.2f\nram_total=%.2f\n",(t-a)/1048576,t/1048576
}' /proc/meminfo
before=$(stat_cpu)
sleep 0.3
after=$(stat_cpu)
printf '%s\n%s\n' "$before" "$after" | awk 'NR==1 {t=$1;i=$2} NR==2 && $1>t && $2>=i {
 d=$1-t; busy=(d-($2-i))/d*100;if(busy>=0 && busy<=100) printf "cpu_load=%.0f\n",busy
}'
exit 0
