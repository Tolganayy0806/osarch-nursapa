#Requires -Version 7
<#
.SYNOPSIS
    Builds the fleet report: a clean CSV and an HTML report grouped by department.

.DESCRIPTION
    Reads input/staff.csv and input/inventory.csv, measures the machine it runs on,
    cleans the staff list (repairs what it can, flags what it cannot), joins people
    to machines on Hostname, and writes:
        output/fleet-clean.csv
        output/fleet-report.html
    Every input row ends up in exactly one place: OK, FLAGGED or removed as a duplicate.
    All paths are built from $PSScriptRoot, so the script runs from any folder.

.EXAMPLE
    pwsh -File <repo>\labs\lab10-pipeline\scripts\Get-FleetReport.ps1
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root      = Split-Path -Parent $PSScriptRoot
$inputDir  = Join-Path $root 'input'
$outputDir = Join-Path $root 'output'
New-Item -ItemType Directory -Force -Path $outputDir | Out-Null
$invariant = [cultureinfo]::InvariantCulture

# ---------------------------------------------------------------- Step 1: live data
function Get-LiveMachine {
    if ($IsWindows) {
        $os   = Get-CimInstance Win32_OperatingSystem
        $cs   = Get-CimInstance Win32_ComputerSystem
        $disk = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$($env:SystemDrive)'"
        $hostName  = $env:COMPUTERNAME
        $osName    = "$($os.Caption) $($os.Version)"
        $memBytes  = [double]$cs.TotalPhysicalMemory
        $freeBytes = [double]$disk.FreeSpace
        $user      = ($cs.UserName -split '\\')[-1]
    }
    else {
        $hostName  = [Environment]::MachineName
        $osName    = [Environment]::OSVersion.VersionString
        $memBytes  = [double][GC]::GetGCMemoryInfo().TotalAvailableMemoryBytes
        $freeBytes = [double][System.IO.DriveInfo]::new($PSScriptRoot).AvailableFreeSpace
        $user      = [Environment]::UserName
    }
    if (-not $user) { $user = [Environment]::UserName }
    [PSCustomObject]@{
        Hostname    = $hostName
        OS          = $osName
        MemoryGB    = [math]::Round($memBytes / 1GB, 1).ToString($invariant)
        FreeDiskGB  = [math]::Round($freeBytes / 1GB, 1).ToString($invariant)
        UptimeDays  = [math]::Round((Get-Uptime).TotalDays, 1).ToString($invariant)
        LastUser    = $user.ToLower()
        ReportedAt  = (Get-Date).ToString('yyyy-MM-dd HH:mm')
    }
}

# ---------------------------------------------------------------- helpers
$deptMap = @{
    'it' = 'IT'; 'i.t.' = 'IT'; 'information technology' = 'IT'
    'finance' = 'Finance'; 'fin' = 'Finance'
    'hr' = 'HR'; 'human resources' = 'HR'
    'sales' = 'Sales'
    'logistics' = 'Logistics'
}

function ConvertTo-IsoDate([string]$Text) {
    $parsed = [datetime]::MinValue
    $formats = [string[]]@('yyyy-MM-dd', 'dd.MM.yyyy')
    if ([datetime]::TryParseExact($Text, $formats, [cultureinfo]::InvariantCulture,
            [System.Globalization.DateTimeStyles]::None, [ref]$parsed)) {
        return $parsed.ToString('yyyy-MM-dd')
    }
    return $null
}

function Get-Clean([object]$Value) { "$Value".Trim() }

# ---------------------------------------------------------------- Step 3: clean the staff list
$rawStaff = @(Import-Csv -Path (Join-Path $inputDir 'staff.csv'))
$rowsIn   = $rawStaff.Count

