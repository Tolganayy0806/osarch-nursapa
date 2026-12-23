#!/usr/bin/env bash
# tool.sh - one small admin tool, four menu entries:
#   1 disk     disk usage
#   2 largest  the largest files under a path
#   3 log      the last 20 log entries
#   4 users    who is logged on
# Without arguments it shows a menu. With an argument it runs one entry and exits
# (this is how cron calls it).  Exit codes: 0 success, 1 failed while working, 2 bad input.
set -Eeuo pipefail

# Report the failing line and command. -E makes the trap work inside functions too.
trap 'echo "tool.sh: error on line $LINENO: $BASH_COMMAND failed" >&2' ERR

usage() {
    cat >&2 <<USAGE
usage: $(basename "$0") [ENTRY [PATH [COUNT]]]
  no arguments     show a menu
  ENTRY            1|disk  2|largest  3|log  4|users
  PATH             folder for 'largest' (default: current folder)
  COUNT            how many files for 'largest' (default 10)
  -h, --help       show this help
USAGE
}

# Print the message to standard error and stop with the given exit code (default 2 = bad input).
fail() { local code="${2:-2}"; echo "tool.sh: $1" >&2; exit "$code"; }

show_disk() {
    echo "== Disk usage =="
    df -h -x tmpfs -x devtmpfs -x squashfs
}

show_largest() {
    local dir="${1:-.}" count="${2:-10}"
    [[ -e "$dir" ]] || fail "path '$dir' does not exist. Give an existing folder, for example /var/log."
    [[ -d "$dir" ]] || fail "'$dir' is a file, not a folder. Give a folder path."
    [[ -r "$dir" ]] || fail "no permission to read '$dir'. Try a folder you own, or run with sudo." 1
    [[ "$count" =~ ^[1-9][0-9]*$ ]] || fail "COUNT must be a whole number above 0, got '$count'."
    local err size path skipped
    err="$(mktemp)"
    echo "== The $count largest files under $dir =="
    # Names end with a null byte (-printf '\0', sort -z, head -z, read -d ''), so spaces or newlines
    # in a file name cannot break the pipeline. find's own errors go to a file and are counted.
    while IFS=$'\t' read -r -d '' size path; do
        printf '%10.1f MB  %s\n' "$(awk -v s="$size" 'BEGIN { print s / 1048576 }')" "$path"
    done < <({ find "$dir" -type f -printf '%s\t%p\0' 2>"$err" || true; } | sort -z -rn | head -z -n "$count")
    skipped="$(wc -l < "$err")"
    rm -f "$err"
    if (( skipped > 0 )); then
        echo "(note: $skipped item(s) could not be read and were skipped)"
    fi
}

show_log() {
    echo "== Last 20 log entries =="
    if command -v journalctl >/dev/null 2>&1; then
        journalctl -n 20 --no-pager || fail "cannot read the journal. Add your user to the 'systemd-journal' group, or run with sudo." 1
    elif [[ -r /var/log/syslog ]]; then
        tail -n 20 /var/log/syslog
    else
        fail "no readable log found: no journalctl, and /var/log/syslog is missing or not readable." 1
    fi
}

show_users() {
    echo "== Logged-on users =="
    local out
    out="$(who)"
    if [[ -z "$out" ]]; then echo "(nobody is logged on)"; else echo "$out"; fi
}

run_entry() {
    local choice="$1" dir="${2:-.}" count="${3:-10}"
    case "$choice" in
        1|disk)    show_disk ;;
        2|largest) show_largest "$dir" "$count" ;;
        3|log)     show_log ;;
        4|users)   show_users ;;
        *) fail "'$choice' is not a menu entry. Use 1-4 or disk, largest, log, users." ;;
    esac
}

if [[ $# -ge 1 ]]; then
    case "$1" in
        -h|--help) usage; exit 0 ;;
    esac
    if [[ $# -gt 3 ]]; then usage; fail "too many arguments."; fi
    run_entry "$@"
    exit 0
fi

while true; do
    echo
    echo "1) Disk usage"
    echo "2) Largest files under a path"
    echo "3) Last 20 log entries"
    echo "4) Logged-on users"
    echo "q) Quit"
    read -r -p "Choose: " choice || fail "no input received." 1
    if [[ "$choice" == q || "$choice" == Q ]]; then echo "Bye."; exit 0; fi
    dir="."
    if [[ "$choice" == 2 || "$choice" == largest ]]; then
        read -r -p "Path [.]: " dir || fail "no input received." 1
        dir="${dir:-.}"
    fi
    # A bad entry or path must not close the menu: the message is shown and the menu returns.
    ( run_entry "$choice" "$dir" ) || true
done
