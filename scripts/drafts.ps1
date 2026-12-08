# Summarizes the mistakes made while writing each day's solution, from the toolchain's event log.
#   .\scripts\drafts.ps1            # every day in the log
#   .\scripts\drafts.ps1 -Day 5     # just day 5
#
# scripts\locus.ps1 appends every diagnostic, failing test and runtime error to .locus-log.jsonl
# (gitignored: it holds local paths). This script counts them per day into drafts.csv and DRAFTS.md,
# which are committed. Days that are no longer in the log keep their previous rows.
param(
    [int[]]$Day = @()
)

$root = Resolve-Path (Join-Path $PSScriptRoot '..')
$log = Join-Path $root '.locus-log.jsonl'
$csv = Join-Path $root 'drafts.csv'

$rows = @()
if (Test-Path $csv) { $rows = @(Import-Csv $csv) }

function Get-DayOf($files) {
    foreach ($f in @($files)) {
        if ("$f" -match 'day(\d\d)\.loc$') { return [int]$Matches[1] }
    }
    return $null
}

$events = @()
if (Test-Path $log) {
    $events = @(Get-Content $log | Where-Object { $_.Trim() } | ForEach-Object { $_ | ConvertFrom-Json })
}

$byDay = @{}
foreach ($e in $events) {
    $d = if ($e.kind -eq 'invocation') { Get-DayOf $e.files } else { Get-DayOf $e.file }
    if ($null -eq $d) { continue }
    if ($Day.Count -gt 0 -and $Day -notcontains $d) { continue }
    if (-not $byDay.ContainsKey($d)) { $byDay[$d] = New-Object System.Collections.Generic.List[object] }
    $byDay[$d].Add($e)
}

foreach ($d in $byDay.Keys) {
    $es = $byDay[$d]
    $inv = @($es | Where-Object { $_.kind -eq 'invocation' })
    $diag = @($es | Where-Object { $_.kind -eq 'diagnostic' })
    $tests = @($es | Where-Object { $_.kind -eq 'test' })
    $rt = @($es | Where-Object { $_.kind -eq 'error' -or ($_.kind -eq 'test' -and $_.status -eq 'error') })
    $codes = @($diag + $rt | Group-Object code | Sort-Object Count -Descending |
            ForEach-Object { if ($_.Count -gt 1) { "$($_.Name) x$($_.Count)" } else { $_.Name } })
    $row = [pscustomobject]@{
        day             = $d
        commands        = $inv.Count
        failed_commands = @($inv | Where-Object { $_.exit -ne 0 }).Count
        compile_errors  = $diag.Count
        failing_tests   = $tests.Count
        runtime_errors  = $rt.Count
        codes           = $codes -join '; '
        first           = @($es | ForEach-Object { $_.ts } | Sort-Object)[0]
    }
    $rows = @($rows | Where-Object { [int]$_.day -ne $d }) + $row
    Write-Host ("day {0:D2}: {1} commands, {2} failed; {3} compile errors, {4} failing tests, {5} runtime errors" -f
        $d, $row.commands, $row.failed_commands, $row.compile_errors, $row.failing_tests, $row.runtime_errors)
}

$rows = @($rows | Sort-Object { [int]$_.day })
$rows | Export-Csv $csv -NoTypeInformation

$md = @(
    '# First drafts',
    '',
    'What went wrong while each solution was being written, counted by `scripts\drafts.ps1` from the',
    'toolchain log that `scripts\locus.ps1` keeps; do not edit by hand. "Commands" are `check`, `test` and',
    '`run` calls through that script. A failing test is an example answer that did not match yet, or a',
    'test that hit a runtime error. Codes are in `..\locus\spec\errors.md`.',
    '',
    '| Day | Commands | Failed | Compile errors | Failing tests | Runtime errors | Codes |',
    '| ---: | ---: | ---: | ---: | ---: | ---: | --- |'
)
foreach ($r in $rows) {
    $md += "| $($r.day) | $($r.commands) | $($r.failed_commands) | $($r.compile_errors) | $($r.failing_tests) | " +
        "$($r.runtime_errors) | $($r.codes) |"
}
$md | Set-Content -Encoding ascii (Join-Path $root 'DRAFTS.md')
Write-Host "updated drafts.csv and DRAFTS.md"
