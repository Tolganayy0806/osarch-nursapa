# Lab 9 — The help-system scavenger hunt

**Student:** Tolganay Nursapa
**Date:** 2026-12-10
**Machine:** lab02-win11 (Windows 11 guest), PowerShell 7.7.1 (`pwsh`, run as administrator) and CMD
**Note on AI:** the instructor allowed AI assistance for this lab on 2026-12-10. All commands were run by me in my own VM and every path below is the real sequence of commands I ran, dead ends included.

Setup: `winget install --id Microsoft.PowerShell -e`, then `Update-Help -UICulture en-US -ErrorAction SilentlyContinue` in an administrator `pwsh`. `Get-Help Get-ChildItem -Examples` then showed real examples, so help was installed.

## Q1
**Answer:** `Stop-Service`; the `-Force` parameter ("Forces the cmdlet to stop a service even if that service has dependent services").
**Path:** `Get-Command *service*` → `Get-Help Stop-Service -Parameter *`

## Q2
**Answer:** `Get-Command -Noun Process` (returns Debug-, Get-, Start-, Stop-, Wait-Process).
**Path:** `Get-Help Get-Command -Parameter *` (found `-Noun`) → `Get-Command -Noun Process` (verified)

## Q3
**Answer:** `-Recurse` goes into subfolders ("Gets the items in the specified locations and in all child items of the locations"); `-Depth` limits how many levels ("determines the number of subdirectory levels that are included in the recursion").
**Path:** `Get-Help Get-ChildItem -Examples` (examples 3 and 8 use `-Recurse` and `-Depth`) → `Get-Help Get-ChildItem -Parameter Recurse` → `Get-Help Get-ChildItem -Parameter Depth`

## Q4
**Answer:** `Get-ChildItem -Hidden` ("To get only hidden items, use the Hidden parameter or the Attributes parameter with the Hidden property"). `-Force` is not the answer: it only allows hidden and system items to be shown alongside normal ones.
**Path:** `Get-Help Get-ChildItem -Parameter *` (candidates: `-Hidden`, `-Force`, `-Attributes`) → read the `-Hidden` and `-Force` descriptions → chose `-Hidden` because of the word "only"

## Q5
**Answer:** `?` = `Where-Object`, `%` = `ForEach-Object`, `sort` = `Sort-Object`.
**Path:** `Get-Alias -Name ?, %, sort`. The output also listed `h` = `Get-History` and `r` = `Invoke-History`, and `%` twice, because `?` is a wildcard for any single character in `-Name`; those extra lines are not part of the answer.

## Q6
**Answer:** `Get-Content -Tail 10 <file>`. `-Tail` ("Specifies the number of lines from the end of a file", alias `-Last`). The opposite parameter is `-TotalCount` (aliases `-First`, `-Head`), which takes lines from the beginning.
**Path:** `Get-Command *content*` (Get-Content among the cmdlets) → `Get-Help Get-Content -Parameter *` (found `-Tail`)

## Q7
**Answer:** `about_Comparison_Operators`; `-ceq` is the case-sensitive equality operator ("To make a comparison operator case-sensitive, add a c after the -. For example, -ceq is the case-sensitive version of -eq"). Plain `-eq` is case-insensitive by default.
**Path:** `Get-Help about_*comparison*` (empty, dead end) → `Get-Help about_*` (only Pester and WSMan topics shown, the core about_ topics were missing) → `Update-Help -Module Microsoft.PowerShell.Core -UICulture en-US -Force` (installs the missing core help) → `Get-Help about_*comparison*` (now shows ABOUT_COMPARISON_OPERATORS)

## Q8
**Answer:** `WorkingSet64` (alias `WS`): the physical memory the process is currently using.
**Path:** `Get-Process | Get-Member` (listed `WS = WorkingSet64`, `PM = PagedMemorySize64`, `VM = VirtualMemorySize64`, `NPM = NonpagedSystemMemorySize64`, and the properties `WorkingSet`, `WorkingSet64`, `PrivateMemorySize64`, `PeakWorkingSet64`) → picked `WorkingSet64` because the working set is the memory in RAM currently held by the process; `PM`, `VM` and `NPM` measure paged, virtual and non-paged memory

