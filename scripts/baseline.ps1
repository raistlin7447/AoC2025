# Compares each day's Locus solution with the Python and Rust baselines that fresh Claude sessions wrote
# for the same puzzle (BASELINE.md), and records it in baseline.csv and COMPARISON.md.
#   .\scripts\baseline.ps1            # every day that has a start event in a log or a baseline solution
#   .\scripts\baseline.ps1 -Day 6     # just day 6
#   .\scripts\baseline.ps1 -Runs 11   # more runs for steadier run times
#   .\scripts\baseline.ps1 -RenderOnly
#
# Iteration, from each language's toolchain log (.locus-log.jsonl, .py-log.jsonl, .rs-log.jsonl, all
# gitignored; scripts\toolchain-log.ps1 has the events):
#   - Example N: seconds from the part's `start` event to the first `test` command that passed every test
#     and a test named partN.
#   - Answer N: seconds from the part's `start` to the first `run` that printed part N's final answer
#     (the Locus solution's, which the user has confirmed on adventofcode.com).
#   - Part 2 is timed from its own `start`, sent when its text arrived, so the wait for part 1 to be
#     submitted does not count. Without one it is timed from part 1's answer, and marked.
#   - Commands, failed commands, compile errors, failing tests and runtime errors from part 1's start to
#     the run that printed both answers, counted as scripts\drafts.ps1 counts them. Later commands (a
#     language change, a check before committing) are not iteration.
# Size: scripts\size.py (non-whitespace characters without comments, examples and tests).
# Speed, release mode: Locus from timings.csv (scripts\timings.ps1, `locus run --release`); Python and Rust
# measured here the same way: -Runs fresh processes, median part times (inside the process, parsing
# included) and median whole process. Python is CPython; Rust is `cargo build --release`, timed already
# built. Answers that differ from Locus's are flagged.
# A day whose log is gone keeps its earlier iteration numbers; one without an input keeps its run times.
param(
    [int[]]$Day = @(),
    [int]$Runs = 5,
    [switch]$RenderOnly
)
. (Join-Path $PSScriptRoot 'toolchain-log.ps1')
$ErrorActionPreference = 'Continue'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$csv = Join-Path $root 'baseline.csv'
$langs = 'locus', 'python', 'rust'
$columns = 'day', 'language', 'version', 'example1_s', 'answer1_s', 'example2_s', 'answer2_s', 'total_s',
    'part2_from', 'commands', 'failed_commands', 'compile_errors', 'failing_tests', 'runtime_errors',
    'toolchain_s', 'size_chars', 'part1_ms', 'part2_ms', 'whole_run_ms', 'answers', 'measured'

$rows = @()
if (Test-Path $csv) { $rows = @(Import-Csv $csv) }

function Get-Median([double[]]$xs) {
    $s = $xs | Sort-Object
    $n = $s.Count
    if ($n -eq 0) { return $null }
    if ($n % 2 -eq 1) { return $s[($n - 1) / 2] }
    return ($s[$n / 2 - 1] + $s[$n / 2]) / 2
}

function Read-Log([string]$Name) {
    $path = Join-Path $root $Name
    if (-not (Test-Path $path)) { return @() }
    return @(Get-Content $path | Where-Object { $_.Trim() } | ForEach-Object { $_ | ConvertFrom-Json })
}

# PowerShell 7 turns RFC 3339 strings into dates while reading JSON; Windows PowerShell leaves them as text.
function Get-Ts($e) {
    if ($e.ts -is [datetime]) { return $e.ts.ToUniversalTime() }
    return [datetime]::Parse($e.ts, [Globalization.CultureInfo]::InvariantCulture,
        [Globalization.DateTimeStyles]::AdjustToUniversal -bor [Globalization.DateTimeStyles]::AssumeUniversal)
}

function Get-Source([string]$Lang, [int]$N) {
    $dd = 'day{0:D2}' -f $N
    switch ($Lang) {
        'locus' { return Join-Path $root "locus\$dd\$dd.loc" }
        'python' { return Join-Path $root "claude-python\$dd\$dd.py" }
        'rust' { return Join-Path $root "rust\src\bin\$dd.rs" }
    }
}

function Get-Answer($call, [int]$Part) {
    if ($null -eq $call.answers) { return $null }
    $p = $call.answers.PSObject.Properties["$Part"]
    if ($p) { return "$($p.Value)" }
    return $null
}

