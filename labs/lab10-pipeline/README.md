# Lab 10 — The fleet report

**Student:** Tolganay Nursapa
Pair: none
Machine: KOMPUTER (Windows 11 Pro), PowerShell 7.7.1
Date: 2026-12-18

One script, `scripts/Get-FleetReport.ps1`, reads a messy staff list and a machine inventory, measures the machine it runs on, and writes a clean CSV and an HTML report grouped by department.

## How to run it

Needs PowerShell 7 (`winget install --id Microsoft.PowerShell -e`). On Windows it reads the live data with `Get-CimInstance`; on Linux or macOS it uses .NET calls instead. Run it from any folder, by its full path:

```
pwsh -File <repo>\labs\lab10-pipeline\scripts\Get-FleetReport.ps1
```

All paths are built from `$PSScriptRoot`. I ran it from my home folder (`cd ~`) and it wrote both files to `output/`.

Before the first run, the only manual edit to the input: in `input/staff.csv`, row E1001, `CHANGE-ME` was replaced by my hostname `KOMPUTER`.

## What was wrong with the input

`staff.csv` has 25 data rows. I looked for problems with commands that change nothing.

| Problem | How I found it | Rows | What the script does |
|---|---|---|---|
| Same EmployeeId twice | `Group-Object EmployeeId \| Where-Object Count -gt 1` | E1007 (exact copy) and E1015 (second copy has a lower-case name and a space at the end): 2 extra rows | Normalises first, keeps the first row, counts the rest as duplicates |
| Department spelled many ways | `Group-Object Department -CaseSensitive`, with `[` `]` around the value so spaces are visible: 12 different non-empty spellings | `it`, `I.T.`, `Information Technology`, `FIN` (x2), `finance` with spaces, `Human Resources`, `sales` with a space: 8 rows | Lookup table maps each spelling to IT, Finance, HR, Sales or Logistics. A spelling not in the table is flagged, not guessed |
| Empty EmployeeId | `Where-Object { [string]::IsNullOrWhiteSpace($_.EmployeeId) }` | 1 (Arman Dzhaksybekov) | Flagged `empty EmployeeId` |
| Empty Department | same check on Department | 1 (E1017, Leila Suleimenova) | Flagged `empty Department` |
| Empty Hostname | same check on Hostname | 1 (E1014, Bauyrzhan Tokayev) | Flagged `empty Hostname` |
| Date as `dd.MM.yyyy` | `Where-Object HireDate -notmatch '^\d{4}-\d{2}-\d{2}$'` | 3: E1003, E1009, E1020 | Repaired to `yyyy-MM-dd` |
| Date as `03/04/2023` (day or month first? cannot know) | same check | 1: E1011 | Flagged `ambiguous HireDate`, not guessed |
| Date that does not exist | `[datetime]::TryParseExact(...)` on values that look like `yyyy-MM-dd` | 1: E1018, `2023-02-30` | Flagged `invalid HireDate` |
| E-mail in capitals | `Where-Object { $_.Email -cmatch '[A-Z]' }` | 1: E1009 | Repaired to lower case |
| Spaces around values | compared every field with its `.Trim()` | 3: E1006, E1011, the second E1015 | Everything is trimmed before anything else |
| Person whose machine did not report | found by the join in Step 4: hostname not in `inventory.csv` | 3: ALM-SAL-04, ALM-FIN-05 (E1018), ALM-HR-03 (E1019) | Flagged `no machine report`, row stays in the output |
| Machines nobody sits at | inventory hostnames that no person has | 2: ALM-OLD-07, ALM-MTG-01 | Listed separately in the report |

## Rows

| | Count |
|---|---|
| Rows in (`staff.csv`) | 25 |
| Duplicates removed | 2 |
| Rows flagged | 6 |
| Rows OK | 17 |

Check: in = OK + flagged + duplicates, so 25 = 17 + 6 + 2. The script stops with an error if these do not add up.

The 6 flagged rows and why:

| EmployeeId | Reason |
|---|---|
| (empty), Arman Dzhaksybekov | empty EmployeeId; no machine report |
| E1011 | ambiguous HireDate |
| E1014 | empty Hostname |
| E1017 | empty Department |
| E1018 | invalid HireDate; no machine report |
| E1019 | no machine report |

"Needs attention" (less than 10 GB free or more than 30 days uptime) lists 7 machines: ALM-FIN-02, ALM-HR-02, ALM-IT-04, ALM-IT-05, ALM-IT-06, ALM-LOG-01 and ALM-OLD-07. My own machine is not in it (365.9 GB free, uptime under one hour).

## What I did

1. Copied `staff.csv` and `inventory.csv` into `input/` and replaced `CHANGE-ME` with `KOMPUTER`.
2. Looked for problems in `staff.csv` with commands that change nothing (table above).
3. Ran the script by its full path from my home folder:

```
cd ~
pwsh -NoProfile -File C:\Users\Asus\Desktop\Githubrepo\labs\lab10-pipeline\scripts\Get-FleetReport.ps1
```

```
Rows in: 25 | duplicates removed: 2 | flagged: 6 | OK: 17
Written: C:\Users\Asus\Desktop\Githubrepo\labs\lab10-pipeline\output\fleet-clean.csv
Written: C:\Users\Asus\Desktop\Githubrepo\labs\lab10-pipeline\output\fleet-report.html
```

## Result

Both files were created in `output/`. My own row in `fleet-clean.csv` (E1001) shows the live measurement of this machine:

```
"E1001","Aruzhan Nurlanova","IT","a.nurlanova@innotech.kz","KOMPUTER","2021-09-01","Майкрософт Windows 11 Pro 10.0.22631","15.6","365.9","0","OK",""
```

## What did not work the first time

- `pwsh` was "command not found" in Git Bash. PowerShell 7 was installed only on my virtual machine, not on my computer. I installed it with `winget`, closed Git Bash and opened it again, and then `pwsh --version` printed 7.7.1.
- I pasted a command together with the output of the previous command (the `$` prompt included), so bash tried to run pieces of old output as commands and printed many `command not found` errors. Nothing was changed; I pasted only the command and it worked.
- The first run printed `WARNING: Parameter 'NoTypeInformation' is obsolete`. In PowerShell 7 that parameter does nothing. I removed it from `Export-Csv` and ran the script again; the warning was gone and the numbers stayed the same.
- I uploaded the script to GitHub through the website, so my local folder did not have it yet. `git pull` brought it to my computer.

## Evidence

- [input/staff.csv](input/staff.csv): the staff list with `KOMPUTER` in place of `CHANGE-ME`, the only manual edit.
- [input/inventory.csv](input/inventory.csv): the machine reports the script joins to.
- [output/fleet-clean.csv](output/fleet-clean.csv): one row per person after duplicates; shows the 17 OK and 6 FLAGGED rows with their reasons.
- [output/fleet-report.html](output/fleet-report.html): the report by department, with the summary, needs-attention list, machines without owner and flagged rows.

## Files

```
labs/lab10-pipeline/
├── README.md
├── scripts/Get-FleetReport.ps1
├── input/staff.csv          (with KOMPUTER in place of CHANGE-ME)
├── input/inventory.csv
└── output/
    ├── fleet-clean.csv
    └── fleet-report.html
```
