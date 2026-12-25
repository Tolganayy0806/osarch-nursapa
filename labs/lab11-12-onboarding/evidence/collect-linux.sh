#!/usr/bin/env bash
# Collects the Linux evidence for Labs 11+12. Run on the Ubuntu guest from the sudo user's home,
# where tool.sh was copied:   sudo bash collect-linux.sh
# It writes session-linux.txt, shellcheck.txt and scheduled-linux.txt into ~/l12-evidence.
# The first password is random, passed in the environment, and never printed or stored.
set -u
[[ $EUID -eq 0 ]] || { echo "collect-linux.sh: run it with sudo" >&2; exit 1; }
U="${SUDO_USER:?run it with sudo from a normal account}"
H="$(getent passwd "$U" | cut -d: -f6)"
T="$H/tool.sh"
OUT="$H/l12-evidence"
NEW=dabenova
[[ -x "$T" ]] || { echo "collect-linux.sh: $T is missing or not executable" >&2; exit 1; }
rm -rf "$OUT"; mkdir -p "$OUT"

# Start from a clean machine. This clean-up is not part of the evidence.
userdel -r "$NEW" >/dev/null 2>&1; groupdel staff >/dev/null 2>&1; groupdel "$NEW" >/dev/null 2>&1
ONBOARD_PASSWORD="Tmp-$(head -c 9 /dev/urandom | base64)"; export ONBOARD_PASSWORD

tu()    { echo; echo "\$ ./tool.sh $*"; sudo -u "$U" "$T" "$@" 2>&1; echo "[exit code: $?]"; }
troot() { echo; echo "\$ sudo ./tool.sh $*"; "$T" "$@" 2>&1; echo "[exit code: $?]"; }
snap() {
    echo "-- accounts with UID 1000 or more (getent passwd)"
    getent passwd | awk -F: '$3 >= 1000 && $3 < 65534 { print $1 ":" $3 ":" $4 ":" $6 ":" $7 }'
    echo "-- groups staff and $NEW (getent group)"
    getent group staff "$NEW" || echo "(none of them exists)"
    echo "-- home directories (mode owner:group path)"
    stat -c '%A %U:%G %n' /home/*
}

{
    echo "Lab 11+12 - Linux session"
    echo "Host: $(hostname)   Date: $(date '+%F %T %Z')   OS: $(. /etc/os-release; echo "$PRETTY_NAME")   Run by: $U"
    echo; echo "== the menu, once (the answers 5, $NEW, q are fed by a pipe, so they are not echoed) =="
    printf '5\n%s\nq\n' "$NEW" | sudo -u "$U" "$T" 2>&1; echo "[exit code: $?]"
    echo; echo "######## entries ########"
    tu disk; tu users; tu largest /var/log 3; tu log
    echo; echo "######## help and bad calls ########"
    tu -h; tu dsk; tu check; tu check 1x; tu newuser "Dana Abenova"
    echo; echo "######## onboarding, in the order of the brief ########"
    snap > "$OUT/before.tmp"
    echo; echo "--- state before"; cat "$OUT/before.tmp"
    echo; echo "### 1. check before: the account does not exist"; tu check "$NEW"
    echo; echo "### 2a. newuser by a normal user: one line, not a crash"; tu newuser "$NEW"
    echo; echo "### 2b. newuser with sudo: the onboarding"; troot newuser "$NEW"
    snap > "$OUT/after.tmp"
    echo; echo "### 3. check after, to compare with the end-state table in the README"; troot check "$NEW"
    echo; echo "--- state after"; cat "$OUT/after.tmp"
    echo; echo "--- diff -u before after: exactly the end state, nothing else"; diff -u "$OUT/before.tmp" "$OUT/after.tmp"
    echo; echo "### 4. newuser again: it must refuse and change nothing"; troot newuser "$NEW"
    snap > "$OUT/after2.tmp"
    echo; echo "--- diff -u after (first run) after (second run)"
    if diff -u "$OUT/after.tmp" "$OUT/after2.tmp"; then echo "(no differences: the second run changed nothing)"; fi
} > "$OUT/session-linux.txt" 2>&1
rm -f "$OUT"/*.tmp

( cd "$H" && { shellcheck tool.sh; echo "exit $?"; } ) > "$OUT/shellcheck.txt" 2>&1

{
    echo "Lab 11+12 - scheduled run, cron (Linux)"
    echo "Host: $(hostname)   Time now: $(date '+%F %T %Z')"
    rm -f "$H/disk.log"
    ( crontab -u "$U" -l 2>/dev/null | grep -v 'tool.sh disk'; echo "* * * * * $T disk >> $H/disk.log 2>&1" ) | crontab -u "$U" -
    echo; echo '$ crontab -l'; crontab -u "$U" -l
    echo; echo "Waiting 130 seconds so that cron fires at least twice..."
    sleep 130
    echo; echo '$ cat ~/disk.log'; cat "$H/disk.log"
    echo; echo '$ journalctl -u cron --no-pager -n 6   (cron'"'"'s own record of the runs, with times)'
    journalctl -u cron --no-pager -n 6 2>&1
    crontab -u "$U" -l | grep -v 'tool.sh disk' | crontab -u "$U" -
    echo; echo "(the line was removed again; crontab -l now shows:)"; crontab -u "$U" -l 2>&1
} > "$OUT/scheduled-linux.txt" 2>&1

chown -R "$U":"$U" "$OUT"
echo "DONE. Files in $OUT:"; ls -l "$OUT"