## Q9
**Answer:** `Get-Process | Sort-Object -Property CPU -Descending | Select-Object -First 5 -Property Name, CPU`
**Path:** `Get-Help Sort-Object -Examples` (example 3 sorts `Get-Process` by `WS`; example 4 shows `-Descending`) → `Get-Help Select-Object -Parameter First` (takes the first N objects) → assembled the pipeline and ran it. Output: explorer 19.27, pwsh 18.00, WindowsTerminal 17.45, SearchHost 5.59, StartMenuExperienceHost 5.25.

## Q10
**Answer:** `Test-NetConnection -ComputerName <host> -Port <number>` (the `-Port` parameter, alias `RemotePort`; also `-CommonTCPPort` for named ports). In PowerShell 7, `Test-Connection -TargetName <host> -TcpPort <number>` does the same ("The cmdlet attempts to make a TCP connection to the specified port on the target. Returns $true if a connection is made").
**Path:** `Get-Command *connection*` (two candidates: `Test-NetConnection`, `Test-Connection`) → `Get-Help Test-NetConnection -Parameter *Port*` (found `-Port` and `-CommonTCPPort`) → `Get-Help Test-Connection -Parameter *Port*` (found `-TcpPort`, so both work; I chose `Test-NetConnection -Port` as the main answer because that cmdlet is made for testing network ports)

## Q11
**Answer:** `Import-Csv`; the `-Delimiter` parameter, with the semicolon in single quotes: `Import-Csv -Path file.csv -Delimiter ';'`. (Alternative: `-UseCulture`, which uses the current culture's list separator.)
**Path:** `Get-Command *csv*` (`Import-Csv` reads a file; `Export-Csv` writes one; `ConvertFrom-Csv` parses text) → `Get-Help Import-Csv -Parameter *` (found `-Delimiter`: "To specify a semicolon (;), enclose it in single quotation marks")

## Q12
**Answer:** `Get-ExecutionPolicy -List` shows on my machine: MachinePolicy = Undefined, UserPolicy = Undefined, Process = Undefined, CurrentUser = Undefined, LocalMachine = RemoteSigned (so the effective policy is RemoteSigned). The topic that explains the scopes is `about_Execution_Policies` (section "Execution policy scope and precedence").
**Path:** `Get-Command *executionpolicy*` (`Get-ExecutionPolicy`, `Set-ExecutionPolicy`) → `Get-Help Get-ExecutionPolicy -Parameter *` (found `-List`: "Gets all execution policy values for the session") → `Get-ExecutionPolicy -List` → `Get-Help about_*execution*` (found `about_Execution_Policies`)

## Q13
**Answer:** `Get-WinEvent -LogName System -MaxEvents 20`
**Path:** `Get-Command *event*` (`Get-WinEvent` among the cmdlets; the familiar `Get-EventLog` is not available in PowerShell 7) → `Get-Help Get-WinEvent -Parameter LogName` (selects the log) → `Get-Help Get-WinEvent -Parameter MaxEvents` ("maximum number of events that are returned") → ran the command

## Q14
**Answer:** `Get-Date` returns a `System.DateTime` object; the method `AddDays(double value)` gives a date N days away: `(Get-Date).AddDays(30)`. It returned Saturday, January 9, 2027 on 2026-12-10.
**Path:** `Get-Date | Get-Member` (first line `TypeName: System.DateTime`; methods `Add`, `AddDays`, `AddHours`, `AddMonths` …) → `(Get-Date).AddDays(30)` (verified)

## Q15
**Answer:** `-WhatIf` ("Displays a message that describes the effect of the command, instead of executing the command"; alias `wi`). It is documented in `about_CommonParameters`, section "Risk management parameters" (together with `-Confirm`). Example from that topic: `Remove-Item Date.csv -WhatIf`.
**Path:** saw `-WhatIf` ("Shows what would happen if the cmdlet runs. The cmdlet is not run.") in the output of `Get-Help Stop-Service -Parameter *` during Q1 → `Get-Help about_*common*` (found ABOUT_COMMONPARAMETERS, where `-WhatIf` is listed under "Risk management parameters")

## Three questions in CMD

The help output I used is saved in [evidence/cmd-equivalents.txt](evidence/cmd-equivalents.txt).

### Q3 in CMD (subfolders and depth)
**CMD command:** `dir /S` (equivalent of `-Recurse`).
**Path:** `dir /?` (two screens, it pauses at "Press any key to continue") → switch `/S`: "Displays files in specified directory and all subdirectories". There is **no equivalent of `-Depth`**: I read every switch in `dir /?` (`/A /B /C /D /L /N /O /P /Q /R /S /T /W /X /4`) and none limits the number of levels.

### Q4 in CMD (hidden files only)
**CMD command:** `dir /A:H`.
**Path:** `dir /?` → the `/A` switch with the attribute list ("H Hidden files") → `dir /? | findstr /i "hidden"` to save that line → ran `dir /A:H` on my Desktop: it listed only the hidden `desktop.ini` and none of my normal files, so it shows hidden files only.

### Q13 in CMD (last 20 System log entries)
**CMD command:** none found in the built-in help.
**Path:** `help | findstr /i event` → printed nothing → `help | findstr /i log` → printed nothing. So the list of CMD's built-in commands has nothing for the event log. (Windows ships an external program, `wevtutil.exe`, that reads event logs, but `help` does not list it, so CMD's own help gave me no way to discover it.) A mistake I made on the way: I typed `cd %USERPROFILE%\Desktop` in `pwsh` instead of CMD and got `Set-Location: Cannot find path 'C:\Windows\System32\%USERPROFILE%\Desktop'`, because `%USERPROFILE%` is a CMD variable and PowerShell does not expand it.