$normalised = foreach ($r in $rawStaff) {
    $issues = [System.Collections.Generic.List[string]]::new()

    $id       = Get-Clean $r.EmployeeId
    $name     = Get-Clean $r.FullName
    $deptRaw  = Get-Clean $r.Department
    $email    = (Get-Clean $r.Email).ToLower()
    $hostName = Get-Clean $r.Hostname
    $dateRaw  = Get-Clean $r.HireDate

    if (-not $id)   { $issues.Add('empty EmployeeId') }
    if (-not $name) { $issues.Add('empty FullName') }

    # Department: map to one of five names, never guess
    $dept = $deptRaw
    if (-not $deptRaw) {
        $issues.Add('empty Department')
    }
    elseif ($deptMap.ContainsKey($deptRaw.ToLower())) {
        $dept = $deptMap[$deptRaw.ToLower()]
    }
    else {
        $issues.Add("unknown Department [$deptRaw]")
    }

    # HireDate: yyyy-MM-dd or dd.MM.yyyy are repaired, everything else is flagged
    $date = $dateRaw
    if (-not $dateRaw) {
        $issues.Add('empty HireDate')
    }
    else {
        $iso = ConvertTo-IsoDate $dateRaw
        if ($iso) { $date = $iso }
        elseif ($dateRaw -match '^\d{1,2}[/-]\d{1,2}[/-]\d{2,4}$') {
            $issues.Add("ambiguous HireDate [$dateRaw]")
        }
        else {
            $issues.Add("invalid HireDate [$dateRaw]")
        }
    }

    if (-not $hostName) { $issues.Add('empty Hostname') }

    [PSCustomObject]@{
        EmployeeId = $id
        FullName   = $name
        Department = $dept
        Email      = $email
        Hostname   = $hostName
        HireDate   = $date
        Issues     = $issues
    }
}
$normalised = @($normalised)

# Duplicates: only after normalising. Keep the first, count the rest.
$seen = @{}
$duplicatesRemoved = 0
$unique = foreach ($p in $normalised) {
    if ($p.EmployeeId) {
        if ($seen.ContainsKey($p.EmployeeId)) { $duplicatesRemoved++; continue }
        $seen[$p.EmployeeId] = $true
    }
    $p
}
$unique = @($unique)

# ---------------------------------------------------------------- Step 4: join
$machines = @{}
foreach ($m in Import-Csv -Path (Join-Path $inputDir 'inventory.csv')) {
    $key = Get-Clean $m.Hostname
    if ($key) { $machines[$key] = $m }
}
$live = Get-LiveMachine
$machines[$live.Hostname] = $live          # the live measurement wins over any report

$people = foreach ($p in $unique) {
    $m = $null
    if ($p.Hostname) {
        if ($machines.ContainsKey($p.Hostname)) { $m = $machines[$p.Hostname] }
        else { $p.Issues.Add('no machine report') }
    }
    [PSCustomObject]@{
        EmployeeId = $p.EmployeeId
        FullName   = $p.FullName
        Department = $p.Department
        Email      = $p.Email
        Hostname   = $p.Hostname
        HireDate   = $p.HireDate
        OS         = $m.OS
        MemoryGB   = $m.MemoryGB
        FreeDiskGB = $m.FreeDiskGB
        UptimeDays = $m.UptimeDays
        Status     = if ($p.Issues.Count) { 'FLAGGED' } else { 'OK' }
        Issue      = $p.Issues -join '; '
    }
}
$people = @($people | Sort-Object Department, FullName)

$flagged = @($people | Where-Object Status -eq 'FLAGGED')
$ok      = @($people | Where-Object Status -eq 'OK')

# The rows must add up: in = OK + flagged + duplicates
if ($rowsIn -ne ($ok.Count + $flagged.Count + $duplicatesRemoved)) {
    throw "Row count mismatch: in=$rowsIn, OK=$($ok.Count), flagged=$($flagged.Count), duplicates=$duplicatesRemoved"
}

# Machines: owners, needs-attention, no owner
$ownerOf = @{}
foreach ($p in $people) { if ($p.Hostname) { $ownerOf[$p.Hostname] = $p.FullName } }

$allMachines = foreach ($key in ($machines.Keys | Sort-Object)) {
    $m = $machines[$key]
    [PSCustomObject]@{
        Hostname   = $key
        Owner      = if ($ownerOf.ContainsKey($key)) { $ownerOf[$key] } else { '(no owner)' }
        OS         = $m.OS
        FreeDiskGB = $m.FreeDiskGB
        UptimeDays = $m.UptimeDays
    }
}
$allMachines = @($allMachines)

