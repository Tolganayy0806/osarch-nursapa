<#
.SYNOPSIS
    Four small administration tasks, as a menu or one at a time.
.DESCRIPTION
    Without -Action, shows a menu. With -Action, runs one entry and exits,
    which is how the scheduled task calls it.
    Entries: Disk (disk usage), Largest (the largest files under a path),
    Log (last 20 System log entries), Users (who is logged on).
    Exit codes: 0 success, 1 failed while working, 2 bad input (same as tool.sh).
.PARAMETER Action
    Disk, Largest, Log or Users. Leave it out to get the menu.
.PARAMETER Path
    Folder for the Largest entry. Default: the current folder.
.PARAMETER Count
    How many files the Largest entry shows, a whole number from 1 to 1000. Default 10.
.EXAMPLE
    ./tool.ps1 -Action Largest -Path C:\Users -Count 5
.EXAMPLE
    ./tool.ps1
#>
[CmdletBinding()]
param(
    [string]$Action,
    [string]$Path = '.',
    [string]$Count = '10'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

# Input is checked here, not with ValidateSet/ValidateRange attributes, so that every refusal is
# one short line and exit code 2, the same as tool.sh (a refused attribute prints an error record).
function Test-Input {
    param([string]$Action, [string]$Path, [string]$Count)
    if ($Action -and ($Action -notin 'Disk', 'Largest', 'Log', 'Users')) {
        return "'$Action' is not an entry. Use Disk, Largest, Log or Users."
    }
    if ($Action -eq 'Largest' -or -not $Action) {
        if (-not (Test-Path -LiteralPath $Path)) { return "path '$Path' does not exist. Give a folder that exists, for example C:\Windows\Temp." }
        if (-not (Test-Path -LiteralPath $Path -PathType Container)) { return "'$Path' is a file, not a folder. Give a folder path." }
    }
    $n = 0
    if (-not [int]::TryParse($Count, [ref]$n) -or $n -lt 1 -or $n -gt 1000) {
        return "Count must be a whole number from 1 to 1000, got '$Count'."
    }
    return $null
}

function Show-Disk {
    'Disk usage'
    Get-PSDrive -PSProvider FileSystem |
        Where-Object { $null -ne $_.Used } |
        Select-Object Name,
            @{ n = 'UsedGB'; e = { [math]::Round($_.Used / 1GB, 1) } },
            @{ n = 'FreeGB'; e = { [math]::Round($_.Free / 1GB, 1) } },
            Root |
        Format-Table -AutoSize | Out-String -Width 120
}

function Show-Largest {
    param([string]$Path, [int]$Count)
    "The $Count largest files under $((Resolve-Path -LiteralPath $Path).Path)"
    # Unreadable folders are not hidden: the errors are collected and counted.
    Get-ChildItem -LiteralPath $Path -File -Recurse -Force -ErrorAction SilentlyContinue -ErrorVariable skipped |
        Sort-Object Length -Descending |
        Select-Object -First $Count |
        Select-Object @{ n = 'SizeMB'; e = { [math]::Round($_.Length / 1MB, 2) } }, FullName |
        Format-Table -AutoSize | Out-String -Width 200
    if ($skipped.Count -gt 0) { "(note: $($skipped.Count) item(s) could not be read and were skipped)" }
}

function Show-Log {
    'Last 20 System log entries'
    Get-WinEvent -LogName System -MaxEvents 20 |
        Select-Object TimeCreated, LevelDisplayName, ProviderName,
            @{ n = 'Message'; e = { ($_.Message -split "`r?`n")[0] } } |
        Format-Table -AutoSize -Wrap | Out-String -Width 200
}

function Show-Users {
    'Logged-on users'
    $out = quser 2>&1
    if ($LASTEXITCODE -eq 0) { $out | Out-String }
    else {
        # quser is missing or reports no sessions: fall back to the console user.
        $u = (Get-CimInstance Win32_ComputerSystem).UserName
        if ($u) { $u } else { '(nobody is logged on)' }
    }
}

function Invoke-Entry {
    param([string]$Name)
    switch ($Name) {
        'Disk'    { Show-Disk }
        'Largest' { Show-Largest -Path $Path -Count ([int]$Count) }
        'Log'     { Show-Log }
        'Users'   { Show-Users }
    }
}

$problem = Test-Input -Action $Action -Path $Path -Count $Count
if ($problem) {
    [Console]::Error.WriteLine("tool.ps1: $problem")
    exit 2
}

try {
    if ($Action) {
        Invoke-Entry $Action
        exit 0
    }
    while ($true) {
        ''
        '1) Disk usage'
        '2) Largest files under a path'
        '3) Last 20 log entries'
        '4) Logged-on users'
        'q) Quit'
        $choice = Read-Host 'Choose'
        $name = switch ($choice) { '1' { 'Disk' } '2' { 'Largest' } '3' { 'Log' } '4' { 'Users' } default { $null } }
        if ($choice -eq 'q') { 'Bye.'; exit 0 }
        if (-not $name) { Write-Host "tool.ps1: '$choice' is not a menu entry. Type 1-4 or q." -ForegroundColor Red; continue }
        if ($name -eq 'Largest') {
            $p = Read-Host 'Path [.]'
            if ($p) {
                $bad = Test-Input -Action 'Largest' -Path $p -Count $Count
                if ($bad) { Write-Host "tool.ps1: $bad" -ForegroundColor Red; continue }
                $Path = $p
            }
        }
        try { Invoke-Entry $name }
        catch { Write-Host "tool.ps1: $($_.Exception.Message)" -ForegroundColor Red }
    }
}
catch {
    [Console]::Error.WriteLine("tool.ps1: $($_.Exception.Message)")
    exit 1
}
