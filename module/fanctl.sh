#!/system/bin/sh
# Hardware writes are confined to the guarded fan session.
PATH=/system/bin:/system/xbin
export PATH
umask 077
D=$(/system/bin/dirname "$0")
. "$D/fan-policy.sh" || exit 1
BB=/data/adb/ksu/bin/busybox
. "$D/prefs.sh" && prefs_open || { printf '%s\n' 'Could not open Control Deck preferences.'; exit 1; }
AUTO="$PREFS_DIR/.fan-autostart"
. "$D/game-policy.sh" || exit 1
. "$D/loglib.sh" || exit 1
R="$D/.fan-session"
LOG="$D/.fan-status"
STOP="$R/stop"

PAUSE="$D/.fan-paused-boot"
FAULT="$D/.fan-fault-boot"
RUNLOCK="$D/.fan-run.lock"
WATCHLOCK="$D/.fan-watch.lock"
boot_token() { cat /proc/sys/kernel/random/boot_id 2>/dev/null; }
marked_now() { [ -n "$2" ] && [ "$(cat "$1" 2>/dev/null)" = "$2" ]; }
mark_now() { [ -n "$2" ] && printf '%s\n' "$2" > "$1"; }
launch_watch() {
    "$BB" nohup /system/bin/sh "$D/fanctl.sh" _boot </dev/null >/dev/null 2>&1 &
}
F=/sys/kernel/fan
SLIDER=/sys/devices/platform/soc/soc:gpio_keys_nubia/GamekeyStatus
awk() { "$BB" awk "$@"; }
NATIVE_APK=/system_ext/app/NubiaParts/NubiaParts.apk
PREF=/data/user/0/org.lineageos.nubia.parts/shared_prefs/org.lineageos.nubia.parts_preferences.xml
say() { printf '%s\n' "$*"; }
status() {
    grep -m 1 '^' "$LOG" 2>/dev/null || say 'Stopped. No session has started.'
}
report() {
    case "$*" in
      "Stopped: Could not verify fan state."*|"Stopped: could not verify fan control."*|\
      "Stopped: could not verify fan release."*|"Stopped: unable to verify cooling."*|\
      "Stopped: No valid Android thermal data."*|"Stopped: invalid thermal reading."*)
         mark_now "$FAULT" "$(boot_token)" || : ;;
    esac
    previous=$(head -n 1 "$LOG" 2>/dev/null)
    [ "$previous" = "$*" ] && return 0
    printf '%s\n' "$*" > "$LOG"
    log_event fan "$*"
}
flag_off() { grep -Eq "<boolean name=\"$1\" value=\"false\"[[:space:]]*/>" "$PREF"; }
gate() {
    [ -x "$BB" ] || { say 'KernelSU BusyBox not found.'; return 1; }
    [ "$(id -u)" = 0 ] || { say 'KernelSU root bridge is unavailable.'; return 1; }
    [ "$(getprop ro.product.device)" = NX789J ] &&
    [ "$(getprop ro.product.vendor.device)" = NX789J ] ||
        { say 'Expected NX789J device and vendor identifiers. No fan writes allowed.'; return 1; }
    [ -r "$NATIVE_APK" ] ||
        { say 'This ROM does not expose the supported system NubiaParts cooling interface. Use built-in cooling.'; return 1; }
    [ ! -e "$D/disable" ] && [ ! -e "$D/remove" ] ||
        { say 'Module is disabled.'; return 1; }
    [ "$(am get-current-user 2>/dev/null)" = 0 ] &&
    [ "$(am get-started-user-state 0 2>/dev/null)" = RUNNING_UNLOCKED ] ||
        { say 'Only the unlocked Android owner profile is supported.'; return 1; }
    [ -r "$PREF" ] ||
        { say 'Built-in REDMAGIC Tools settings are not readable. Open it and unlock the owner profile.'; return 1; }
    flag_off fan_manual && flag_off fan_games && flag_off fan_charging ||
        { say 'All three built-in fan toggles must be explicitly off for a module session.'; return 1; }
    ! grep -Eq '<boolean name="fan_temperature" value="true"' "$PREF" ||
        { say 'Turn off the built-in temperature fan option before starting.'; return 1; }
    grep -Eq '<string name="slider_action">(none|dnd|torch|perf|fan)</string>' "$PREF" ||
        { say 'Unknown slider assignment. No fan writes allowed.'; return 1; }
    add_on=$(pm list packages -e --user 0 com.evolution.redmagictools 2>/dev/null) ||
        { say 'Cannot verify the third-party REDMAGIC Tools state.'; return 1; }
    [ -z "$add_on" ] ||
        { say 'Disable or uninstall the separately installed REDMAGIC Tools add-on first.'; return 1; }
    [ -r "$F/fan_enable" ] && [ -w "$F/fan_enable" ] &&
    [ -r "$F/fan_speed_level" ] && [ -w "$F/fan_speed_level" ] ||
        { say 'This kernel or SELinux does not allow fan control. No fan writes allowed.'; return 1; }
    return 0
}
# The ROM does not expose a fan-ownership lock. This guards every write, and
# never writes while the stock slider or a raised thermal profile claims cooling.
native_owner() {
    action=$(sed -n 's/.*<string name="slider_action">\([^<]*\)<.*/\1/p' "$PREF")
    live_profile=$(getprop sys.nubia.thermal_profile)
    live_tuning=$(getprop sys.nubia.perf_tuning)
    case "$live_tuning" in performance|extreme|ultra)
        say 'Native performance cooling is active.'; return 0;; esac
    case "$live_profile" in
      balanced) ;;
      '') if ! grep -Eq '<string name="perf_mode">balanced</string>' "$PREF"; then
            # Some NubiaParts builds leave thermal_profile unset until the first
            # change. For the Performance slider only, require positive evidence
            # of live Balanced tuning and rule out an active thermal override.
            if [ "$action" != perf ] || [ "$live_tuning" != balanced ] ||
               [ "$(cat "$SLIDER" 2>/dev/null)" != 0 ] ||
               ! awk 'NF>=6 {seen=1} $5=="/vendor/etc/thermal-engine.conf" {raised=1} END {exit !(seen&&!raised)}' /proc/1/mountinfo; then
                say 'Cannot confirm a balanced native cooling profile. Waiting without writing.'; return 0
            fi
          fi ;;
      *) say 'Native performance cooling is active.'; return 0 ;;
    esac
    case "$action" in
      fan|perf)
        physical=$(cat "$SLIDER" 2>/dev/null)
        case "$physical" in
          0) ;;
          1) say 'Physical slider is on. The ROM has fan priority.'; return 0 ;;
          *) say 'Physical slider state is unreadable. Waiting without writing.'; return 0 ;;
        esac ;;
      none|dnd|torch) ;;
      *) say 'Slider changed during the session. Waiting without writing.'; return 0 ;;
    esac
    # Guard saved non-balanced profiles without a slider: the live property can lag.
    if [ "$action" != perf ] && grep -q '<string name="perf_mode">' "$PREF" &&
         ! grep -Eq '<string name="perf_mode">balanced</string>' "$PREF"; then
         say 'A raised ROM profile is selected. Waiting for Balanced.'; return 0
    fi
    return 1
}
still_ours() {
    gate >/dev/null && ! native_owner >/dev/null && read_fan && [ "$observed" = "$mine" ]
}
severity_from_dump() { awk '/^[[:space:]]*Thermal Status:/ {print $NF;exit}'; }
temperature() { dumpsys -t 2 thermalservice | severity_from_dump; }
auto_status() { if [ -d "$AUTO" ]; then say on; else say off; fi; }
boot_ready() {
    [ -d "$AUTO" ] && [ ! -e "$D/disable" ] && [ ! -e "$D/remove" ] &&
    [ "$(getprop sys.boot_completed)" = 1 ] &&
    [ "$(am get-started-user-state 0 2>/dev/null)" = RUNNING_UNLOCKED ]
}
read_fan() {
    enabled=$(cat "$F/fan_enable" 2>/dev/null) || return 1
    driver_level=$(cat "$F/fan_speed_level" 2>/dev/null) || return 1
    case "$enabled:$driver_level" in
      0:0) observed=0 ;;
      0:[1-5]|1:0) observed=pending ;;
      1:[1-5]) observed=$driver_level ;;
      *) return 1 ;;
    esac
}
write_fan() {
    # Inputs are canonical levels from policy. Read back after each change.
    case "$1" in
      0) printf '0\n' > "$F/fan_speed_level" &&
         gate >/dev/null && ! native_owner >/dev/null && printf '0\n' > "$F/fan_enable" ;;
      [1-5])
        if [ "$observed" = 0 ]; then
            printf '1\n' > "$F/fan_enable" || return 1
            gate >/dev/null && ! native_owner >/dev/null || return 1
        fi
        printf '%s\n' "$1" > "$F/fan_speed_level" ;;
      *) return 1 ;;
    esac
}
game_now() {
    game=0; game_boost=0
    foreground=$(foreground_game_candidate)
    game_key "$foreground" || return 0
    current_games=$(game_space)
    if in_game "$foreground" "$current_games"; then game=1; fi
    choice=$(game_choice "$foreground")
    case "$choice" in
      exclude) return 0;; # Game Space can still request normal adaptive cooling.
      add) game=1;;
      auto)
        if [ -d "$G/.manual-only" ]; then return 0; fi
        if [ "$game" != 1 ]; then
          if [ "$foreground" != "$cached_game_pkg" ] || [ "$((now-cached_game_at))" -ge 60 ]; then
            cached_game_pkg=$foreground; cached_game_at=$now; cached_game=0
            if game_category "$foreground"; then cached_game=1; fi
          fi
          game=$cached_game
        fi ;;
    esac
    if [ "$game" = 1 ] && [ -d "$G/.max" ]; then game_boost=1; fi
}
charging_now() {
    info=$(dumpsys -t 2 battery) || { echo 0; return; }
    stat=$(printf '%s\n' "$info" | awk '/^[[:space:]]*status:/ {print $NF;exit}')
    ua=$(printf '%s\n' "$info" | awk '/Max charging current:/ {print $NF;exit}')
    uv=$(printf '%s\n' "$info" | awk '/Max charging voltage:/ {print $NF;exit}')
    value=0
    if [ "$stat" = 2 ]; then
      ma=$(cat /sys/class/power_supply/battery/current_now 2>/dev/null)
      mv=$(cat /sys/class/power_supply/battery/voltage_now 2>/dev/null)
      value=$(awk -v i="$ma" -v v="$mv" 'BEGIN {
        if(i ~ /^-?[0-9]+$/ && v ~ /^[0-9]+$/ && v >= 2500000 && v <= 20000000 && i >= -20000000 && i <= 20000000) print (i<0 ? -i:i)*v/1000000000000; else print 0
      }')
    fi
    fast_charge "$stat" "$ua" "$uv" "$value" "$1"
}
now_seconds() { awk '{print int($1)}' /proc/uptime; }
session() {
    mine=0; charge=0; owned=0; idle_samples=0; last_cpu_floor=0; last_high_sample=-1; last_high_level=0; protected_recent=0; previous_game=0; game_exit_at=-1
    session_mode=$1
    cached_game_pkg=; cached_game_at=0; cached_game=0
    started=$(now_seconds)
    lower_since=-1
    trap 'rm -f "$STOP" "$R/boot-id"; rmdir "$R" 2>/dev/null' EXIT
    trap ': > "$STOP"' HUP INT TERM
    while [ -d "$R" ]; do
        if [ -f "$D/disable" ] || [ -f "$D/remove" ] || marked_now "$PAUSE" "$(boot_token)"; then : > "$STOP"; fi
        issue=$(gate) || { report "Stopped: $issue Restore built-in cooling."; return; }
        now=$(now_seconds)
        if session_expired "$session_mode" "$((now-started))"; then : > "$STOP"; fi
        if reason=$(native_owner); then
            owned=0; idle_samples=0; lower_since=-1; last_cpu_floor=0; last_high_sample=-1; last_high_level=0; protected_recent=0; previous_game=0; game_exit_at=-1
            if [ -f "$STOP" ]; then report 'Stopped. The ROM owns cooling; no fan writes were made.'; return; fi
            report "Standby: $reason"
            sleep 5; continue
        fi
        if ! read_fan; then
            report 'Stopped: Could not verify fan state. Restore stock cooling.'
            return
        fi
        if [ "$owned" = 1 ] && [ "$observed" != "$mine" ]; then
            owned=0; idle_samples=0; lower_since=-1; last_cpu_floor=0; last_high_sample=-1; last_high_level=0; protected_recent=0; previous_game=0; game_exit_at=-1
            report 'Standby: Another controller changed the fan. Waiting for it to release.'
        fi
        if [ "$owned" = 0 ]; then
            if [ -f "$STOP" ]; then report 'Stopped while in standby. Fan left unchanged.'; return; fi
            if [ "$observed" != 0 ]; then
                idle_samples=0; report 'Standby: Waiting for the ROM to release the fan.'
                sleep 5; continue
            fi
            idle_samples=$((idle_samples+1))
            if [ "$idle_samples" -lt 2 ]; then
                report 'Standby: Verifying the fan is off before takeover.'
                sleep 5; continue
            fi
            owned=1; mine=0; lower_since=-1
            report 'Adaptive fan has taken over.'
        fi
        thermal_dump=$(dumpsys -t 2 thermalservice 2>/dev/null) || thermal_dump=''
        severity=$(printf '%s\n' "$thermal_dump" | severity_from_dump)
        case "$severity" in [0-6]) ;; *)
            report 'Stopped: No valid Android thermal data. Fan left unchanged; restore stock cooling.'; return;;
        esac
        charge=$(charging_now "$charge")
        game_now
        active=0
        if [ "$game" = 1 ] || [ "$charge" = 1 ]; then active=1; fi
        if [ "$severity" -gt 0 ] || [ "$charge" -eq 1 ]; then protected_recent=1; fi
        delay=5
        now=$(now_seconds)
        cpu=$(printf '%s\n' "$thermal_dump" | live_cpu)
        fresh_cpu=0
        if raw_floor=$(cpu_floor "$cpu"); then
            fresh_cpu=1
            floor=$(confirm_cpu_floor "$raw_floor" "$severity" "$active" "$last_high_level" "$last_high_sample" "$now" "$cpu")
            if [ "$raw_floor" -ge 4 ] && [ "$severity" = 0 ] && [ "$active" = 0 ]; then
                last_high_sample=$now; last_high_level=$raw_floor
            else
                last_high_sample=-1; last_high_level=0
            fi
            last_cpu_floor=$floor
            cpu_note="CPU minimum level $floor"
            if [ "$raw_floor" -ge 4 ]; then
                cpu_note="$cpu_note; sampled $cpu °C"
            fi
            if [ "$raw_floor" != "$floor" ]; then
                delay=2
                cpu_note="$cpu_note; rechecking CPU level $raw_floor"
            fi
        else
            floor=$last_cpu_floor
            last_high_sample=-1; last_high_level=0
            cpu_note="Live CPU unavailable; last CPU minimum $floor"
        fi
        if [ -f "$STOP" ]; then
          if [ "$severity" -le 1 ] && [ "$floor" -eq 0 ]; then
            if [ "$mine" != 0 ]; then
              still_ours && write_fan 0 &&
                 read_fan && [ "$observed" = 0 ] ||
                 { report 'Stopped: could not verify fan release. Restore built-in cooling.'; return; }
            fi
            report 'Stopped safely. Re-enable built-in game and charging cooling when not using a module session.'
            return
          fi
          report 'Stop pending: device is still warm. Cooling until Android reports light or no thermal stress and the CPU drops below the fan threshold.'
          pending=$(target_level "$severity" 0)
          [ "$pending" -ge "$floor" ] || pending=$floor
          if [ "$mine" -lt "$pending" ]; then
              still_ours && write_fan "$pending" &&
                read_fan && [ "$observed" = "$pending" ] ||
                { report 'Stopped: unable to verify cooling. Restore built-in cooling.'; return; }
              mine=$pending
          fi
          sleep 5
          continue
        fi
        desired=$(requested_level "$severity" "$active" "$floor" "$charge" "$game_boost") || { report 'Stopped: invalid thermal reading.'; return; }
        if [ "$game" = 1 ]; then
            game_exit_at=-1
        elif [ "$previous_game" = 1 ]; then
            game_exit_at=$now
        fi
        previous_game=$game
        game_age=-1
        [ "$game_exit_at" -lt 0 ] || game_age=$((now-game_exit_at))
        if [ "$desired" -ge "$mine" ]; then lower_since=-1;
        elif [ "$lower_since" -lt 0 ]; then lower_since=$now; fi
        elapsed=0
        [ "$lower_since" -lt 0 ] || elapsed=$((now-lower_since))
        remaining=$(cooldown_remaining "$severity" "$charge" "$game" "$protected_recent" "$game_age" "$elapsed")
        level=$(level_after_hold "$mine" "$desired" "$fresh_cpu" "$remaining")
        if [ "$level" != "$desired" ]; then
            if [ "$fresh_cpu" -eq 1 ]; then
                cpu_note="$cpu_note; cooldown to level $desired (at least $remaining s left)"
            else
                cpu_note="$cpu_note; waiting for a fresh CPU reading before downshift"
            fi
        fi
        if [ "$level" != "$mine" ]; then
            if ! still_ours; then
                owned=0; idle_samples=0; lower_since=-1; last_cpu_floor=0; last_high_sample=-1; last_high_level=0; protected_recent=0; previous_game=0; game_exit_at=-1
                report 'Standby: ownership changed before the fan write.'
                sleep 5; continue
            fi
            write_fan "$level" && read_fan && [ "$observed" = "$level" ] ||
               { report 'Stopped: could not verify fan control. Restore built-in cooling.'; return; }

            mine=$level
            lower_since=-1
        fi
        if [ "$fresh_cpu" = 1 ] && [ "$level" = "$desired" ] && [ "$severity" = 0 ] && [ "$charge" = 0 ]; then
            protected_recent=0
            [ "$game_age" -lt 5 ] || game_exit_at=-1
        fi
        report "Active · fan level $mine · thermal status $severity · game $game · game boost $game_boost · fast charge $charge · $cpu_note"
        sleep "$delay"
    done
}
readiness_report() {
    say "Phone: $(getprop ro.product.model)"
    rom=$(getprop ro.evolution.build.version)
    say "ROM: ${rom:-$(getprop ro.build.display.id)}"
    if [ -r "$PREF" ]; then
      for k in fan_manual fan_games fan_charging; do
        if flag_off "$k"; then say "$k: off"; else say "$k: not explicitly off"; fi
      done
    else say 'Built-in settings: unreadable'; fi
    if [ -w "$F/fan_enable" ] && [ -w "$F/fan_speed_level" ]; then
      say 'Fan device nodes: writable'
    else say 'Fan device nodes: not writable'; fi
    issue=$(gate)
    if [ "$?" = 0 ]; then say 'Ownership checks passed.'; else say "Blocked: $issue"; fi
    if reason=$(native_owner); then say "Standby: $reason"; fi
    if read_fan; then say "Fan hardware level: $observed"; else say 'Fan hardware state: unverified'; fi
    if [ -x "$BB" ]; then
        dump=$(dumpsys -t 2 thermalservice 2>/dev/null) || dump=''
        cpu=$(printf '%s\n' "$dump" | live_cpu)
        say "Android thermal status: $(printf '%s\n' "$dump" | severity_from_dump)"
        say "Live hottest CPU core: ${cpu:-unavailable}${cpu:+ °C}"
    fi
}
curve_access() {
    [ "$(id -u)" = 0 ] && [ "$(getprop ro.product.device)" = NX789J ] &&
       [ "$(getprop ro.product.vendor.device)" = NX789J ] &&
       [ "$(am get-current-user 2>/dev/null)" = 0 ] &&
       [ "$(am get-started-user-state 0 2>/dev/null)" = RUNNING_UNLOCKED ] &&
       [ ! -e "$D/disable" ] && [ ! -e "$D/remove" ] ||
       { say 'Curve editing requires an unlocked owner profile on NX789J.'; return 1; }
}
run_bridge_probe() { /system/bin/sh "$D/fan-bridge.sh" probe; }
case "$1" in
 check|report|start)
    . "$D/fan-route.sh" || exit 1
    route=$(fan_route "$1" 2>&1) || { say "$route"; exit 1; }
    case "$route" in
        bridge) exec /system/bin/sh "$D/fanctl-bridge.sh" "$@" ;;
        legacy) ;;
        *) say 'Unknown fan backend. No fan writes allowed.'; exit 1 ;;
    esac
    ;;
