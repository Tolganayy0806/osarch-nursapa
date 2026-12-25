# Labs 11 + 12 — One tool, two shells, one new employee

One small admin tool written twice: `scripts/tool.sh` (bash) and `scripts/tool.ps1` (PowerShell). It shows the state of the machine, and it onboards a new employee. Machines: Ubuntu guest `lab01` and Windows 11 guest `DESKTOP-4467D2D` (Windows PowerShell 5.1). Worked alone, 2026-12-25.

## 1. How to run it

| Entry | bash | PowerShell |
|---|---|---|
| Disk usage | `./tool.sh disk` | `.\tool.ps1 -Action Disk` |
| Largest files under a path | `./tool.sh largest /var/log 5` | `.\tool.ps1 -Action Largest -Path C:\Windows -Count 5` |
| Last 20 log entries | `./tool.sh log` | `.\tool.ps1 -Action Log` |
| Who is logged on | `./tool.sh users` | `.\tool.ps1 -Action Users` |
| Show one account and its groups | `./tool.sh check dabenova` | `.\tool.ps1 -Action Check -UserName dabenova` |
| Onboard a new employee | `sudo ./tool.sh newuser dabenova` | `.\tool.ps1 -Action NewUser -UserName dabenova` (as Administrator) |

With no argument both tools show a menu. Help: `./tool.sh -h`, `Get-Help .\tool.ps1 -Examples`. Exit codes: 0 success, 1 failed while working (also: not root / not Administrator), 2 bad input, 3 the account already exists. The user name is always a parameter, never written in the script; it must match `^[a-z][a-z0-9]{2,15}$`. `largest` and `log` carry over from the earlier version of the tool.

## 2. End state

Written before the code. This is what the account must look like when `newuser dabenova` is done.

| Item | Linux | Windows | Why |
|---|---|---|---|
| Account | `dabenova` | `dabenova` | The name comes from the command line, so the same script onboards anyone. |
| Groups | its own group `dabenova` + `staff` | `Users` + `staff` | Own group (Linux): files the person creates belong to a group nobody else is in. `staff`: the one task that needs it is using the files and folders shared by all employees. `Users` (Windows): the one task that needs it is to log on and run ordinary programs. Nothing else. |
| Administrator rights | not in `sudo` (nor `admin`, `wheel`, `root`) | not in `Administrators` | Least privilege: a new employee's work needs no administrator rights, and a mistake or a stolen password must not be able to change the whole machine. |
| Home directory | `/home/dabenova`, owner `dabenova`, mode `750` | none created by the tool (Windows creates the profile at first logon) | `750` keeps other users out of the person's files; on Windows there is nothing to set before the first logon. |
| Password | set by the administrator (hidden prompt, or `ONBOARD_PASSWORD` for unattended runs, never in the script or the repo); must be changed at first login (`chage -d 0`) | same (`net user ... /logonpasswordchg:yes`) | The administrator knows the first password, only the employee knows the next one. |
| Second run | refuses with exit code 3 and changes nothing | the same | Running the script again must never overwrite an existing account. |

## 3. Which shell was easier

- **disk.** bash was easier: `df -h` already prints the table I wanted, in one command. PowerShell needed `Get-PSDrive` plus arithmetic for used and free GB, and it also listed `D:` and `E:` with 0 GB free, which `df` does not show.
- **users.** bash was easier to write: `who` is one word. PowerShell's `quser` gives names and a state, but it can be missing or empty, so the tool falls back to the console user from CIM. (In this run `who` printed the number `1000` instead of `tolganay`, see section 4.)
- **check.** bash was easier: `id`, `getent passwd`, `ls -ld` and `id -nG` each answer one question in one line. In PowerShell the details come from `net user` and the groups from `Get-LocalGroupMember`, which I had to wrap in try/catch because it can fail on a group member it cannot resolve.
- **newuser.** bash was easier: `useradd -m -G staff`, `chpasswd`, `chage -d 0` and `chmod 750` are four small commands. PowerShell needed `New-LocalUser`, two `Add-LocalGroupMember` calls, then `net user` for the password flags, because `New-LocalUser` has no "must change password at first logon" option.

`largest` and `log` stayed as in the earlier version of the tool.

## 4. What did not work the first time

