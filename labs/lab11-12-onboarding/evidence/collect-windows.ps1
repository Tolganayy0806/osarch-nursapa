# Collects the Windows evidence for Labs 11+12. Run it in a PowerShell window opened as
# Administrator, with tool.ps1 in C:\lab12:
#   powershell -ExecutionPolicy Bypass -File C:\lab12\collect-windows.ps1
# It writes session-windows.txt (a transcript) and scheduled-windows.txt into C:\lab12\evidence.
# The first password is random, passed in the environment, and never printed or stored.
$ErrorActionPreference = 'Continue'
$id = [Security.Principal.WindowsIdentity]::GetCurrent()
if (-not ([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'collect-windows.ps1: open PowerShell as Administrator and run it again.'; exit 1
}
Set-Location C:\lab12
$E = 'C:\lab12\evidence'
$New = 'dabenova'
Remove-Item $E -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Path $E | Out-Null
$tool = 'powershell -NoProfile -ExecutionPolicy Bypass -File C:\lab12\tool.ps1'

# Start from a clean machine. This clean-up is not part of the evidence.
Remove-LocalUser -Name $New -ErrorAction SilentlyContinue
Remove-LocalGroup -Name staff -ErrorAction SilentlyContinue
$env:ONBOARD_PASSWORD = 'Aa1!' + [guid]::NewGuid().ToString('N').Substring(0, 12)

# Runs tool.ps1 in a child PowerShell (so the exit code is real) and merges its error stream with cmd.
function Run([string]$toolArgs) {
    ''
    "PS> .\tool.ps1 $toolArgs"
    $o = cmd /c "$tool $toolArgs 2>&1"
    $o
    "[exit code: $LASTEXITCODE]"
}
function Snap {
    '-- local accounts (Get-LocalUser)'
    Get-LocalUser | Sort-Object Name | ForEach-Object { '{0}  enabled={1}' -f $_.Name, $_.Enabled }
    foreach ($g in 'staff', 'Users', 'Administrators') {
        "-- members of $g"
        try { Get-LocalGroupMember -Group $g -ErrorAction Stop | Sort-Object Name | ForEach-Object { $_.Name } }
        catch { "(no group $g, or it cannot be read)" }
    }
}

Start-Transcript -Path "$E\session-windows.txt" -Force | Out-Null
"Lab 11+12 - Windows session"
$os = Get-CimInstance Win32_OperatingSystem
"Host: $env:COMPUTERNAME   Date: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')   OS: $($os.Caption) build $($os.BuildNumber)   PowerShell: $($PSVersionTable.PSVersion)"
''
'== Get-Help .\tool.ps1 -Examples =='
Get-Help C:\lab12\tool.ps1 -Examples | Out-String
'== the menu, once (the answers 5, dabenova, q are fed by a pipe) =='
$answers = '5', $New, 'q'
$answers | powershell -NoProfile -ExecutionPolicy Bypass -File C:\lab12\tool.ps1
"[exit code: $LASTEXITCODE]"
''
'######## entries ########'
Run '-Action Disk'
Run '-Action Users'
Run '-Action Largest -Path C:\Windows\System32 -Count 3'
Run '-Action Log'
''
'######## bad calls ########'
Run '-Action Dsk'
Run '-Action Check'
Run '-Action Check -UserName 1x'
Run '-Action NewUser -UserName "Dana Abenova"'
''
'######## onboarding, in the order of the brief ########'
$before = Snap
''; '--- state before'; $before
Run "-Action Check -UserName $New"
Run "-Action NewUser -UserName $New"
$after = Snap
Run "-Action Check -UserName $New"
''; '--- state after'; $after
''; '--- difference before / after: exactly the end state, nothing else'
$d = Compare-Object $before $after
if ($d) { $d | ForEach-Object { '{0} {1}' -f $_.SideIndicator, $_.InputObject } } else { '(no differences)' }
''; '### the second run must refuse and change nothing'
Run "-Action NewUser -UserName $New"
$after2 = Snap
''; '--- difference between the state after the first run and after the second run'
$d2 = Compare-Object $after $after2
if ($d2) { $d2 | ForEach-Object { '{0} {1}' -f $_.SideIndicator, $_.InputObject } } else { '(no differences: the second run changed nothing)' }
Stop-Transcript | Out-Null

& {
    'Lab 11+12 - scheduled run, Windows scheduled task'
    "Host: $env:COMPUTERNAME   Time now: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
    Remove-Item C:\lab12\disk.log -ErrorAction SilentlyContinue
    Unregister-ScheduledTask -TaskName Lab11-Disk -Confirm:$false -ErrorAction SilentlyContinue
    $a = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument '-NoProfile -ExecutionPolicy Bypass -Command "C:\lab12\tool.ps1 -Action Disk | Out-File -Append C:\lab12\disk.log"'
    $t = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 1) -RepetitionDuration (New-TimeSpan -Minutes 10)
    Register-ScheduledTask -TaskName 'Lab11-Disk' -Action $a -Trigger $t | Out-Null
    ''
    'PS> Get-ScheduledTask -TaskName Lab11-Disk'
    Get-ScheduledTask -TaskName Lab11-Disk | Format-Table TaskName, State -AutoSize | Out-String
    'Waiting 170 seconds so that the task fires at least twice...'
    Start-Sleep -Seconds 170
    'PS> Get-ScheduledTaskInfo Lab11-Disk   (LastTaskResult 0 = success)'
    Get-ScheduledTaskInfo Lab11-Disk | Format-List LastRunTime, LastTaskResult, NumberOfMissedRuns | Out-String
    'PS> Get-Content C:\lab12\disk.log'
    Get-Content C:\lab12\disk.log
    Unregister-ScheduledTask -TaskName Lab11-Disk -Confirm:$false
    ''
    '(the task was removed again; Get-ScheduledTask -TaskName Lab11-Disk now says)'
    try { Get-ScheduledTask -TaskName Lab11-Disk -ErrorAction Stop } catch { $_.Exception.Message }
} 2>&1 | Out-File "$E\scheduled-windows.txt" -Encoding utf8

Remove-Item Env:\ONBOARD_PASSWORD
"DONE. Files in $E :"
Get-ChildItem $E | Format-Table Name, Length -AutoSize
