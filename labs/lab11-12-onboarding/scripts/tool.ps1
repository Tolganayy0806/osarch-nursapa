<#
.SYNOPSIS
    One small admin tool: disk usage, large files, log, who is logged on, check an account, onboard a new employee.
.DESCRIPTION
    Without -Action it shows a menu. With -Action it runs one entry and exits, which is how a
    scheduled task calls it.
    Entries: Disk, Largest (the largest files under -Path), Log (last 20 System log entries),
    Users (who is logged on), Check (one account and its groups, needs -UserName),
    NewUser (onboard a new employee, needs -UserName and an elevated window).
    NewUser creates the account in the local group 'staff' and in 'Users' (never in
    Administrators), and the password must be changed at first logon. It refuses to run twice.
    The first password is read as a secure string; for unattended runs it can come from the
    environment variable ONBOARD_PASSWORD.
    Exit codes: 0 success, 1 failed while working, 2 bad input, 3 the account already exists.
.PARAMETER Action
    Disk, Largest, Log, Users, Check or NewUser. Leave it out to get the menu.
.PARAMETER UserName
    The account for Check and NewUser: 3-16 lowercase letters or digits, starting with a letter.
.PARAMETER Path
    Folder for Largest. Default: the current folder.
.PARAMETER Count
    How many files Largest shows, a whole number from 1 to 1000. Default 10.
.EXAMPLE
    .\tool.ps1 -Action Check -UserName dabenova
    Shows whether the account exists, its details and its groups.
.EXAMPLE
    .\tool.ps1 -Action NewUser -UserName dabenova
    Onboards dabenova (run in a window opened as Administrator).
.EXAMPLE
    .\tool.ps1 -Action Largest -Path C:\Windows\System32 -Count 5
    The five largest files under System32.
