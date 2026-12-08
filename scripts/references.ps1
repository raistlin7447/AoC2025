# Measures other people's solutions listed in references.csv on this machine's inputs, so TIMINGS.md can
# compare Locus with them, and records the results in reference-timings.csv.
#   .\scripts\references.ps1            # every listed solution whose day has an input file
#   .\scripts\references.ps1 -Day 5     # just day 5
#   .\scripts\references.ps1 -Runs 11   # more runs for steadier numbers
#
# A listed solution is fetched once, at its pinned commit, into .references\ (gitignored: the code is
# theirs, under their terms, and is never committed here). Each part runs -Runs times, each in a fresh
# process, and the median time inside the part is kept (parsing the input included, as for Locus).
# Rows with reported times instead of a repo are copied as they are. A solution whose answers differ
# from Locus's is flagged: its time is not comparable.
# Python solutions must define read_file(path), part1(data) and part2(data) (scripts\ref_harness.py).
# Rust solutions are a Cargo project with one binary per day (`path` is its src/bin file) that reads the
# file at `input_path` and prints part 1's answer, then part 2's. The project is cloned at the commit,
# built with `cargo build --release`, given our input at `input_path` (in the clone only), and timed as
# a whole process (`whole_ms`: start-up, reading the input and both parts), since the parts cannot be
# timed apart without changing their code.
param(
    [int[]]$Day = @(),
    [int]$Runs = 5
)

$root = Resolve-Path (Join-Path $PSScriptRoot '..')
$exe = if ($env:LOCUS) { $env:LOCUS } else { Join-Path $root '..\locus\bin\go\locus.exe' }
$harness = Join-Path $PSScriptRoot 'ref_harness.py'
$cache = Join-Path $root '.references'
$out = Join-Path $root 'reference-timings.csv'

function Get-Median([double[]]$xs) {
    $s = $xs | Sort-Object
    $n = $s.Count
    if ($n -eq 0) { return $null }
    if ($n % 2 -eq 1) { return $s[($n - 1) / 2] }
    return ($s[$n / 2 - 1] + $s[$n / 2]) / 2
}

$rows = @()
if (Test-Path $out) { $rows = @(Import-Csv $out) }
$python = (& python --version 2>&1) -replace '^Python ', 'Python '
$locusAnswers = @{}