- **Windows: "Password required: No".** My first Windows run created the account with `Password required No` in `net user`, which means the account could have an empty password. I added `net user ... /passwordreq:yes` (lines 176-177 of `tool.ps1`). The output of the first run was overwritten by the second run; the final `session-windows.txt` shows `Password required Yes`.
- **Windows: the dash in the message.** `tool.ps1` first had the character "–" typed in the source. Windows PowerShell 5.1 reads a UTF-8 file without BOM as ANSI, so the character would come out as garbage. I now build it with `[char]0x2013`. The console still prints it as a plain "-", so the message in `session-windows.txt` is `3-16`, one character different from the bash message `3–16`.
- **Linux: `users` shows `1000`, not the name.** In `session-linux.txt` the entry `users` prints `1000 seat0` and `1000 tty1`. The `log` entry in the same file shows `apparmor="DENIED"` for `profile="who"` reading `/etc/passwd` at that moment, which fits: `who` could not turn the number into a name. I did not change the tool for this; the entry works, only the name column is the number.
- **Files from Windows to Linux.** Git on Windows saves the scripts with CRLF line endings. Before the bash script ran on Ubuntu I removed the `\r` with `sed` while copying (the size was then exactly 7757 bytes, the same as in the repository).

## 5. Evidence

- `evidence/session-linux.txt`: menu, entries, bad calls, and the four onboarding steps with before/after and a diff.
- `evidence/session-windows.txt`: the same on Windows (a PowerShell transcript).
- `evidence/shellcheck.txt`: ShellCheck 0.11.0 on `tool.sh`, exit code 0.
- `evidence/scheduled.txt`: `disk` run by cron and by a scheduled task, with the schedule removed afterwards.
- `evidence/collect-linux.sh`, `evidence/collect-windows.ps1`: the scripts that produced these files.

## 3. Which shell was easier

- **disk.** bash was easier: `df -h` already prints the table I wanted, in one command. PowerShell needed `Get-PSDrive` plus arithmetic for used and free GB, and it also listed `D:` and `E:` with 0 GB free, which `df` does not show.
- **users.** bash was easier to write: `who` is one word. PowerShell's `quser` gives names and a state, but it can be missing or empty, so the tool falls back to the console user from CIM. (In this run `who` printed the number `1000` instead of `tolganay`, see section 4.)
- **check.** bash was easier: `id`, `getent passwd`, `ls -ld` and `id -nG` each answer one question in one line. In PowerShell the details come from `net user` and the groups from `Get-LocalGroupMember`, which I had to wrap in try/catch because it can fail on a group member it cannot resolve.
- **newuser.** bash was easier: `useradd -m -G staff`, `chpasswd`, `chage -d 0` and `chmod 750` are four small commands. PowerShell needed `New-LocalUser`, two `Add-LocalGroupMember` calls, then `net user` for the password flags, because `New-LocalUser` has no "must change password at first logon" option.

`largest` and `log` stayed as in the earlier version of the tool.

## 4. What did not work the first time

- **Windows: "Password required: No".** My first Windows run created the account with `Password required No` in `net user`, which means the account could have an empty password. I added `net user ... /passwordreq:yes` (lines 176-177 of `tool.ps1`). The output of the first run was overwritten by the second run; the final `session-windows.txt` shows `Password required Yes`.
- **Windows: the dash in the message.** `tool.ps1` first had the character "–" typed in the source. Windows PowerShell 5.1 reads a UTF-8 file without BOM as ANSI, so the character would come out as garbage. I now build it with `[char]0x2013`. The console still prints it as a plain "-", so the message in `session-windows.txt` is `3-16`, one character different from the bash message `3–16`.
- **Linux: `users` shows `1000`, not the name.** In `session-linux.txt` the entry `users` prints `1000 seat0` and `1000 tty1`. The `log` entry in the same file shows `apparmor="DENIED"` for `profile="who"` reading `/etc/passwd` at that moment, which fits: `who` could not turn the number into a name. I did not change the tool for this; the entry works, only the name column is the number.
- **Files from Windows to Linux.** Git on Windows saves the scripts with CRLF line endings. Before the bash script ran on Ubuntu I removed the `\r` with `sed` while copying (the size was then exactly 7757 bytes, the same as in the repository).

## 5. Evidence

- `evidence/session-linux.txt`: menu, entries, bad calls, and the four onboarding steps with before/after and a diff.
- `evidence/session-windows.txt`: the same on Windows (a PowerShell transcript).
- `evidence/shellcheck.txt`: ShellCheck 0.11.0 on `tool.sh`, exit code 0.
- `evidence/scheduled.txt`: `disk` run by cron and by a scheduled task, with the schedule removed afterwards.
- `evidence/collect-linux.sh`, `evidence/collect-windows.ps1`: the scripts that produced these files.
