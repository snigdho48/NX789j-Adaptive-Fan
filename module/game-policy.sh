# App matching shared by controller and WebUI commands.
G="${PREFS_DIR:-$D}/.game-cooling"
game_key() {
    case "$1" in *[!A-Za-z0-9_.]*) return 1;; esac
    [ "${#1}" -le 160 ] && printf '%s\n' "$1" | grep -Eq '^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$'
}
game_space() { "$BB" timeout 2 settings --user 0 get system gamespace_game_list 2>/dev/null; }
game_choice() {
    selection=$(cat "$G/$1" 2>/dev/null) || selection=auto
    case "$selection" in add|exclude) printf '%s\n' "$selection";; *) printf 'auto\n';; esac
}
game_category() {
    "$BB" timeout 2 cmd game list-modes "$1" 2>/dev/null |
       awk -v pkg="$1" '$1==pkg && $2=="current" && $3=="mode:" && /available game modes: \[/ { found=1 } END { exit !found }'
}
foreground_game_candidate() {
    power=$(dumpsys -t 2 power 2>/dev/null) || return 1
    printf '%s\n' "$power" | grep -q 'mWakefulness=Awake' || return 1
    activities=$(dumpsys -t 2 activity activities 2>/dev/null) || return 1
    printf '%s\n' "$activities" | awk '
      /^[[:space:]]*Display #[0-9]+/ { display=$2 }
      /mKeyguardShowing=true|mShowingLockscreen=true|mAodShowing=true/ { locked=1 }
      /mKeyguardShowing=false/ { keyguard=1 }
      /topResumedActivity/ && display=="#0" {
        for(i=1;i<NF;i++) if($i=="u0" && $(i+1) ~ /^[A-Za-z0-9_.]+\//) {
          split($(i+1),parts,"/"); if(pkg=="" || pkg==parts[1]) pkg=parts[1]; else ambiguous=1
        }
      }
      END { if (!locked && keyguard && !ambiguous && pkg!="") print pkg; else exit 1 }'
}
