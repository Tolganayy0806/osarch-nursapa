# Lab 11 — One tool, two shells

**Pair:** [name of your pair, or "none, worked alone"]
**Driver first half:** [who typed first, or "me"]
**Machine:** `lab01` (Ubuntu, bash, ShellCheck 0.11.0, cron) and `DESKTOP-4467D2D` (Windows 11 Enterprise Evaluation, build 26300, Windows PowerShell 5.1)
**Date:** 2026-12-23

One small administration tool, written twice: `scripts/tool.sh` (bash) and `scripts/tool.ps1` (PowerShell). Four menu entries: disk usage, the largest files under a path, the last 20 log entries, who is logged on. Without arguments each shows a menu; with an argument it runs one entry and exits, which is how cron and the scheduled task call it. Exit codes: 0 success, 1 failed while working, 2 bad input.

## What I did

**1. Copied the bash tool to Ubuntu.** Git on Windows had changed its line endings (4174 bytes instead of 4066), so I removed the `\r` while copying:

```
$ sed 's/\r$//' tool.sh | ssh tolganay@192.168.134.129 'cat > ~/tool.sh && chmod +x ~/tool.sh && ls -l ~/tool.sh && file ~/tool.sh'
-rwxrwxr-x 1 tolganay tolganay 4066 Dec 23 11:02 /home/tolganay/tool.sh
/home/tolganay/tool.sh: Bourne-Again shell script, ASCII text executable
```

**2. ShellCheck on the bash tool:**

```
$ sudo apt-get install -y shellcheck
$ shellcheck /home/tolganay/tool.sh
[exit code: 0]  (no output above = clean)
```

**3. Ran every entry of both tools** and fed the menu with answers (`evidence/session-bash.txt`, `evidence/session-powershell.txt`). The Ubuntu run was done by `evidence/collect-bash.sh` over SSH, the Windows run by `evidence/collect-windows.ps1`:

```
$ ssh tolganay@192.168.134.129 'bash -s' < ~/Downloads/collect-bash.sh
PS C:\lab11> powershell -ExecutionPolicy Bypass -File C:\lab11\collect.ps1
```

**4. Bad input, both tools** (`evidence/bad-input-handling.txt`):

```
$ tool.sh 2 /nope
tool.sh: path '/nope' does not exist. Give an existing folder, for example /var/log.
[exit code: 2]

PS> tool.ps1 -Action Largest -Path C:\nope
tool.ps1: path 'C:\nope' does not exist. Give a folder that exists, for example C:\Windows\Temp.
[exit code: 2]

PS> tool.ps1 -Action Largest -Path C:\Windows\System32\config -Count 3
(note: 1 item(s) could not be read and were skipped)
[exit code: 0]

$ /tmp/tool-trap-demo.sh 4        (a copy of the tool with `false` forced inside show_users)
tool.sh: error on line 66: false failed
[exit code: 1]
```

**5. Scheduled one action in each system.** Linux, cron every minute:

```
$ crontab -l
* * * * * (date '+\%F \%T'; /home/tolganay/tool.sh disk) >> /home/tolganay/tool-cron.log 2>&1 # lab11-marker
$ cat ~/tool-cron.log
2026-12-23 11:06:01
== Disk usage ==
...
2026-12-23 11:07:01
== Disk usage ==
...
$ journalctl -u cron --no-pager -n 6
Dec 23 11:06:01 lab01 CRON[3089]: (tolganay) CMD ((date '+%F %T'; /home/tolganay/tool.sh disk) >> ...
Dec 23 11:07:01 lab01 CRON[3095]: (tolganay) CMD ((date '+%F %T'; /home/tolganay/tool.sh disk) >> ...
```

Windows, a scheduled task every minute (it runs `powershell.exe`, not `pwsh`, because the guest has Windows PowerShell 5.1):

