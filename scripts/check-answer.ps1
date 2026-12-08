# Says whether an answer for a 2025 day is right, without printing the right one. These puzzles were
# solved in 2025, so AoC already has the answers: the reference is what the user's own Python solution
# (python\dayNN\dayNN_partN.py) prints on the same input, and nothing is submitted.
#   .\scripts\check-answer.ps1 1 1 1234     # day 1, part 1: prints right, wrong or unknown
#
# The first check of a part runs the user's solution in python\dayNN\ (it reads dayNN_input.txt from
# there; the input is copied from locus\dayNN\ and is gitignored), keeps its last printed line in
# .answers\ (gitignored) and records its whole-process time, median of 5 runs, in user-python.csv. It
# never prints the reference answer, so a session can check its own answer without learning the value.
param(
    [Parameter(Mandatory = $true)][int]$Day,
    [Parameter(Mandatory = $true)][ValidateSet(1, 2)][int]$Part,
    [Parameter(Mandatory = $true)][string]$Answer
)

$root = Resolve-Path (Join-Path $PSScriptRoot '..')
$dd = 'day{0:D2}' -f $Day
$cache = Join-Path $root '.answers'
$known = Join-Path $cache "${dd}_part$Part.txt"

if (-not (Test-Path $known)) {
    $dir = Join-Path $root "python\$dd"
    $src = Join-Path $dir "${dd}_part$Part.py"
    if (-not (Test-Path $src)) { Write-Output 'unknown: the user has no solution for this part'; exit 2 }
    $input = Join-Path $dir "${dd}_input.txt"
    if (-not (Test-Path $input)) {
        $fetched = Join-Path $root "locus\$dd\${dd}_input.txt"
        if (-not (Test-Path $fetched)) { Write-Output "unknown: no input; run .\scripts\fetch-input.ps1 $Day"; exit 2 }
        Copy-Item $fetched $input
    }
    $times = @()
    $printed = ''
    Push-Location $dir
    try {
        for ($i = 0; $i -lt 5; $i++) {
            $sw = [Diagnostics.Stopwatch]::StartNew()
            $out = @(& python -I -X utf8 $src 2>$null)
            $sw.Stop()
            if ($LASTEXITCODE -ne 0) { Write-Output 'unknown: the user''s solution failed'; exit 2 }
            $times += $sw.Elapsed.TotalMilliseconds
            $printed = (@($out | Where-Object { $_.Trim() -ne '' }) | Select-Object -Last 1)
        }
    }
    finally { Pop-Location }
    New-Item -ItemType Directory -Force $cache | Out-Null
    Set-Content -Path $known -Value "$printed".Trim() -Encoding utf8 -NoNewline

    $csv = Join-Path $root 'user-python.csv'
    $rows = @()
    if (Test-Path $csv) { $rows = @(Import-Csv $csv | Where-Object { -not ([int]$_.day -eq $Day -and [int]$_.part -eq $Part) }) }
    $s = $times | Sort-Object
    $python = (& python --version 2>&1) -replace '^Python ', 'Python '
    $rows += [pscustomobject]@{ day = $Day; part = $Part; language = "$python"; whole_ms = [math]::Round($s[2], 1)
        measured = (Get-Date -Format 'yyyy-MM-dd') }
    $rows | Sort-Object { [int]$_.day }, { [int]$_.part } | Export-Csv $csv -NoTypeInformation
}

$expected = (Get-Content $known -Raw).Trim()
if ($Answer.Trim() -eq $expected) { Write-Output 'right'; exit 0 }
Write-Output 'wrong'
exit 1