foreach ($ref in Import-Csv (Join-Path $root 'references.csv')) {
    $n = [int]$ref.day
    if ($Day.Count -gt 0 -and $Day -notcontains $n) { continue }
    $dd = '{0:D2}' -f $n
    $key = { param($r) "$($r.day)|$($r.who)|$($r.language)" }
    if (-not $ref.repo) {
        $row = [pscustomobject]@{ day = $n; who = $ref.who; language = $ref.language; part1_ms = $ref.reported_part1_ms
            part2_ms = $ref.reported_part2_ms; how = 'reported'; answers = ''; measured = ''; note = $ref.note }
        $rows = @($rows | Where-Object { (& $key $_) -ne (& $key $row) }) + $row
        continue
    }
    $input = Join-Path $root "locus\day$dd\day${dd}_input.txt"
    if (-not (Test-Path $input)) { Write-Host "day $n ($($ref.who)): skipped, no input"; continue }
    if ($ref.language -ne 'Python' -and $ref.language -ne 'Rust') {
        Write-Warning "day $n ($($ref.who)): no runner for $($ref.language)"
        continue
    }

    if (-not $locusAnswers.ContainsKey($n)) {
        $answers = @{}
        foreach ($line in (& $exe run --json --release (Join-Path $root "locus\day$dd\day$dd.loc") 2>$null)) {
            if ($line.StartsWith('{')) {
                $j = $line | ConvertFrom-Json
                if ($j.kind -eq 'answer') { $answers[[int]$j.part] = "$($j.value)" }
            }
        }
        $locusAnswers[$n] = $answers
    }

    if ($ref.language -eq 'Rust') {
        if (-not (Get-Command cargo -ErrorAction SilentlyContinue)) {
            Write-Warning "day $n ($($ref.who)): cargo not found; install Rust with rustup"
            continue
        }
        $dir = Join-Path $cache ("{0}@{1}" -f ($ref.repo -replace '/', '_'), $ref.commit.Substring(0, 12))
        if (-not (Test-Path (Join-Path $dir 'Cargo.toml'))) {
            New-Item -ItemType Directory -Force $dir | Out-Null
            git -C $dir init -q
            git -C $dir fetch -q --depth 1 "https://github.com/$($ref.repo).git" $ref.commit
            git -C $dir checkout -q FETCH_HEAD
        }
        $bin = [IO.Path]::GetFileNameWithoutExtension($ref.path)
        $rust = (& rustc --version) -replace '^rustc (\S+).*', 'Rust $1'
        Push-Location $dir
        try {
            cargo build --release --quiet --bin $bin 2>$null
            if ($LASTEXITCODE -ne 0) { Write-Warning "day $n ($($ref.who)): cargo build failed"; continue }
            Copy-Item $input (Join-Path $dir $ref.input_path) -Force
            $binExe = Join-Path $dir "target\release\$bin.exe"
            $times = @()
            for ($i = 0; $i -lt $Runs; $i++) {
                $sw = [Diagnostics.Stopwatch]::StartNew()
                $printed = @(& $binExe 2>$null | Where-Object { $_.Trim() -ne '' })
                $sw.Stop()
                $times += $sw.Elapsed.TotalMilliseconds
            }
        }
        finally { Pop-Location }
        $same = $true
        foreach ($part in 1, 2) {
            # The last word of the line, with a printed tuple such as `(43, 37)` read as `43,37`.
            $line = if ($printed.Count -ge $part) { ($printed[$part - 1] -replace '[()\[\]]', '') -replace ',\s+', ',' } else { '' }
            $answer = if ($line) { (-split $line)[-1] } else { '' }
            if ($locusAnswers[$n].ContainsKey($part) -and $locusAnswers[$n][$part] -ne $answer) {
                $same = $false
                Write-Warning "day $n part $part ($($ref.who)): answer $answer differs from Locus's $($locusAnswers[$n][$part])"
            }
        }
        $row = [pscustomobject]@{ day = $n; who = $ref.who; language = $rust; part1_ms = ''; part2_ms = ''
            whole_ms = [math]::Round((Get-Median $times), 2); how = 'measured'
            answers = $(if ($same) { 'same' } else { 'differ' }); measured = (Get-Date -Format 'yyyy-MM-dd'); note = $ref.note }
        $rows = @($rows | Where-Object { -not ([int]$_.day -eq $n -and $_.who -eq $row.who -and $_.how -eq 'measured') }) + $row
        Write-Host ("day {0} {1} ({2}): whole process {3} ms, answers {4}" -f $n, $ref.who, $rust, $row.whole_ms, $row.answers)
        continue
    }

    $file = Join-Path $cache ("{0}\{1}" -f ($ref.repo -replace '/', '_'), ($ref.commit + '_' + ($ref.path -replace '[\\/ ]', '_')))
    if (-not (Test-Path $file)) {
        New-Item -ItemType Directory -Force (Split-Path $file) | Out-Null
        $url = "https://raw.githubusercontent.com/$($ref.repo)/$($ref.commit)/" + (($ref.path -split '/' | ForEach-Object { [uri]::EscapeDataString($_) }) -join '/')
        Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $file
    }

    $ms = @{}; $same = $true
    foreach ($part in 1, 2) {
        $times = @()
        for ($i = 0; $i -lt $Runs; $i++) {
            $j = (& python -I -W ignore $harness $file $input $part) | ConvertFrom-Json
            $times += [double]$j.ms
            $answer = $j.answer
        }
        $ms[$part] = [math]::Round((Get-Median $times), 3)
        if ($locusAnswers[$n].ContainsKey($part) -and $locusAnswers[$n][$part] -ne $answer) {
            $same = $false
            Write-Warning "day $n part $part ($($ref.who)): answer $answer differs from Locus's $($locusAnswers[$n][$part])"
        }
    }
    $row = [pscustomobject]@{ day = $n; who = $ref.who; language = $python; part1_ms = $ms[1]; part2_ms = $ms[2]
        how = 'measured'; answers = $(if ($same) { 'same' } else { 'differ' }); measured = (Get-Date -Format 'yyyy-MM-dd')
        note = $ref.note }
    $rows = @($rows | Where-Object { -not ([int]$_.day -eq $n -and $_.who -eq $row.who -and $_.how -eq 'measured') }) + $row
    Write-Host ("day {0} {1} ({2}): part 1 {3} ms, part 2 {4} ms, answers {5}" -f $n, $ref.who, $python, $ms[1], $ms[2],
        $row.answers)
}

# One column set for every row: Export-Csv takes its columns from the first row only.
$rows | Sort-Object { [int]$_.day }, who, how |
    Select-Object day, who, language, part1_ms, part2_ms, whole_ms, how, answers, measured, note |
    Export-Csv $out -NoTypeInformation
Write-Host "updated reference-timings.csv"
& (Join-Path $PSScriptRoot 'timings.ps1') -RenderOnly