```
PS> $a = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -Command `"$cmd`""
PS> $t = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 1) -RepetitionDuration (New-TimeSpan -Hours 1)
PS> Register-ScheduledTask -TaskName 'Lab11-Disk' -Action $a -Trigger $t
PS> Get-ScheduledTaskInfo Lab11-Disk
LastRunTime        : 12/23/2026 4:38:09 PM
LastTaskResult     : 0
NumberOfMissedRuns : 0
PS> Get-Content C:\lab11\tool-task.log
2026-12-23T16:37:08
Disk usage ...
2026-12-23T16:38:09
Disk usage ...
```

Both test entries were removed afterwards.

## Result

All four entries run in both shells, both tools refuse bad input with one line and exit code 2, `tool.sh` is ShellCheck-clean, and the scheduled run is proven on both systems.

### Menu comparison

| Menu entry | bash (`tool.sh`) | PowerShell (`tool.ps1`) |
|---|---|---|
| 1 Disk usage | `df -h -x tmpfs -x devtmpfs -x squashfs` | `Get-PSDrive -PSProvider FileSystem`, then calculated columns to turn bytes into GB |
| 2 Largest files under a path | `find -printf '%s\t%p\0' \| sort -z -rn \| head -z -n N`, then a `read -d ''` loop and `awk` for MB | `Get-ChildItem -File -Recurse \| Sort-Object Length -Descending \| Select-Object -First N` |
| 3 Last 20 log entries | `journalctl -n 20 --no-pager` (fallback `tail /var/log/syslog`) | `Get-WinEvent -LogName System -MaxEvents 20` |
| 4 Logged-on users | `who` | `quser`, and `Get-CimInstance Win32_ComputerSystem` if `quser` fails |
| Bad input | checks with `[[ ]]`, message to stderr, exit 2 | checks in a `Test-Input` function, message to stderr, exit 2 |
| Unexpected failure | `trap ... ERR` names the line and the command, exit 1 | `try/catch` prints the message, exit 1 |
| Schedule | one cron line | `New-ScheduledTaskAction`, `New-ScheduledTaskTrigger`, `Register-ScheduledTask` |

### Which shell was easier, and why

For **the ten largest files** PowerShell was clearly easier. `Get-ChildItem` returns file objects, so "sort by size" is `Sort-Object Length` and the file name is just the property `FullName`, whatever characters it has. In bash I had a line of text, not an object: the size and the name come in one string, so I had to separate them with a tab, end every record with a null byte (`-printf '\0'`, `sort -z`, `head -z`, `read -d ''`) so a name with a space cannot break the pipeline, and then use `awk` to turn bytes into megabytes. It works, but it took four careful details where PowerShell took one pipeline.

For **disk usage** bash was easier: `df -h` already prints human-readable sizes. `Get-PSDrive` gives numbers in bytes, so I had to write two calculated properties (`[math]::Round($_.Used / 1GB, 1)`) just to get a table I could read. For **the log**, both were one command, but the results differ: `journalctl` gives finished text lines, while `Get-WinEvent` gives objects whose `Message` spans several lines, so I cut it to the first line to keep the table readable. For **users** it was a draw: `who` is one word; `quser` is also plain text, and when it fails I fall back to a CIM object.

**Input checks** were easier in bash for one reason I did not expect. At first I used PowerShell's `ValidateSet` and `ValidateRange` attributes, as the lecture shows. In my test a refused value ended the script with exit code 1 and PowerShell's own error record instead of one short line, while the lecture asks for exit code 2 for bad input and a message a person can act on. So I moved the checks into the script, and now both tools print one line and exit with 2. **Scheduling** was shorter in cron: one line. The scheduled task needed three objects, and it does not write the tool's output anywhere, so I added a log redirect and a timestamp to prove it fired; in cron the `%` signs in `date` had to be escaped as `\%`.

## What did not work the first time

- **Line endings.** After `git pull` on Windows, `tool.sh` on my laptop had CRLF line endings (4174 bytes instead of 4066), which bash on Ubuntu would reject. I saw the size difference, matched it to the 108 lines of the file, and removed the `\r` when copying (`sed 's/\r$//'`). On Ubuntu `file` reported `ASCII text executable`, without CRLF.
- **Validation attributes** in PowerShell: the exit code was 1 and the message was PowerShell's, not mine. I rewrote the checks inside the script.
- **Getting files into the Windows guest.** Typing the script into the guest console was not an option, and the clipboard worked only from the guest to the laptop, not the other way. I fetched the script from GitHub with `iwr` and sent the results back through `scp` via the Ubuntu guest.
- **A wrong first copy.** My first `tool.ps1` in the guest was 102 bytes instead of about 5100: the clipboard still held three old lines. I noticed the size, and fetched the file again.

## Evidence

- [scripts/tool.sh](scripts/tool.sh): the bash tool, `set -Eeuo pipefail`, quoted variables, `trap ... ERR`, `usage` on `-h`.
- [scripts/tool.ps1](scripts/tool.ps1): the PowerShell tool, with comment-based help.
- [evidence/session-bash.txt](evidence/session-bash.txt): all four entries of `tool.sh` run on the Ubuntu guest, by number and by name, plus the menu fed with answers.
- [evidence/session-powershell.txt](evidence/session-powershell.txt): all four entries of `tool.ps1` run on the Windows guest (disk, the five largest files in `System32`, the System log, `quser`) and the menu.
- [evidence/bad-input-handling.txt](evidence/bad-input-handling.txt): bad entry, missing path, a file instead of a folder, `COUNT` 0 and `ten`, an unreadable folder, in both tools; exit code 2 for bad input, 1 for a failure, and the `ERR` trap naming line 66.
- [evidence/shellcheck-clean.txt](evidence/shellcheck-clean.txt): `shellcheck tool.sh` prints nothing and exits 0.
- [evidence/scheduled-run-proof.txt](evidence/scheduled-run-proof.txt): cron ran `tool.sh disk` twice (11:06:01, 11:07:01), confirmed by the cron journal; the Windows task `Lab11-Disk` ran twice (16:37:08, 16:38:09) with `LastTaskResult` 0; both test entries removed afterwards.
- [evidence/collect-bash.sh](evidence/collect-bash.sh) and [evidence/collect-windows.ps1](evidence/collect-windows.ps1): the scripts that ran the tools and wrote the files above, so the evidence can be reproduced.