# Iteration numbers for one language and day from its log, or $null without a start event.
function Get-Session($Events, [int]$N, $Final) {
    $mine = @($Events | Where-Object {
            $d = if ($_.kind -eq 'start' -or $_.kind -eq 'call') { $_.day } else { Get-DayOfPath $_.file }
            $null -ne $d -and [int]$d -eq $N })
    $start1 = @($mine | Where-Object { $_.kind -eq 'start' -and [int]$_.part -eq 1 } | Select-Object -First 1)
    if ($start1.Count -eq 0) { return $null }
    $t1 = Get-Ts $start1[0]
    $mine = @($mine | Where-Object { (Get-Ts $_) -ge $t1 })
    $calls = @($mine | Where-Object { $_.kind -eq 'call' })
    $start2 = @($mine | Where-Object { $_.kind -eq 'start' -and [int]$_.part -eq 2 } | Select-Object -First 1)

    $firstExample = {
        param([int]$P, [datetime]$From)
        foreach ($c in $calls) {
            if ($c.cmd -ne 'test' -or [int]$c.exit -ne 0 -or (Get-Ts $c) -lt $From) { continue }
            if (@($c.passed | Where-Object { "$_" -match "part_?$P(\D|$)" }).Count -gt 0) { return Get-Ts $c }
        }
        return $null
    }
    $firstAnswer = {
        param([int]$P, [datetime]$From)
        if (-not $Final.ContainsKey($P)) { return $null }
        foreach ($c in $calls) {
            if ($c.cmd -ne 'run' -or (Get-Ts $c) -lt $From) { continue }
            if ((Get-Answer $c $P) -eq $Final[$P]) { return Get-Ts $c }
        }
        return $null
    }
    $secs = { param($At, [datetime]$From) if ($null -eq $At) { '' } else { [math]::Round(($At - $From).TotalSeconds) } }

    $e1 = & $firstExample 1 $t1
    $a1 = & $firstAnswer 1 $t1
    $from2 = 'start'
    if ($start2.Count) {
        $t2 = Get-Ts $start2[0]
    } elseif ($a1) {
        $t2 = $a1; $from2 = 'answer1'
    } else {
        $t2 = $t1; $from2 = 'start1'
    }
    $e2 = & $firstExample 2 $t2
    $a2 = & $firstAnswer 2 $t2
    $total = ''
    if ($a1 -and $a2) {
        $total = (& $secs $a1 $t1) + (& $secs $a2 $t2)
        $end = $a2
        $mine = @($mine | Where-Object { (Get-Ts $_) -le $end })
        $calls = @($calls | Where-Object { (Get-Ts $_) -le $end })
    }

    $diag = @($mine | Where-Object { $_.kind -eq 'diagnostic' })
    $tests = @($mine | Where-Object { $_.kind -eq 'test' -and $_.status -ne 'pass' })
    $rt = @($mine | Where-Object { $_.kind -eq 'error' -or ($_.kind -eq 'test' -and $_.status -eq 'error') })
    $toolMs = 0
    foreach ($c in $calls) { $toolMs += [double]$c.ms }
    return [ordered]@{
        example1_s = & $secs $e1 $t1; answer1_s = & $secs $a1 $t1
        example2_s = & $secs $e2 $t2; answer2_s = & $secs $a2 $t2; total_s = $total; part2_from = $from2
        commands = $calls.Count; failed_commands = @($calls | Where-Object { [int]$_.exit -ne 0 }).Count
        compile_errors = $diag.Count; failing_tests = $tests.Count; runtime_errors = $rt.Count
        toolchain_s = [math]::Round($toolMs / 1000, 1)
    }
}

# Runs a command -Runs times: median part times from its `partN: answer   (ms)` lines, median whole time.
function Measure-Runs([scriptblock]$Command) {
    $p1 = @(); $p2 = @(); $whole = @(); $answers = @{}
    for ($i = 0; $i -lt $Runs; $i++) {
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $out = @(& $Command)
        $sw.Stop()
        if ($LASTEXITCODE -ne 0) { return $null }
        $whole += $sw.Elapsed.TotalMilliseconds
        foreach ($line in $out) {
            if ("$line" -match '^part([12]):\s+(\S+)\s+\(([\d.]+) ms\)') {
                $answers[[int]$Matches[1]] = $Matches[2]
                if ($Matches[1] -eq '1') { $p1 += [double]$Matches[3] } else { $p2 += [double]$Matches[3] }
            }
        }
    }
    return [ordered]@{
        part1_ms = if ($p1.Count) { [math]::Round((Get-Median $p1), 3) } else { '' }
        part2_ms = if ($p2.Count) { [math]::Round((Get-Median $p2), 3) } else { '' }
        whole_run_ms = [math]::Round((Get-Median $whole), 1)
        answers = $answers
    }
}

