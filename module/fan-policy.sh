# Pure policy. No I/O or hardware writes.
target_level() {
    case "$1:$2" in
        0:0) echo 0 ;;
        0:1|1:0) echo 2 ;;
        1:1|2:0) echo 3 ;;
        2:1) echo 4 ;;
        [3-6]:[01]) echo 5 ;;
        *) return 1 ;;
    esac
}
next_level() {
    # current, requested, seconds of lower demand, required hold
    if [ "$2" -ge "$1" ] || [ "$3" -ge "${4:-25}" ]; then echo "$2"; else echo "$1"; fi
}
fast_charge() {
    # Existing ROM policy uses a nominal 15 W start threshold, 8 W hold threshold.
    # Reject non-charging, missing, or implausible inputs.
    awk -v status="$1" -v ua="$2" -v uv="$3" -v actual="$4" -v old="$5" 'BEGIN {
        n=0
        if (status == 2 && ua ~ /^[0-9]+$/ && uv ~ /^[0-9]+$/ && ua <= 20000000 && uv <= 30000000) n=ua*uv/1000000000000;
        if (status == 2 && actual ~ /^[0-9]+([.][0-9]+)?$/ && actual <= 150 && actual > n) n=actual;
        print (status == 2 && n >= (old == 1 ? 8 : 15)) ? 1 : 0
    }'
}
in_game() {
    [ -n "$1" ] || return 1
    printf '%s\n' "$2" | awk -v pkg="$1" 'BEGIN{RS=";";FS="="} {
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", $1); if ($1==pkg) found=1
    } END{exit !found}'
}
# Read only the live HAL section; cached rows can be older and hotter.
# Limit control inputs to named on-board CPU cores on this firmware.
live_cpu() {
    awk '
      /^[[:space:]]*Current temperatures from HAL:[[:space:]]*$/ {live=1;next}
      live && /^[[:space:]]*Temperature\{/ {
        if ($0 !~ /mType=0, mName=CPU[0-7],/) next
        x=$0; sub(/^.*mValue=/,"",x); sub(/,.*/,"",x)
        if (x ~ /^[0-9]+(\.[0-9]+)?$/ && x+0 >= 0 && x+0 <= 125 &&
            (!found || x+0 > hottest)) {hottest=x+0;found=1}
        next
      }
      live && NF {exit}
      END {if(found) print hottest}'
}
# Thermal ownership and independent Android/game/charging requests are unchanged.
# Custom CPU thresholds may request cooling earlier, never later than defaults.
curve_defaults() { printf '%s\n' '50 60 67 75 82'; }
curve_valid() {
    [ "$#" -eq 5 ] || return 1
    for value in "$@"; do
        case "$value" in [3-8][0-9]) ;; *) return 1;; esac
    done
    [ "$1" -ge 35 ] && [ "$1" -le 50 ] && [ "$2" -le 60 ] &&
    [ "$3" -le 67 ] && [ "$4" -le 75 ] && [ "$5" -le 82 ] &&
    [ "$1" -lt "$2" ] && [ "$2" -lt "$3" ] &&
    [ "$3" -lt "$4" ] && [ "$4" -lt "$5" ]
}
curve_get() {
    curve_dir=${PREFS_DIR:-$D}
    if [ -n "$curve_dir" ] && [ -f "$curve_dir/.fan-curve" ] && [ ! -L "$curve_dir/.fan-curve" ] &&
       IFS=' ' read -r c1 c2 c3 c4 c5 rest < "$curve_dir/.fan-curve" &&
       [ -z "$rest" ] && curve_valid "$c1" "$c2" "$c3" "$c4" "$c5"; then
        printf '%s %s %s %s %s\n' "$c1" "$c2" "$c3" "$c4" "$c5"
    else
        curve_defaults
    fi
}
cpu_floor() {
    cf_temp=$1
    IFS=' ' read -r l1 l2 l3 l4 l5 <<EOF
$(curve_get)
EOF
    awk -v t="$cf_temp" -v a="$l1" -v b="$l2" -v c="$l3" -v d="$l4" -v e="$l5" 'BEGIN {
      if(t !~ /^[0-9]+(\.[0-9]+)?$/ || t+0>125) exit 1;
      print (t>=e ? 5 : t>=d ? 4 : t>=c ? 3 : t>=b ? 2 : t>=a ? 1 : 0);
    }'
}

session_expired() {
    [ "$1" = timed ] && [ "$2" -ge 2700 ]
}

# Keep the driver within its verified 0–5 range, even past 90°C.
requested_level() {
    request=$(target_level "$1" "$2") || return 1
    [ "$request" -ge "$3" ] || request=$3
    if [ "$4" = 1 ] && [ "$request" -lt 3 ]; then request=3; fi
    if [ "$5" = 1 ]; then request=5; fi
    printf '%s\n' "$request"
}

# raw CPU floor, Android severity, active game/charge, previous high floor,
# previous reading time, current time, current hottest CPU temperature.
confirm_cpu_floor() {
    if [ "$1" -lt 4 ] || [ "$2" -ne 0 ] || [ "$3" -eq 1 ]; then
        printf '%s\n' "$1"
        return
    fi
    if [ "$4" -ge 4 ] && [ "$5" -ge 0 ] && [ "$6" -ge "$5" ] &&
       [ "$(($6-$5))" -ge 2 ] && [ "$(($6-$5))" -le 12 ]; then
        if [ "$1" -le "$4" ]; then printf '%s\n' "$1"; else printf '%s\n' "$4"; fi
        return
    fi
    # Keep a strong first response to exceptional heat even in Android Normal.
    case "$7" in 9[0-9]|9[0-9].*|1[01][0-9]|1[01][0-9].*|12[0-5]|12[0-5].*) echo 4;; *) echo 3;; esac
}

# Android severity, fast charge, game, recent protection, age of game exit
# (-1 means no pending exit), consecutive seconds of lower demand.
cooldown_remaining() {
    if [ "$1" -gt 0 ] || [ "$2" -eq 1 ]; then
        remaining=$((25-$6))
    elif [ "$5" -ge 0 ]; then
        remaining=$((5-$5))
    elif [ "$4" -eq 1 ]; then
        remaining=0
    elif [ "$3" -eq 1 ]; then
        remaining=$((25-$6))
    else
        remaining=$((10-$6))
    fi
    if [ "$remaining" -gt 0 ]; then echo "$remaining"; else echo 0; fi
}

# A downshift requires a fresh CPU reading. Thermal escalation never waits.
level_after_hold() {
    if [ "$2" -lt "$1" ] && [ "$3" -ne 1 ]; then
        echo "$1"
    else
        next_level "$1" "$2" 0 "$4"
    fi
}
