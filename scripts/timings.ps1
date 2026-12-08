# Measures how long each day's solution takes and records it in timings.csv and TIMINGS.md.
#   .\scripts\timings.ps1            # every day that has an input file
#   .\scripts\timings.ps1 -Day 3     # just day 3 (or -Day 1,2)
#   .\scripts\timings.ps1 -Runs 11   # more runs for steadier numbers
#
# Each day runs -Runs times in each mode: default (contracts and runtime checks on) and --release
# (both off). The median is recorded for each part (time inside part1/part2 as reported by
# `locus run --json`) and for the whole process (start-up, compile and both parts). Rows are kept per
# day, implementation and mode, so a Rust build ($env:LOCUS) adds rows beside Go's.
# Days without an input file on this machine keep their previous rows.
# TIMINGS.md also compares each day with other people's solutions (reference-timings.csv, measured by
# scripts\references.ps1) and warns when one of them is faster than Locus.
param(
    [int[]]$Day = @(),
    [int]$Runs = 5,
    [switch]$RenderOnly
)

$root = Resolve-Path (Join-Path $PSScriptRoot '..')
$exe = if ($env:LOCUS) { $env:LOCUS } else { Join-Path $root '..\locus\bin\go\locus.exe' }
if (-not (Test-Path $exe)) {
    Write-Error "No locus binary at $exe. Build it with ..\locus\scripts\build.ps1 or set `$env:LOCUS."
    exit 2
}
$exe = (Resolve-Path $exe).Path
# "locus 0.1.0 (go)" -> "go 0.1.0"
$ver = (& $exe version)
$impl = if ($ver -match '^locus (\S+) \((\S+)\)') { "$($Matches[2]) $($Matches[1])" } else { $ver }

$csv = Join-Path $root 'timings.csv'
$rows = @()
if (Test-Path $csv) {
    # Rows from before modes were recorded were measured in default mode.
    $rows = @(Import-Csv $csv | Select-Object day, implementation,
        @{ n = 'mode'; e = { if ($_.mode) { $_.mode } else { 'default' } } },
        part1_ms, part2_ms, whole_run_ms, runs, measured)
}

function Get-Median([double[]]$xs) {
    $s = $xs | Sort-Object
    $n = $s.Count
    if ($n -eq 0) { return $null }
    if ($n % 2 -eq 1) { return $s[($n - 1) / 2] }
    return ($s[$n / 2 - 1] + $s[$n / 2]) / 2
}

$days = Get-ChildItem (Join-Path $root 'locus') -Directory | Where-Object { $_.Name -match '^day(\d\d)$' }
if ($RenderOnly) { $days = @() }
foreach ($d in $days) {
    $n = [int]($d.Name.Substring(3))
    if ($Day.Count -gt 0 -and $Day -notcontains $n) { continue }
    $src = Join-Path $d.FullName "$($d.Name).loc"
    $input = Join-Path $d.FullName "$($d.Name)_input.txt"
    if (-not (Test-Path $src) -or -not (Test-Path $input)) {
        Write-Host "$($d.Name): skipped (no solution or no input)"
        continue
    }
    foreach ($mode in 'default', 'release') {
        $flags = @()
        if ($mode -eq 'release') { $flags = @('--release') }
        $p1 = @(); $p2 = @(); $whole = @()
        $failed = $false
        for ($i = 0; $i -lt $Runs; $i++) {
            $sw = [Diagnostics.Stopwatch]::StartNew()
            $out = & $exe run --json @flags $src 2>$null
            $sw.Stop()
            if ($LASTEXITCODE -ne 0) { $failed = $true; break }
            $whole += $sw.Elapsed.TotalMilliseconds
            foreach ($line in $out) {
                if (-not $line.StartsWith('{')) { continue }
                $j = $line | ConvertFrom-Json
                if ($j.kind -ne 'answer') { continue }
                if ($j.part -eq 1) { $p1 += [double]$j.ms } else { $p2 += [double]$j.ms }
            }
        }
        if ($failed) {
            Write-Warning "$($d.Name): locus run $flags failed; run it directly to see the error"
            continue
        }
        $row = [pscustomobject]@{
            day            = $n
            implementation = $impl
            mode           = $mode
            part1_ms       = if ($p1.Count) { [math]::Round((Get-Median $p1), 3) } else { '' }
            part2_ms       = if ($p2.Count) { [math]::Round((Get-Median $p2), 3) } else { '' }
            whole_run_ms   = [math]::Round((Get-Median $whole), 1)
            runs           = $Runs
            measured       = (Get-Date -Format 'yyyy-MM-dd')
        }
        $rows = @($rows | Where-Object {
                -not ([int]$_.day -eq $n -and $_.implementation -eq $impl -and $_.mode -eq $mode) }) + $row
        Write-Host ("{0} {1}: part 1 {2} ms, part 2 {3} ms, whole run {4} ms" -f $d.Name, $mode, $row.part1_ms,
            $row.part2_ms, $row.whole_run_ms)
    }
}