$logs = @{ locus = Read-Log '.locus-log.jsonl'; python = Read-Log '.py-log.jsonl'; rust = Read-Log '.rs-log.jsonl' }
$days = @()
if (-not $RenderOnly) {
    $found = @()
    foreach ($l in $langs) { $found += @($logs[$l] | Where-Object { $_.kind -eq 'start' } | ForEach-Object { [int]$_.day }) }
    foreach ($f in @(Get-ChildItem (Join-Path $root 'claude-python') -Directory -ErrorAction SilentlyContinue)) {
        if ($f.Name -match '^day(\d\d)$') { $found += [int]$Matches[1] }
    }
    foreach ($f in @(Get-ChildItem (Join-Path $root 'rust\src\bin') -Filter 'day*.rs' -ErrorAction SilentlyContinue)) {
        if ($f.Name -match '^day(\d\d)\.rs$') { $found += [int]$Matches[1] }
    }
    $days = @($found | Sort-Object -Unique)
    if ($Day.Count) { $days = @($days | Where-Object { $Day -contains $_ }) }
}

$exe = if ($env:LOCUS) { $env:LOCUS } else { Join-Path $root '..\locus\bin\go\locus.exe' }
$locusVer = (& $exe version)
$locusImpl = if ($locusVer -match '^locus (\S+) \((\S+)\)') { "$($Matches[2]) $($Matches[1])" } else { $locusVer }
$versions = @{
    locus  = "Locus $locusImpl"
    python = (& python --version 2>&1) -replace '^Python ', 'Python '
    rust   = (& rustc --version) -replace '^rustc (\S+).*', 'Rust $1'
}
$timings = @()
if (Test-Path (Join-Path $root 'timings.csv')) { $timings = @(Import-Csv (Join-Path $root 'timings.csv')) }
$scratchLog = Join-Path ([IO.Path]::GetTempPath()) 'baseline-measure.jsonl'

foreach ($n in $days) {
    $dd = 'day{0:D2}' -f $n
    $inputPath = Get-InputPath $n
    $haveInput = Test-Path $inputPath
    # The final answers: the Locus solution's, which the user confirmed on adventofcode.com.
    $final = @{}
    $locusSrc = Get-Source 'locus' $n
    if ($haveInput -and (Test-Path $locusSrc)) {
        foreach ($line in (& $exe run --json --release $locusSrc 2>$null)) {
            if ("$line".StartsWith('{')) {
                $j = $line | ConvertFrom-Json
                if ($j.kind -eq 'answer') { $final[[int]$j.part] = "$($j.value)" }
            }
        }
    }
    foreach ($lang in $langs) {
        $src = Get-Source $lang $n
        $old = $rows | Where-Object { [int]$_.day -eq $n -and $_.language -eq $lang } | Select-Object -First 1
        $session = Get-Session $logs[$lang] $n $final
        if (-not (Test-Path $src) -and -not $session -and -not $old) { continue }
        $row = [ordered]@{}
        foreach ($c in $columns) { $row[$c] = if ($old) { $old.$c } else { '' } }
        $row.day = $n; $row.language = $lang; $row.version = $versions[$lang]
        if ($session) { foreach ($k in $session.Keys) { $row[$k] = $session[$k] } }
        if (Test-Path $src) { $row.size_chars = [int](-split (& python -I (Join-Path $PSScriptRoot 'size.py') $src))[0] }

        $speed = $null
        if ($haveInput -and (Test-Path $src)) {
            switch ($lang) {
                'locus' {
                    $t = $timings | Where-Object { [int]$_.day -eq $n -and $_.mode -eq 'release' -and
                        $_.implementation -eq $locusImpl } | Select-Object -First 1
                    if ($t) {
                        $speed = [ordered]@{ part1_ms = $t.part1_ms; part2_ms = $t.part2_ms
                            whole_run_ms = $t.whole_run_ms; answers = $final }
                    } else {
                        Write-Warning "${dd}: no release timing for Locus; run .\scripts\timings.ps1 -Day $n first"
                    }
                }
                'python' {
                    $harness = Join-Path $PSScriptRoot 'py_harness.py'
                    $speed = Measure-Runs { & python -I -X utf8 $harness run $src $inputPath 0 $scratchLog }
                }
                'rust' {
                    $env:CARGO_TERM_COLOR = 'never'
                    & cargo build --release --quiet --manifest-path (Join-Path $root 'rust\Cargo.toml') --bin $dd 2>$null
                    if ($LASTEXITCODE -eq 0) {
                        $binExe = Join-Path $root "rust\target\release\$dd.exe"
                        $speed = Measure-Runs { & $binExe $inputPath }
                    }
                }
            }
            if (-not $speed) { Write-Warning "${dd} ${lang}: the solution failed on the input; run it to see why" }
        }
        if ($speed) {
            $row.part1_ms = $speed.part1_ms; $row.part2_ms = $speed.part2_ms; $row.whole_run_ms = $speed.whole_run_ms
            $row.answers = if ($final.Count -eq 0) { '' } else { 'same' }
            foreach ($p in $final.Keys) {
                if ($speed.answers[$p] -ne $final[$p]) {
                    $row.answers = 'differ'
                    Write-Warning "${dd} ${lang}: part $p answer $($speed.answers[$p]) differs from Locus's"
                }
            }
            $row.measured = Get-Date -Format 'yyyy-MM-dd'
        }
        $rows = @($rows | Where-Object { -not ([int]$_.day -eq $n -and $_.language -eq $lang) }) + [pscustomobject]$row
        Write-Host ("{0} {1}: answers at {2} s and {3} s ({4} commands, {5} failed), {6} chars, whole run {7} ms" -f
            $dd, $lang, $row.answer1_s, $row.answer2_s, $row.commands, $row.failed_commands, $row.size_chars, $row.whole_run_ms)
    }
}
if (Test-Path $scratchLog) { Remove-Item $scratchLog }

