#!/usr/bin/env bash
set -euo pipefail
trap 'echo "tool.sh: error on line $LINENO" >&2' ERR
set -o errtrace   # without this the ERR trap would stay silent inside functions

# tool.sh - one small admin tool.
#   ./tool.sh disk                  disk usage
#   ./tool.sh largest [PATH [N]]    the N (default 10) largest files under PATH (default .)
#   ./tool.sh log                   the last 20 log entries
#   ./tool.sh users                 who is logged on
#   ./tool.sh check USER            show one account and its groups
#   sudo ./tool.sh newuser USER     onboard a new employee (see README: End state)
# Without arguments it shows a menu.
# Exit codes: 0 success, 1 failed while working, 2 bad input, 3 account already exists.

USER_RE='^[a-z][a-z0-9]{2,15}$'
GROUP_NAME="staff"
ADMIN_GROUPS=(sudo admin wheel root)

usage() {
    cat >&2 <<USAGE
usage: $(basename "$0") [ENTRY [ARGUMENT...]]
  (no arguments)           show a menu
  disk                     disk usage
  largest [PATH [COUNT]]   the largest files under PATH (default .), COUNT default 10
  log                      the last 20 log entries
  users                    who is logged on
  check USER               show one account and its groups
  newuser USER             onboard a new employee (run with sudo)
  -h, --help               show this help
USAGE
}

# Message to standard error, then stop with the given exit code (default 2 = bad input).
fail() { local code="${2:-2}"; echo "tool.sh: $1" >&2; exit "$code"; }

require_user() {
    local entry="$1" user="${2:-}"
    [[ -n "$user" ]] || fail "give a user name, for example: tool.sh $entry dabenova"
    [[ "$user" =~ $USER_RE ]] || fail "user name must be 3–16 lowercase letters or digits, got '$user'"
}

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

check_account() {
    local user="$1" home groups_now admin="no" g
    echo "== Account check: $user =="
    if ! id "$user" >/dev/null 2>&1; then
        echo "account '$user': does not exist"
        return 0
    fi
    echo "account '$user': exists"
    id "$user"
    echo "passwd entry: $(getent passwd "$user")"
    home="$(getent passwd "$user" | cut -d: -f6)"
    ls -ld "$home" 2>/dev/null || echo "home directory '$home' is missing"
    groups_now=" $(id -nG "$user") "
    echo "groups:$groups_now"
    for g in "${ADMIN_GROUPS[@]}"; do
        if [[ "$groups_now" == *" $g "* ]]; then admin="yes ($g)"; fi
    done
    echo "administrator rights: $admin"
    if [[ $EUID -eq 0 ]]; then
        chage -l "$user"
    else
        echo "(password aging is shown only when run with sudo)"
    fi
}

new_user() {
    local user="$1" pw home groups_now g aging mode
    [[ $EUID -eq 0 ]] || fail "creating an account needs root. Run: sudo ./tool.sh newuser $user" 1
    if id "$user" >/dev/null 2>&1; then
        fail "account '$user' already exists - nothing changed." 3
    fi
    pw="${ONBOARD_PASSWORD:-}"
    if [[ -z "$pw" ]]; then
        read -r -s -p "First password for $user (it must be changed at first login): " pw || fail "no password received." 1
        echo
    fi
    [[ -n "$pw" ]] || fail "the first password must not be empty."

    getent group "$GROUP_NAME" >/dev/null || groupadd "$GROUP_NAME"
    useradd -m -s /bin/bash -G "$GROUP_NAME" "$user"
    home="$(getent passwd "$user" | cut -d: -f6)"
    # From here on, a failure removes the half-made account again.
    if ! { printf '%s:%s\n' "$user" "$pw" | chpasswd && chage -d 0 "$user" && chmod 750 "$home"; }; then
        userdel -r "$user" 2>/dev/null || true
        fail "could not finish onboarding '$user'; the account was removed again." 1
    fi
    pw=""

    # Verify the end state instead of assuming it.
    groups_now=" $(id -nG "$user") "
    [[ "$groups_now" == *" $GROUP_NAME "* ]] || fail "verification failed: '$user' is not in '$GROUP_NAME'." 1
    for g in "${ADMIN_GROUPS[@]}"; do
        [[ "$groups_now" != *" $g "* ]] || fail "verification failed: '$user' is in '$g'." 1
    done
    mode="$(stat -c '%a' "$home")"
    [[ "$mode" == "750" ]] || fail "verification failed: $home has mode $mode, not 750." 1
    aging="$(chage -l "$user")"
    [[ "$aging" == *"must be changed"* ]] || fail "verification failed: the password change at first login is not set." 1
    echo "== Onboarded '$user' =="
    check_account "$user"
}

run_entry() {
    local entry="$1"
    case "$entry" in
        disk)    show_disk ;;
        largest) show_largest "${2:-.}" "${3:-10}" ;;
        log)     show_log ;;
        users)   show_users ;;
        check)   require_user check "${2:-}"; check_account "$2" ;;
        newuser) require_user newuser "${2:-}"; new_user "$2" ;;
        *)       fail "'$entry' is not an entry. Use disk, largest, log, users, check or newuser." ;;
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
    echo "4) Who is logged on"
    echo "5) Show one account and its groups"
    echo "6) Onboard a new employee (needs sudo)"
    echo "q) Quit"
    read -r -p "Choose: " choice || fail "no input received." 1
    arg1=""
    case "$choice" in
        q|Q) echo "Bye."; exit 0 ;;
        1) entry=disk ;;
        2) entry=largest; read -r -p "Path [.]: " arg1 || fail "no input received." 1; arg1="${arg1:-.}" ;;
        3) entry=log ;;
        4) entry=users ;;
        5) entry=check; read -r -p "User name: " arg1 || fail "no input received." 1 ;;
        6) entry=newuser; read -r -p "User name: " arg1 || fail "no input received." 1 ;;
        *) echo "tool.sh: '$choice' is not a menu entry. Type 1-6 or q." >&2; continue ;;
    esac
    # A bad answer must not close the menu: the message is shown and the menu returns.
    ( run_entry "$entry" "$arg1" ) || true
done