#>
[CmdletBinding()]
param(
    [string]$Action,
    [string]$UserName,
    [string]$Path = '.',
    [string]$Count = '10'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$GroupName = 'staff'
$script:InMenu = $false
$Entries = 'Disk', 'Largest', 'Log', 'Users', 'Check', 'NewUser'

# Message to standard error, then stop with the given exit code (default 2 = bad input).
function Fail {
    param([string]$Message, [int]$Code = 2)
    # In the menu a refusal is shown and the menu returns; on the command line the tool stops.
    if ($script:InMenu) { throw $Message }
    [Console]::Error.WriteLine("tool.ps1: $Message")
    exit $Code
}

# Input is checked here, not with ValidateSet/ValidateRange attributes, so that every refusal is
# one short line and exit code 2, the same as tool.sh (a refused attribute prints an error record).
function Test-Input {
    param([string]$Action, [string]$UserName, [string]$Path, [string]$Count)
    if ($Action -and ($Action -notin $Entries)) {
        return "'$Action' is not an entry. Use Disk, Largest, Log, Users, Check or NewUser."
    }
    if ($Action -in 'Check', 'NewUser') {
        if (-not $UserName) { return "give a user name, for example: tool.ps1 -Action $Action -UserName dabenova" }
        if ($UserName -cnotmatch '^[a-z][a-z0-9]{2,15}$') {
            return "user name must be 3$([char]0x2013)16 lowercase letters or digits, got '$UserName'"
        }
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

function Test-IsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return ([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-GroupsOf {
    param([string]$Name)
    $found = @()
    $unreadable = 0
    foreach ($g in Get-LocalGroup) {
        try {
            $members = @(Get-LocalGroupMember -Group $g.Name -ErrorAction Stop)
            if (@($members | Where-Object { $_.Name -like ('*\' + $Name) }).Count -gt 0) { $found += $g.Name }
        }
        catch { $unreadable++ }
    }
    return [pscustomobject]@{ Groups = $found; Unreadable = $unreadable }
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

function Show-Check {
    param([string]$Name)
    "Account check: $Name"
    $u = Get-LocalUser -Name $Name -ErrorAction SilentlyContinue
    if (-not $u) { "account '$Name': does not exist"; return }
    "account '$Name': exists"
    net user $Name | Out-String
    $r = Get-GroupsOf -Name $Name
    "groups: $($r.Groups -join ', ')"
    $admin = if ($r.Groups -contains 'Administrators') { 'YES (Administrators)' } else { 'no' }
    "administrator rights: $admin"
    if ($r.Unreadable -gt 0) { "(note: $($r.Unreadable) group(s) could not be read and were skipped)" }
}

function New-Employee {
    param([string]$Name)
    if (-not (Test-IsAdmin)) {
        Fail "creating an account needs Administrator rights. Open PowerShell as Administrator and run it again." 1
    }
    if (Get-LocalUser -Name $Name -ErrorAction SilentlyContinue) {
        Fail "account '$Name' already exists - nothing changed." 3
    }
    if ($env:ONBOARD_PASSWORD) { $pw = ConvertTo-SecureString $env:ONBOARD_PASSWORD -AsPlainText -Force }
    else { $pw = Read-Host -AsSecureString "First password for $Name (it must be changed at first logon)" }
    if ($pw.Length -eq 0) { Fail 'the first password must not be empty.' }

    if (-not (Get-LocalGroup -Name $GroupName -ErrorAction SilentlyContinue)) {
        New-LocalGroup -Name $GroupName -Description 'Staff: the employee group' | Out-Null
    }
    New-LocalUser -Name $Name -Password $pw -AccountNeverExpires -Description "Onboarded $(Get-Date -Format yyyy-MM-dd)" | Out-Null
    # From here on, a failure removes the half-made account again.
    try {
        Add-LocalGroupMember -Group 'Users' -Member $Name
        Add-LocalGroupMember -Group $GroupName -Member $Name
        net user $Name /passwordreq:yes | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "net user /passwordreq:yes failed with code $LASTEXITCODE" }
        net user $Name /logonpasswordchg:yes | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "net user /logonpasswordchg:yes failed with code $LASTEXITCODE" }
        # Verify the end state instead of assuming it.
        $r = Get-GroupsOf -Name $Name
        if ($r.Groups -contains 'Administrators') { throw "verification failed: '$Name' is in Administrators" }
        foreach ($need in 'Users', $GroupName) {
            if ($r.Groups -notcontains $need) { throw "verification failed: '$Name' is not in '$need'" }
        }
    }
    catch {
        Remove-LocalUser -Name $Name -ErrorAction SilentlyContinue
        Fail "could not finish onboarding '$Name'; the account was removed again. ($($_.Exception.Message))" 1
    }
    # Read the 'must change password' flag back, and set it another way if it is not there yet.
    try {
        $adsi = [ADSI]"WinNT://$env:COMPUTERNAME/$Name,user"
        if ([int]$adsi.InvokeGet('PasswordExpired') -ne 1) {
            $adsi.InvokeSet('PasswordExpired', 1); $adsi.SetInfo()
        }
        $state = if ([int]$adsi.InvokeGet('PasswordExpired') -eq 1) { 'yes' } else { 'NO' }
        "password must be changed at first logon: $state"
    }
    catch { "(note: could not read the password-change flag: $($_.Exception.Message))" }
    "Onboarded '$Name'"
    Show-Check -Name $Name
}

function Invoke-Entry {
    param([string]$Name)
    switch ($Name) {
        'Disk'    { Show-Disk }
        'Largest' { Show-Largest -Path $Path -Count ([int]$Count) }
        'Log'     { Show-Log }
        'Users'   { Show-Users }
        'Check'   { Show-Check -Name $UserName }
        'NewUser' { New-Employee -Name $UserName }
    }
}

$problem = Test-Input -Action $Action -UserName $UserName -Path $Path -Count $Count
if ($problem) { Fail $problem 2 }

try {
    if ($Action) {
        Invoke-Entry $Action
        exit 0
    }
    $script:InMenu = $true
    while ($true) {
        ''
        '1) Disk usage'
        '2) Largest files under a path'
        '3) Last 20 log entries'
        '4) Who is logged on'
        '5) Show one account and its groups'
        '6) Onboard a new employee (needs Administrator)'
        'q) Quit'
        $choice = Read-Host 'Choose'
        if ($choice -eq 'q') { 'Bye.'; exit 0 }
        $name = switch ($choice) {
            '1' { 'Disk' } '2' { 'Largest' } '3' { 'Log' } '4' { 'Users' } '5' { 'Check' } '6' { 'NewUser' }
            default { $null }
        }
        if (-not $name) { Write-Host "tool.ps1: '$choice' is not a menu entry. Type 1-6 or q." -ForegroundColor Red; continue }
        $UserName = $null
        if ($name -eq 'Largest') {
            $p = Read-Host 'Path [.]'
            if ($p) { $Path = $p }
        }
        if ($name -in 'Check', 'NewUser') { $UserName = Read-Host 'User name' }
        $bad = Test-Input -Action $name -UserName $UserName -Path $Path -Count $Count
        if ($bad) { Write-Host "tool.ps1: $bad" -ForegroundColor Red; continue }
        # A refusal (account exists, no admin rights) is thrown by Fail and shown here, so the menu stays open.
        try { Invoke-Entry $name }
        catch { Write-Host "tool.ps1: $($_.Exception.Message)" -ForegroundColor Red }
    }
}
catch {
    [Console]::Error.WriteLine("tool.ps1: $($_.Exception.Message)")
    exit 1
}