$order = @{ locus = 0; python = 1; rust = 2 }
$rows = @($rows | Sort-Object { [int]$_.day }, { $order[$_.language] })
if ($rows.Count) {
    $rows | Select-Object $columns | Export-Csv $csv -NoTypeInformation
} else {
    Set-Content -Encoding ascii $csv (($columns | ForEach-Object { '"' + $_ + '"' }) -join ',')
}

function Format-Secs($v) {
    if ("$v" -eq '') { return '-' }
    $t = [TimeSpan]::FromSeconds([double]$v)
    if ($t.TotalHours -ge 1) { return '{0}:{1:D2}:{2:D2}' -f [int][math]::Floor($t.TotalHours), $t.Minutes, $t.Seconds }
    return '{0}:{1:D2}' -f $t.Minutes, $t.Seconds
}
function Format-Ms($v) {
    if ("$v" -eq '') { return '-' }
    $ms = [double]$v
    if ($ms -ge 1000) { return '{0:N2} s' -f ($ms / 1000) }
    if ($ms -ge 10) { return '{0:N0} ms' -f $ms }
    return '{0:N2} ms' -f $ms
}
# Bold the best (lowest) value of a column among a day's rows.
function Format-Best($Rows, $Row, [string]$Col, [scriptblock]$Fmt) {
    $text = & $Fmt $Row.$Col
    if ("$($Row.$Col)" -eq '') { return $text }
    $vals = @($Rows | Where-Object { "$($_.$Col)" -ne '' } | ForEach-Object { [double]$_.$Col })
    if ($vals.Count -gt 1 -and [double]$Row.$Col -eq ($vals | Measure-Object -Minimum).Minimum) { return "**$text**" }
    return $text
}

