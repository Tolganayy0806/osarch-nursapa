# Runs on the Windows 11 guest. Collects Lab 11 PowerShell evidence into C:\lab11\evidence
# and puts everything on the clipboard (one text, files separated by "#### FILE name" lines).
$ErrorActionPreference = 'Continue'
Set-Location C:\lab11
$E = 'C:\lab11\evidence'
Remove-Item $E -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Path $E | Out-Null
$tool = 'powershell -NoProfile -ExecutionPolicy Bypass -File C:\lab11\tool.ps1'

# Runs tool.ps1 in a child PowerShell, merges its error stream with cmd so nothing is reformatted,
# and prints the exit code.
function Run([string]$toolArgs, [string]$script = $tool) {
    "PS> tool.ps1 $toolArgs"
    $o = cmd /c "$script $toolArgs 2>&1"
    $o
    "[exit code: $LASTEXITCODE]"
    ''
}

$os = (Get-CimInstance Win32_OperatingSystem)
& {
    'Lab 11 - PowerShell session'
    "Host: $env:COMPUTERNAME   Date: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')   User: $env:USERNAME"
    "OS: $($os.Caption) build $($os.BuildNumber)   PowerShell: $($PSVersionTable.PSVersion)"
    ''
    Run '-Action Disk'
    Run '-Action Largest -Path C:\Windows\System32 -Count 5'
    Run '-Action Log'
    Run '-Action Users'
    '--- the interactive menu, fed with the answers 1, 2, C:\Windows\Temp, 4, q ---'
    $answers = '1', '2', 'C:\Windows\Temp', '4', 'q'
    $answers | powershell -NoProfile -ExecutionPolicy Bypass -File C:\lab11\tool.ps1
    "[exit code: $LASTEXITCODE]"
} 2>&1 | Out-File "$E\session-powershell.txt" -Encoding utf8

& {
    'Lab 11 - bad input, PowerShell version'
    ''
    Run '-Action Bogus'
    Run '-Action Largest -Path C:\nope'
    Run '-Action Largest -Path C:\Windows\win.ini'
    Run '-Action Largest -Path C:\Windows -Count 0'
    Run '-Action Largest -Path C:\Windows -Count ten'
    'Folder that exists but cannot be read completely (unreadable items are counted, not hidden):'
    Run '-Action Largest -Path C:\Windows\System32\config -Count 3'
    '--- exit code 1: a copy of the tool with one entry forced to fail ---'
    (Get-Content C:\lab11\tool.ps1 -Raw) -replace "'Logged-on users'", "throw 'forced failure for the demo'" | Set-Content C:\lab11\tool-fail-demo.ps1
    Run '-Action Users' 'powershell -NoProfile -ExecutionPolicy Bypass -File C:\lab11\tool-fail-demo.ps1'
    Remove-Item C:\lab11\tool-fail-demo.ps1
    '--- Get-Help works on the tool ---'
    Get-Help C:\lab11\tool.ps1 | Out-String
} 2>&1 | Out-File "$E\bad-input-handling-powershell.txt" -Encoding utf8

& {
    'Lab 11 - scheduled run, Windows scheduled task'
    "Host: $env:COMPUTERNAME   Time now: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
    Remove-Item C:\lab11\tool-task.log -ErrorAction SilentlyContinue
    Unregister-ScheduledTask -TaskName Lab11-Disk -Confirm:$false -ErrorAction SilentlyContinue
    $cmd = "Get-Date -Format s | Add-Content C:\lab11\tool-task.log; & C:\lab11\tool.ps1 -Action Disk *>> C:\lab11\tool-task.log"
    $a = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -Command `"$cmd`""
    $t = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 1) -RepetitionDuration (New-TimeSpan -Hours 1)
    Register-ScheduledTask -TaskName 'Lab11-Disk' -Action $a -Trigger $t | Out-Null
    ''
    'PS> Get-ScheduledTask -TaskName Lab11-Disk'
    Get-ScheduledTask -TaskName Lab11-Disk | Format-Table TaskName, State -AutoSize | Out-String
    'Waiting 170 seconds for the task to fire at least twice...'
    Start-Sleep -Seconds 170
    'PS> Get-ScheduledTaskInfo Lab11-Disk   (LastTaskResult 0 = success)'
    Get-ScheduledTaskInfo Lab11-Disk | Format-List LastRunTime, LastTaskResult, NumberOfMissedRuns | Out-String
    'PS> Get-Content C:\lab11\tool-task.log   (timestamp line, then the tool output, per run)'
    Get-Content C:\lab11\tool-task.log
    Unregister-ScheduledTask -TaskName Lab11-Disk -Confirm:$false
    ''
    '(the test task was removed afterwards: Get-ScheduledTask -TaskName Lab11-Disk now says)'
    try { Get-ScheduledTask -TaskName Lab11-Disk -ErrorAction Stop } catch { $_.Exception.Message }
} 2>&1 | Out-File "$E\scheduled-run-proof-windows.txt" -Encoding utf8

$all = foreach ($f in 'session-powershell.txt', 'bad-input-handling-powershell.txt', 'scheduled-run-proof-windows.txt') {
    "#### FILE $f"
    Get-Content "$E\$f"
}
$all | Set-Clipboard
"DONE. Files in $E, and the text of all three is on the clipboard:"
Get-ChildItem $E | Format-Table Name, Length -AutoSize
