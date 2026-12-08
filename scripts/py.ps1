# Runs a Python baseline solution (claude-python\dayNN\dayNN.py) and logs it like scripts\locus.ps1 does Locus.
#   .\scripts\py.ps1 start 6                      # first thing in the session (start 6 2 for part 2)
#   .\scripts\py.ps1 new 6                        # claude-python\day06\day06.py from a template
#   .\scripts\py.ps1 test claude-python\day06\day06.py   # every test_* function (the example answers)
#   .\scripts\py.ps1 run claude-python\day06\day06.py [--part N]   # part1/part2 on the real input
# The solution defines part1(text) and part2(text) over the input's whole text, plus test_* functions;
# scripts\py_harness.py imports it and runs them with CPython (`python` on the PATH). The input is read
# from locus\dayNN\dayNN_input.txt, where scripts\fetch-input.ps1 saves it. Syntax errors, failing tests
# and exceptions go to .py-log.jsonl (gitignored), with a `call` event per command; see
# scripts\toolchain-log.ps1 and BASELINE.md.
. (Join-Path $PSScriptRoot 'toolchain-log.ps1')
$root = Resolve-Path (Join-Path $PSScriptRoot '..')
$log = Join-Path $root '.py-log.jsonl'
$harness = Join-Path $PSScriptRoot 'py_harness.py'
$cmd = if ($args.Count -ge 1) { "$($args[0])" } else { '' }
$rest = @($args | Select-Object -Skip 1)

function Show-Usage {
    Write-Host 'usage: py.ps1 start <day> [part] | new <day> | test <file> | run <file> [--part N]'
    exit 2
}

switch ($cmd) {
    'start' { Write-StartEvent $log 'python' $rest; exit 0 }
    'new' {
        if ($rest.Count -lt 1) { Show-Usage }
        $n = [int]$rest[0]
        $dir = Join-Path $root ('claude-python\day{0:D2}' -f $n)
        $file = Join-Path $dir ('day{0:D2}.py' -f $n)
        if (Test-Path $file) { Write-Error "$file already exists"; exit 1 }
        New-Item -ItemType Directory -Force $dir | Out-Null
        $template = @"
"""Advent of Code 2025 day $n."""

# Paste the puzzle's example input here.
EXAMPLE = """\
"""


def part1(text: str) -> int:
    rows = text.splitlines()
    return len(rows)


def part2(text: str) -> int:
    return 0


def test_part1_example():
    assert part1(EXAMPLE) == 0
"@
        [IO.File]::WriteAllText($file, ($template -replace "`r`n", "`n") + "`n", $script:LogEncoding)
        Write-Host "created $file"
        exit 0
    }
    { $_ -in 'test', 'run' } {
        $file = @($rest | Where-Object { "$_" -like '*.py' } | Select-Object -First 1)
        if ($file.Count -eq 0 -or -not (Test-Path $file[0])) { Show-Usage }
        $file = "$($file[0])"
        $part = 0
        $i = [array]::IndexOf($rest, '--part')
        if ($i -ge 0 -and $i + 1 -lt $rest.Count) { $part = [int]$rest[$i + 1] }
        $sw = [Diagnostics.Stopwatch]::StartNew()
        if ($cmd -eq 'test') {
            $out = Invoke-Merged 'python' @('-I', '-X', 'utf8', $harness, 'test', $file, $log)
        } else {
            $day = Get-DayOfPath $file
            $inputPath = Get-InputPath $day
            if (-not (Test-Path $inputPath)) {
                Write-Error "No input for day $day at $inputPath (the user saves it with scripts\fetch-input.ps1)."
                exit 2
            }
            $out = Invoke-Merged 'python' @('-I', '-X', 'utf8', $harness, 'run', $file, $inputPath, $part, $log)
        }
        $code = $LASTEXITCODE
        $sw.Stop()
        Add-CallEvent $log 'python' $cmd $file $code $false $sw.Elapsed.TotalMilliseconds (Read-ToolOutput $out)
        exit $code
    }
    default { Show-Usage }
}
