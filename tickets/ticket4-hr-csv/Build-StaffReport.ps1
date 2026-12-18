<#
.SYNOPSIS
    Cleans the HR staff export and builds a report by department.

.DESCRIPTION
    Reads the HR staff CSV, cleans it and writes two files into OutputDir:
    staff-clean.csv and staff-report.html.

    Cleaning rules:
      * Spaces around and inside values are trimmed; the e-mail is lower-cased;
        names are written as Title Case.
      * Department spellings are mapped to IT, Finance, HR, Sales or Operations.
      * HireDate is accepted as yyyy-MM-dd, dd.MM.yyyy or M/d/yyyy and written as yyyy-MM-dd.
      * Duplicates are removed by e-mail AFTER normalising; the first row is kept.
      * A row that cannot be repaired (empty required field, unknown department,
        date that does not exist) stays in the output with Status = FLAGGED and the
        reason in Issue. Nothing is dropped silently.

    A summary is printed: rows in, duplicates removed, rows flagged, rows OK.
    Exit code 0 on success, 1 when the input file is missing or unreadable.

.PARAMETER InputPath
    Path to the source CSV.

.PARAMETER OutputDir
    Directory for staff-clean.csv and staff-report.html. It is created if missing.

.EXAMPLE
    .\Build-StaffReport.ps1 -InputPath .\input\staff-raw.csv -OutputDir .\output
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$InputPath,
    [Parameter(Mandatory)][string]$OutputDir
)

if (-not (Test-Path -LiteralPath $InputPath -PathType Leaf)) {
    Write-Error "Input file not found: $InputPath"
    exit 1
}

try {
    $raw = @(Import-Csv -LiteralPath $InputPath -Encoding utf8)
}
catch {
    Write-Error "Cannot read '$InputPath' as a CSV file: $($_.Exception.Message)"
    exit 1
}

$required = 'EmployeeID', 'FullName', 'Email', 'Department', 'Position', 'HireDate', 'Salary'
$missingColumns = $required | Where-Object { $_ -notin $raw[0].PSObject.Properties.Name }
if ($raw.Count -eq 0 -or $missingColumns) {
    Write-Error "The file does not look like the HR export. Missing columns: $($missingColumns -join ', ')"
    exit 1
}

New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
$invariant = [cultureinfo]::InvariantCulture

$deptMap = @{
    'it' = 'IT'; 'i.t.' = 'IT'; 'information technology' = 'IT'
    'fin' = 'Finance'; 'finance' = 'Finance'
    'hr' = 'HR'; 'human resources' = 'HR'
    'sales' = 'Sales'
    'ops' = 'Operations'; 'operations' = 'Operations'
}

function Get-Clean([object]$Value) { ("$Value" -replace '\s+', ' ').Trim() }

function ConvertTo-TitleCase([string]$Text) {
    $invariant.TextInfo.ToTitleCase($Text.ToLower($invariant))
}

# ---- clean every row
$assumedDates = 0
$cleaned = foreach ($r in $raw) {
    $issues = [System.Collections.Generic.List[string]]::new()

    $id    = Get-Clean $r.EmployeeID
    $name  = ConvertTo-TitleCase (Get-Clean $r.FullName)
    $email = (Get-Clean $r.Email).ToLower($invariant)
    $deptRaw = Get-Clean $r.Department
    $pos   = Get-Clean $r.Position
    $dateRaw = Get-Clean $r.HireDate
    $salary = Get-Clean $r.Salary

    if (-not $id)    { $issues.Add('empty EmployeeID') }
    if (-not $name)  { $issues.Add('empty FullName') }
    if (-not $email) { $issues.Add('empty Email') }

    $dept = $deptRaw
    if (-not $deptRaw) { $issues.Add('empty Department') }
    elseif ($deptMap.ContainsKey($deptRaw.ToLower($invariant))) { $dept = $deptMap[$deptRaw.ToLower($invariant)] }
    else { $issues.Add("unknown Department [$deptRaw]") }

    $date = $dateRaw
    if (-not $dateRaw) { $issues.Add('empty HireDate') }
    else {
        $parsed = [datetime]::MinValue
        $formats = [string[]]@('yyyy-MM-dd', 'dd.MM.yyyy', 'M/d/yyyy')
        if ([datetime]::TryParseExact($dateRaw, $formats, $invariant,
                [System.Globalization.DateTimeStyles]::None, [ref]$parsed)) {
            $date = $parsed.ToString('yyyy-MM-dd')
            # a slash date whose two numbers are both 12 or less and differ was read month first
            if ($dateRaw -match '^(\d{1,2})/(\d{1,2})/\d{4}$' -and [int]$Matches[1] -le 12 -and
                [int]$Matches[2] -le 12 -and $Matches[1] -ne $Matches[2]) { $script:assumedDates++ }
        }
        else { $issues.Add("invalid HireDate [$dateRaw]") }
    }

    [PSCustomObject]@{
        EmployeeID = $id; FullName = $name; Email = $email; Department = $dept
        Position = $pos; HireDate = $date; Salary = $salary; Issues = $issues
    }
}
$cleaned = @($cleaned)

