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