esac

case "$1" in
 curve_get) curve_access && curve_get ;;
 curve_set)
    shift
    curve_access || exit 1
    curve_valid "$@" ||
       { say 'Use five increasing whole temperatures: at least 35°C, up to 50/60/67/75/82°C.'; exit 2; }
    temp=$(mktemp "$PREFS_DIR/.fan-curve.XXXXXX") || exit 1
    if ! printf '%s %s %s %s %s\n' "$@" > "$temp" || ! mv -f "$temp" "$PREFS_DIR/.fan-curve"; then
        rm -f "$temp"
        say 'Could not save the fan curve.'
        exit 1
    fi
    log_event fan "Custom CPU thresholds saved: $* °C"
    curve_get ;;
 curve_reset)
    curve_access || exit 1
    rm -f "$PREFS_DIR/.fan-curve" || exit 1
    log_event fan 'Default CPU thresholds restored.'
    curve_get ;;
 report) readiness_report ;;
 autostart_status) auto_status ;;
 autostart_on)
    [ "$(id -u)" = 0 ] && [ -x "$BB" ] || exit 1
    [ "$(getprop ro.product.device)" = NX789J ] && [ "$(getprop ro.product.vendor.device)" = NX789J ] || exit 1
    [ ! -e "$D/disable" ] && [ ! -e "$D/remove" ] || { say 'Module is disabled.'; exit 1; }
    [ -d "$AUTO" ] || mkdir "$AUTO" || exit 1
    rm -f "$PAUSE" || exit 1
    launch_watch
    auto_status ;;
 autostart_off)
    [ ! -d "$AUTO" ] || rmdir "$AUTO" || exit 1
    auto_status ;;
 _boot)
    [ -x "$BB" ] && [ "$(id -u)" = 0 ] || exit 1
    exec 8>"$WATCHLOCK" || exit 1
    "$BB" flock -n 8 8>&8 || exit 0
    boot_id=$(boot_token)
    [ -n "$boot_id" ] || exit 1
    while [ ! -e "$D/disable" ] && [ ! -e "$D/remove" ]; do
        if boot_ready && ! marked_now "$PAUSE" "$boot_id" && ! marked_now "$FAULT" "$boot_id"; then
            # This probe only takes a lock. It never touches hardware.
            if "$BB" flock -n "$RUNLOCK" /system/bin/true; then
                if result=$(/system/bin/sh "$D/fanctl.sh" start auto 8>&-); then
                    log_event fan 'Auto-start launched after readiness checks.'
                elif ! marked_now "$PAUSE" "$boot_id" && ! marked_now "$FAULT" "$boot_id" &&
                       [ -d "$AUTO" ] &&
                       "$BB" flock -n "$RUNLOCK" /system/bin/true; then
                    report "Waiting for Auto-start: $result"
                fi
            fi
            sleep 15
        else
            sleep 30
        fi
    done ;;

 check)
    gate || exit 1
    [ "$(pm path --user 0 org.lineageos.nubia.parts 2>/dev/null)" = "package:$NATIVE_APK" ] ||
        { say 'Cannot verify the active system NubiaParts app. Use built-in cooling.'; exit 1; }
    dump=$(dumpsys -t 2 thermalservice 2>/dev/null) || { say 'Android thermal service is unavailable.'; exit 1; }
    case "$(printf '%s\n' "$dump" | severity_from_dump)" in [0-6]) ;; *) say 'No valid Android thermal reading.'; exit 1;; esac
    cpu_floor "$(printf '%s\n' "$dump" | live_cpu)" >/dev/null ||
        { say 'No valid live CPU temperature. Use built-in cooling.'; exit 1; }
    read_fan || { say 'Cannot verify the fan hardware state.'; exit 1; }
    if reason=$(native_owner); then say "Ready to start in standby. $reason"
    elif [ "$observed" != 0 ] && [ ! -d "$R" ]; then say 'Ready to start in standby until the fan is off.'
    else say 'Ready. Adaptive fan can take over after confirming idle.'; fi;;
 start)
    gate || exit 1
    [ ! -e "$D/disable" ] && [ ! -e "$D/remove" ] || { say 'Module is disabled.'; exit 1; }
    [ -x "$BB" ] || { say 'KernelSU BusyBox not found.'; exit 1; }
    [ "$(pm path --user 0 org.lineageos.nubia.parts 2>/dev/null)" = "package:$NATIVE_APK" ] ||
        { say 'Cannot verify the active system NubiaParts app. Use built-in cooling.'; exit 1; }
    dump=$(dumpsys -t 2 thermalservice 2>/dev/null) || { say 'Android thermal service is unavailable.'; exit 1; }
    case "$(printf '%s\n' "$dump" | severity_from_dump)" in [0-6]) ;; *) say 'No valid Android thermal reading.'; exit 1;; esac
    cpu_floor "$(printf '%s\n' "$dump" | live_cpu)" >/dev/null ||
        { say 'No valid live CPU temperature. Use built-in cooling.'; exit 1; }
    boot_id=$(boot_token)
    [ -n "$boot_id" ] || { say 'Unable to verify this boot session.'; exit 1; }
    exec 9>"$RUNLOCK" || { say 'Cannot open the fan session lock.'; exit 1; }
    "$BB" flock -n 9 9>&9 || { say 'Adaptive cooling already has a session.'; exit 1; }
    if [ "$2" = auto ]; then
        [ -d "$AUTO" ] && ! marked_now "$PAUSE" "$boot_id" && ! marked_now "$FAULT" "$boot_id" ||
            { say 'Auto-start is paused or disabled.'; exit 1; }
    else
        rm -f "$PAUSE" "$FAULT" || exit 1
    fi
    read_fan || { say 'Cannot verify the fan hardware state.'; exit 1; }
    if [ -d "$R" ]; then
        [ ! -L "$R" ] || { say 'Unexpected fan session directory.'; exit 1; }
        # The process lock is authoritative. Remove only known session files.
        rm -f "$STOP" "$R/boot-id"
        rmdir "$R" || { say 'Unexpected files in stale fan session. No fan writes allowed.'; exit 1; }
    fi
    mkdir "$R" || exit 1
    printf '%s\n' "$boot_id" > "$R/boot-id" || { rm -f "$R/boot-id"; rmdir "$R"; exit 1; }
    if marked_now "$PAUSE" "$boot_id"; then
        rm -f "$R/boot-id"
        rmdir "$R" 2>/dev/null || :
        say 'Adaptive cooling was paused.'
        exit 1
    fi
    run_mode=timed
    [ ! -d "$AUTO" ] || run_mode=persistent
    report 'Session starting. Waiting for fan ownership.'
    if [ "$run_mode" = persistent ]; then
        log_event fan 'Continuous session requested. No fixed time limit.'
    fi
    "$BB" nohup /system/bin/sh "$D/fanctl.sh" _run "$run_mode" 9>&9 </dev/null >/dev/null 2>&1 &
    status;;
 _run)
    # Inherit the process lock from start; never accept a worker without it.
    "$BB" flock -n 9 9>&9 || exit 1
    case "$2" in timed|persistent) [ -d "$R" ] && session "$2";; *) exit 2;; esac ;;
 stop)
    mark_now "$PAUSE" "$(boot_token)" || exit 1
    if [ -d "$R" ]; then
        : > "$STOP"; say 'Stop requested. A warm phone will keep cooling until safe.'
    else
        report 'Stopped manually. Auto-start paused until the next boot or Start.'
        status
    fi;;
 status) status;;
 *) exit 2;;
esac