## Closing paragraph: which shell was harder

CMD was harder to get an answer out of, and the clearest cases were Q3 and Q13. For Q3, `Get-Help Get-ChildItem -Parameter Depth` gave me a full sentence about limiting recursion levels, while `dir /?` is a long screen of one-letter switches that stops at "Press any key to continue"; after reading all of them I found `/S` for subfolders but nothing that limits depth, so I could not prove from the help alone that CMD has no equivalent. For Q13, `Get-Command *event*` led me to `Get-WinEvent` in one step, but `help | findstr /i event` and `help | findstr /i log` printed nothing, so the CMD help list gave me no way even to discover a command for the event log. PowerShell was not always easy either: for Q7, `Get-Help about_*comparison*` came back empty until I ran `Update-Help -Module Microsoft.PowerShell.Core`, so PowerShell's help only works once its files are installed, while CMD's help is built in and needs no setup.

## What did not work the first time

- Q7: `Get-Help about_*comparison*` returned nothing, and `Get-Help about_*` listed only Pester and WSMan topics. The first `Update-Help` had been run with `-ErrorAction SilentlyContinue`, which hid that the core help was not installed. Running `Update-Help -Module Microsoft.PowerShell.Core -UICulture en-US -Force` fixed it (this also fixed Q12 and Q15, which need `about_` topics).
- Q5: `?` in `Get-Alias -Name` acts as a wildcard, so unrelated aliases (`h`, `r`) appeared in the output.
- CMD part: first typed the CMD commands in `pwsh` (see Q13 in CMD above).

## Evidence

- [evidence/cmd-equivalents.txt](evidence/cmd-equivalents.txt): the CMD help output I used for the three CMD questions (`dir /?` for Q3, the `hidden` line for Q4, and the empty `help` searches for Q13).