$rows = @($rows | Sort-Object { [int]$_.day }, implementation, mode)
$rows | Export-Csv $csv -NoTypeInformation

function Format-Ms($v) {
    if ($null -eq $v -or "$v" -eq '') { return '-' }
    $ms = [double]$v
    if ($ms -ge 1000) { return '{0:N2} s' -f ($ms / 1000) }
    if ($ms -ge 10) { return '{0:N0} ms' -f $ms }
    return '{0:N2} ms' -f $ms
}

$cpu = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name.Trim()
$md = @(
    '# Timings',
    '',
    'Median of several runs per day, measured with `scripts\timings.ps1` and written there; do not edit by hand.',
    'Part times are the time spent inside `part1` / `part2` on the real input. "Whole run" is the full',
    '`locus run` process: start-up, compiling the file, reading the input and both parts.',
    '',
    "Machine: $cpu.",
    '',
    'Default mode has contracts and runtime type checks on. Release mode is `locus run --release`, with',
    'both off. The gap between them is what the checks cost.',
    '',
    '| Day | Part 1 | Part 2 | Whole run | Part 1 (release) | Part 2 (release) | Implementation | Measured |',
    '| ---: | ---: | ---: | ---: | ---: | ---: | --- | --- |'
)
$groups = $rows | Group-Object { "$($_.day)|$($_.implementation)" }
foreach ($g in $groups) {
    $def = $g.Group | Where-Object { $_.mode -eq 'default' } | Select-Object -First 1
    $rel = $g.Group | Where-Object { $_.mode -eq 'release' } | Select-Object -First 1
    $any = $g.Group[0]
    $dates = @($g.Group | ForEach-Object { $_.measured } | Sort-Object -Unique)
    $md += "| $($any.day) | $(Format-Ms $def.part1_ms) | $(Format-Ms $def.part2_ms) | " +
        "$(Format-Ms $def.whole_run_ms) | $(Format-Ms $rel.part1_ms) | $(Format-Ms $rel.part2_ms) | " +
        "$($any.implementation) | $($dates[-1]) |"
}
# Other people's solutions, against Locus in release mode: they run no contracts either.
$refFile = Join-Path $root 'reference-timings.csv'
$slower = @()
if (Test-Path $refFile) {
    $refs = @(Import-Csv $refFile)
    $md += @(
        '',
        '## Other implementations',
        '',
        'Friends'' solutions to the same puzzles. "Measured" rows ran on this machine with the same input, timed',
        'like Locus (parsing and solving inside one fresh process, median of several runs) by',
        '`scripts\references.ps1`; their code stays out of this repo (`references.csv` pins where it is).',
        'Rust solutions print both answers from one binary, so they are timed as a whole process (start-up,',
        'reading the input and both parts, already compiled) against the whole `locus run --release`, which',
        'also compiles the `.loc` file.',
        '"Reported" rows are numbers their authors gave, on other machines. The last column compares each with',
        'Locus in release mode (no contracts, like the others); "slower" there means Locus lost.',
        '',
        '| Day | Who | Language | Part 1 | Part 2 | Whole run | How | Locus is |',
        '| ---: | --- | --- | ---: | ---: | ---: | --- | --- |'
    )
    foreach ($r in ($refs | Sort-Object { [int]$_.day }, who)) {
        $loc = $rows | Where-Object { [int]$_.day -eq [int]$r.day -and $_.mode -eq 'release' -and $_.implementation -eq $impl } |
            Select-Object -First 1
        $cmp = @()
        foreach ($p in '1', '2', 'whole') {
            $label = if ($p -eq 'whole') { 'whole run' } else { "part $p" }
            $theirs = if ($p -eq 'whole') { $r.whole_ms } else { $r."part${p}_ms" }
            $ours = if (-not $loc) { '' } elseif ($p -eq 'whole') { $loc.whole_run_ms } else { $loc."part${p}_ms" }
            if ("$theirs" -eq '' -or "$ours" -eq '' -or [double]$ours -eq 0) { continue }
            $ratio = [double]$theirs / [double]$ours
            if ($ratio -ge 1) {
                $cmp += ('{0} {1:N1}x faster' -f $label, $ratio)
            } else {
                $cmp += ('{0} {1:N1}x **slower**' -f $label, (1 / $ratio))
                $slower += "day $($r.day) $label ($($r.who), $($r.language), $($r.how)): $(Format-Ms $theirs) vs Locus $(Format-Ms $ours)"
            }
        }
        $how = $r.how
        if ($r.answers -eq 'differ') { $how += ', answers differ' }
        if ($r.note) { $how += "; $($r.note)" }
        $md += "| $($r.day) | $($r.who) | $($r.language) | $(Format-Ms $r.part1_ms) | $(Format-Ms $r.part2_ms) | " +
            "$(Format-Ms $r.whole_ms) | $how | " +
            "$($cmp -join ', ') |"
    }
}
$md | Set-Content -Encoding ascii (Join-Path $root 'TIMINGS.md')
foreach ($s in $slower) { Write-Warning "Locus is slower: $s" }
Write-Host "updated timings.csv and TIMINGS.md"