$needsAttention = foreach ($m in $allMachines) {
    $reasons = @()
    if ([double]::Parse($m.FreeDiskGB, $invariant) -lt 10) { $reasons += 'less than 10 GB free' }
    if ([double]::Parse($m.UptimeDays, $invariant) -gt 30) { $reasons += 'more than 30 days uptime' }
    if ($reasons) {
        [PSCustomObject]@{
            Hostname = $m.Hostname; Owner = $m.Owner
            FreeDiskGB = $m.FreeDiskGB; UptimeDays = $m.UptimeDays
            Reason = $reasons -join '; '
        }
    }
}
$needsAttention = @($needsAttention)
$noOwner = @($allMachines | Where-Object Owner -eq '(no owner)' |
    Select-Object Hostname, OS, FreeDiskGB, UptimeDays)

# ---------------------------------------------------------------- Step 5: export
$csvPath  = Join-Path $outputDir 'fleet-clean.csv'
$htmlPath = Join-Path $outputDir 'fleet-report.html'

$people | Select-Object EmployeeId, FullName, Department, Email, Hostname, HireDate,
    OS, MemoryGB, FreeDiskGB, UptimeDays, Status, Issue |
    Export-Csv -Path $csvPath -NoTypeInformation -Encoding utf8BOM

function ConvertTo-Section([string]$Title, [object[]]$Items) {
    if ($Items.Count -eq 0) { return "<h2>$Title</h2>`n<p>None.</p>" }
    "<h2>$Title</h2>`n" + (($Items | ConvertTo-Html -Fragment) -join "`n")
}

$summary = [PSCustomObject]@{
    'Rows in'            = $rowsIn
    'Duplicates removed' = $duplicatesRemoved
    'Rows flagged'       = $flagged.Count
    'Rows OK'            = $ok.Count
} | ConvertTo-Html -Fragment

$deptSections = foreach ($g in ($people | Group-Object { if ($_.Department) { $_.Department } else { '(no department)' } } |
        Sort-Object Name)) {
    $rows = $g.Group | Sort-Object FullName |
        Select-Object EmployeeId, FullName, Email, Hostname, HireDate, OS, FreeDiskGB, UptimeDays, Status
    "<h2>$($g.Name) ($($g.Count) people)</h2>`n" + (($rows | ConvertTo-Html -Fragment) -join "`n")
}

$generated = (Get-Date).ToString('yyyy-MM-dd HH:mm')
$html = @"
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>Fleet report</title>
<style>
 body { font-family: Segoe UI, Arial, sans-serif; margin: 2em; color: #222; }
 table { border-collapse: collapse; margin-bottom: 1.5em; }
 th, td { border: 1px solid #bbb; padding: 4px 10px; text-align: left; }
 th { background: #eee; }
 h2 { margin-top: 1.5em; }
</style>
</head>
<body>
<h1>Fleet report</h1>
<p>Generated $generated on $($live.Hostname).
Check: rows in ($rowsIn) = OK ($($ok.Count)) + flagged ($($flagged.Count)) + duplicates removed ($duplicatesRemoved).</p>
<h2>Summary</h2>
$($summary -join "`n")
$($deptSections -join "`n")
$(ConvertTo-Section 'Needs attention (less than 10 GB free or more than 30 days uptime)' $needsAttention)
$(ConvertTo-Section 'Machines with no owner' $noOwner)
$(ConvertTo-Section 'Flagged rows' @($flagged | Select-Object EmployeeId, FullName, Department, Hostname, HireDate, Issue))
</body>
</html>
"@
Set-Content -Path $htmlPath -Value $html -Encoding utf8BOM

Write-Host "Rows in: $rowsIn | duplicates removed: $duplicatesRemoved | flagged: $($flagged.Count) | OK: $($ok.Count)"
Write-Host "Written: $csvPath"
Write-Host "Written: $htmlPath"