$plain = { param($v) if ("$v" -eq '') { '-' } else { "$v" } }
$cpu = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name.Trim()
$md = @(
    '# Locus against Claude''s Python and Rust',
    '',
    'Each day from 6 on, three fresh Claude sessions solve the same puzzle with the same model and the same',
    'example-first workflow: one in Locus, one in Python, one in Rust, none seeing another''s code',
    '(protocol in [BASELINE.md](BASELINE.md)). Written by `scripts\baseline.ps1`; do not edit by hand.',
    'Days 1-5 were backfilled after their Locus solutions (see BASELINE.md): Locus has no iteration numbers there,',
    'so compare their iteration columns only between Python and Rust.',
    '',
    'Iteration (from each language''s toolchain log): minutes from the session''s start on a part to the first',
    'test run that passed that part''s example ("Example"), and to the first run that printed the final',
    'answer ("Answer"). Part 2 counts from when its text arrived. "Total" adds the two answer times. Commands',
    'are test, run and check calls through the wrapper scripts, up to the run that printed both answers;',
    '"Failed" are those that exited with an',
    'error; the mistake columns count compile or syntax errors, failing tests and runtime errors.',
    '"Size" is non-whitespace characters without comments, the example or tests (`scripts\size.py`).',
    '',
    "Release speed, on the same input, median of several fresh processes on $cpu`: part times are inside",
    'the process with parsing included; "Whole run" is the process, which for Locus includes compiling the',
    '`.loc` file and for Python starting CPython; Rust was built with `cargo build --release` beforehand.',
    'The best value of a day is in bold.',
    '',
    '| Day | Language | Example 1 | Answer 1 | Example 2 | Answer 2 | Total | Commands | Failed | Compile errors | Failing tests | Runtime errors | Size | Part 1 | Part 2 | Whole run |',
    '| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |'
)
$fmtS = { param($v) Format-Secs $v }
$fmtMs = { param($v) Format-Ms $v }
foreach ($g in ($rows | Group-Object { [int]$_.day } | Sort-Object { [int]$_.Name })) {
    foreach ($r in $g.Group) {
        $lang = $r.version
        if ($r.answers -eq 'differ') { $lang += ' (answers differ)' }
        $a2 = Format-Secs $r.answer2_s
        if ($r.part2_from -and $r.part2_from -ne 'start' -and "$($r.answer2_s)" -ne '') { $a2 += '*' }
        $md += "| $($r.day) | $lang | $(Format-Secs $r.example1_s) | $(Format-Secs $r.answer1_s) | " +
            "$(Format-Secs $r.example2_s) | $a2 | $(Format-Best $g.Group $r 'total_s' $fmtS) | " +
            "$(Format-Best $g.Group $r 'commands' $plain) | $(Format-Best $g.Group $r 'failed_commands' $plain) | " +
            "$(& $plain $r.compile_errors) | $(& $plain $r.failing_tests) | $(& $plain $r.runtime_errors) | " +
            "$(Format-Best $g.Group $r 'size_chars' $plain) | $(Format-Best $g.Group $r 'part1_ms' $fmtMs) | " +
            "$(Format-Best $g.Group $r 'part2_ms' $fmtMs) | $(Format-Best $g.Group $r 'whole_run_ms' $fmtMs) |"
    }
}
if ($rows.Count -eq 0) { $md += @('', 'No day has baselines yet: day 6 is the first.') }
if (@($rows | Where-Object { $_.part2_from -and $_.part2_from -ne 'start' }).Count) {
    $md += @('', '\* No `start` event for part 2: timed from the first correct part 1 answer, so it includes the wait for part 2.')
}

# Totals over the days every language finished, so each sum covers the same puzzles.
$complete = @($rows | Group-Object { [int]$_.day } | Where-Object {
        $_.Count -eq $langs.Count -and @($_.Group | Where-Object { "$($_.total_s)" -eq '' -or "$($_.whole_run_ms)" -eq '' -or
                $_.answers -eq 'differ' }).Count -eq 0 })
if ($complete.Count) {
    $md += @(
        '',
        "## All days ($(@($complete | ForEach-Object { $_.Name }) -join ', '))",
        '',
        'Sums over the days where every language reached both answers and was timed.',
        '',
        '| Language | Total | Commands | Failed | Compile errors | Failing tests | Runtime errors | Size | Part 1 + Part 2 | Whole runs |',
        '| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |'
    )
    foreach ($lang in $langs) {
        $rs = @($complete | ForEach-Object { $_.Group } | Where-Object { $_.language -eq $lang })
        $sum = { param($col) ($rs | ForEach-Object { if ("$($_.$col)" -eq '') { 0 } else { [double]$_.$col } } |
                Measure-Object -Sum).Sum }
        $parts = (& $sum 'part1_ms') + (& $sum 'part2_ms')
        $md += "| $($rs[0].version) | $(Format-Secs (& $sum 'total_s')) | $(& $sum 'commands') | $(& $sum 'failed_commands') | " +
            "$(& $sum 'compile_errors') | $(& $sum 'failing_tests') | $(& $sum 'runtime_errors') | $(& $sum 'size_chars') | " +
            "$(Format-Ms $parts) | $(Format-Ms (& $sum 'whole_run_ms')) |"
    }
}
$md | Set-Content -Encoding ascii (Join-Path $root 'COMPARISON.md')
Write-Host 'updated baseline.csv and COMPARISON.md'
