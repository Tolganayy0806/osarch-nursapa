#!/usr/bin/env bash
# Runs on the Ubuntu guest. Collects Lab 11 bash evidence into ~/lab11-evidence.
set -u
T="$HOME/tool.sh"
E="$HOME/lab11-evidence"
rm -rf "$E"; mkdir -p "$E"
cd "$HOME" || exit 1
run() { echo; echo "\$ $*"; "$@"; echo "[exit code: $?]"; }

{
  echo "Lab 11 - bash session"
  echo "Host: $(hostname)   Date: $(date '+%F %T %Z')"
  echo "OS: $(. /etc/os-release; echo "$PRETTY_NAME")   Kernel: $(uname -r)   User: $(id -un)"
  run "$T" 1
  run "$T" disk
  run "$T" 2 /var/log 5
  run "$T" largest /etc 3
  run "$T" 3
  run "$T" 4
  echo; echo "--- the interactive menu, fed with the answers 1, 2, /var/log, 4, q (a pipe, so the answers are not echoed) ---"
  printf '1\n2\n/var/log\n4\nq\n' | "$T"; echo "[exit code: $?]"
} > "$E/session-bash.txt" 2>&1

{
  echo "Lab 11 - bad input, bash version"
  run "$T" 9
  run "$T" disk,
  run "$T" 2 /nope
  run "$T" 2 /etc/hostname
  run "$T" 2 /etc 0
  run "$T" 2 /etc ten
  run "$T" 1 2 3 4
  mkdir -p "$HOME/lab11-noaccess" && chmod 000 "$HOME/lab11-noaccess"
  run "$T" 2 "$HOME/lab11-noaccess"
  chmod 755 "$HOME/lab11-noaccess"; rmdir "$HOME/lab11-noaccess"
  echo; echo "--- the ERR trap: a copy of the tool with one command forced to fail (false) inside show_users, to show that the trap names the line ---"
  sed 's|^show_users() {|show_users() {\n    false|' "$T" > /tmp/tool-trap-demo.sh; chmod +x /tmp/tool-trap-demo.sh
  run /tmp/tool-trap-demo.sh 4
  rm -f /tmp/tool-trap-demo.sh
} > "$E/bad-input-handling-bash.txt" 2>&1

{
  echo "Lab 11 - ShellCheck, bash version"
  if command -v shellcheck >/dev/null 2>&1; then
    echo "\$ shellcheck --version"; shellcheck --version | head -2
    echo; echo "\$ shellcheck $T"; shellcheck "$T"; echo "[exit code: $?]  (no output above = clean)"
  else
    echo "shellcheck is not installed on this machine"
  fi
} > "$E/shellcheck-clean.txt" 2>&1

{
  echo "Lab 11 - scheduled run, cron (Linux)"
  echo "Host: $(hostname)   Time now: $(date '+%F %T %Z')"
  rm -f "$HOME/tool-cron.log"
  ( crontab -l 2>/dev/null | grep -v lab11-marker; echo "* * * * * (date '+\%F \%T'; $T disk) >> $HOME/tool-cron.log 2>&1 # lab11-marker" ) | crontab -
  echo; echo "\$ crontab -l"; crontab -l
  echo; echo "Waiting 130 seconds for cron to fire at least twice..."
  sleep 130
  echo; echo "\$ cat ~/tool-cron.log   (timestamp line, then tool.sh disk output, per run)"; cat "$HOME/tool-cron.log"
  echo; echo "\$ journalctl -u cron --no-pager -n 6   (cron's own record that it started the job)"
  journalctl -u cron --no-pager -n 6 2>&1 || grep CRON /var/log/syslog | tail -n 6
  crontab -l | grep -v lab11-marker | crontab - 2>/dev/null || crontab -r
  echo; echo "(the test entry was removed afterwards: crontab -l now shows)"; crontab -l 2>&1
} > "$E/scheduled-run-proof-linux.txt" 2>&1

echo "DONE. Files:"; ls -l "$E"