# ---- duplicates: after normalising, by e-mail; keep the first
$seen = @{}
$duplicates = 0
$unique = foreach ($p in $cleaned) {
    if ($p.Email) {
        if ($seen.ContainsKey($p.Email)) { $duplicates++; continue }
        $seen[$p.Email] = $true
    }
    $p
}
$people = foreach ($p in @($unique)) {
    [PSCustomObject]@{
        EmployeeID = $p.EmployeeID; FullName = $p.FullName; Email = $p.Email
        Department = $p.Department; Position = $p.Position; HireDate = $p.HireDate
        Salary = $p.Salary
        Status = if ($p.Issues.Count) { 'FLAGGED' } else { 'OK' }
        Issue = $p.Issues -join '; '
    }
}
$people  = @($people | Sort-Object Department, FullName)
$flagged = @($people | Where-Object Status -eq 'FLAGGED')
$ok      = @($people | Where-Object Status -eq 'OK')

if ($raw.Count -ne ($ok.Count + $flagged.Count + $duplicates)) {
    Write-Error "Row count mismatch: in=$($raw.Count), OK=$($ok.Count), flagged=$($flagged.Count), duplicates=$duplicates"
    exit 1
}

# ---- export
$csvPath  = Join-Path $OutputDir 'staff-clean.csv'
$htmlPath = Join-Path $OutputDir 'staff-report.html'
$people | Export-Csv -LiteralPath $csvPath -Encoding utf8BOM

$summary = [PSCustomObject]@{
    'Rows in' = $raw.Count; 'Duplicates removed' = $duplicates
    'Rows flagged' = $flagged.Count; 'Rows OK' = $ok.Count
} | ConvertTo-Html -Fragment

$sections = foreach ($g in ($people | Group-Object { if ($_.Department) { $_.Department } else { '(no department)' } } | Sort-Object Name)) {
    $total = ($g.Group | ForEach-Object { if ($_.Salary -match '^\d+$') { [long]$_.Salary } } | Measure-Object -Sum).Sum
    $rows = $g.Group | Sort-Object FullName | Select-Object EmployeeID, FullName, Email, Position, HireDate, Salary, Status
    "<h2>$($g.Name): $($g.Count) people, salary total $($total.ToString('N0', $invariant)) KZT</h2>`n" +
        (($rows | ConvertTo-Html -Fragment) -join "`n")
}

if ($flagged.Count) {
    $flaggedHtml = (($flagged | Select-Object EmployeeID, FullName, Department, HireDate, Issue | ConvertTo-Html -Fragment) -join "`n")
}
else { $flaggedHtml = '<p>None.</p>' }

$generated = (Get-Date).ToString('yyyy-MM-dd HH:mm')
$html = @"
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>Staff report</title>
<style>
 body { font-family: Segoe UI, Arial, sans-serif; margin: 2em; color: #222; }
 table { border-collapse: collapse; margin-bottom: 1.5em; }
 th, td { border: 1px solid #bbb; padding: 4px 10px; text-align: left; }
 th { background: #eee; }
</style>
</head>
<body>
<h1>Staff report</h1>
<p>Generated $generated from $(Split-Path -Leaf $InputPath).
Check: rows in ($($raw.Count)) = OK ($($ok.Count)) + flagged ($($flagged.Count)) + duplicates removed ($duplicates).</p>
<h2>Summary</h2>
$($summary -join "`n")
$($sections -join "`n")
<h2>Flagged rows (could not be repaired)</h2>
$flaggedHtml
</body>
</html>
"@
Set-Content -LiteralPath $htmlPath -Value $html -Encoding utf8BOM

Write-Host "Rows in: $($raw.Count) | duplicates removed: $duplicates | flagged: $($flagged.Count) | OK: $($ok.Count)"
if ($assumedDates) { Write-Host "Note: $assumedDates date(s) with a slash were read as month/day/year (M/d/yyyy)." }
Write-Host "Written: $csvPath"
Write-Host "Written: $htmlPath"
exit 0
