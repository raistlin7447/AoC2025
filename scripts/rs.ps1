# Builds and runs a Rust baseline solution (rust\src\bin\dayNN.rs) and logs it like scripts\locus.ps1
# does Locus.
#   .\scripts\rs.ps1 start 6                          # first thing in the session (start 6 2 for part 2)
#   .\scripts\rs.ps1 new 6                            # rust\src\bin\day06.rs from a template
#   .\scripts\rs.ps1 test rust\src\bin\day06.rs       # cargo test --bin day06 (the example answers)
#   .\scripts\rs.ps1 run rust\src\bin\day06.rs [--part N]   # cargo build --release, then the real input
#   .\scripts\rs.ps1 check rust\src\bin\day06.rs      # cargo check --bin day06
# Each day is a binary of the Cargo project in rust\ whose main calls aoc::run(part1, part2)
# (rust\src\lib.rs), which times each part. The input is read from locus\dayNN\dayNN_input.txt, where
# scripts\fetch-input.ps1 saves it. Compile errors, failing tests and panics go to .rs-log.jsonl
# (gitignored), with a `call` event per command; see scripts\toolchain-log.ps1 and BASELINE.md.
. (Join-Path $PSScriptRoot 'toolchain-log.ps1')
$ErrorActionPreference = 'Continue'
$env:CARGO_TERM_COLOR = 'never'
$root = Resolve-Path (Join-Path $PSScriptRoot '..')
$log = Join-Path $root '.rs-log.jsonl'
$manifest = Join-Path $root 'rust\Cargo.toml'
$cmd = if ($args.Count -ge 1) { "$($args[0])" } else { '' }
$rest = @($args | Select-Object -Skip 1)

function Show-Usage {
    Write-Host 'usage: rs.ps1 start <day> [part] | new <day> | test <file> | run <file> [--part N] | check <file>'
    exit 2
}

# Logs rustc's errors (not warnings) from cargo's output.
function Add-CompileErrors([string[]]$Lines, [string]$Cmd, [string]$File) {
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        if ($Lines[$i] -notmatch '^error(?:\[(E\d+)\])?: (.*)$') { continue }
        $code = if ($Matches[1]) { $Matches[1] } else { 'error' }
        $message = $Matches[2]
        if ($message -match '^(could not compile|aborting due to|test failed|\d+ previous error)') { continue }
        $span = $null
        for ($j = $i + 1; $j -lt [math]::Min($i + 4, $Lines.Count); $j++) {
            if ($Lines[$j] -match '^\s*--> .*:(\d+):(\d+)') { $span = [ordered]@{ line = [int]$Matches[1]; col = [int]$Matches[2] } }
        }
        Add-LogEvent $log ([ordered]@{ kind = 'diagnostic'; cmd = $Cmd; file = $File; code = $code; message = $message
                span = $span })
    }
}

# The first line of a panic's message after "thread '...' panicked at <file>:<line>:<col>:".
function Get-PanicMessage([string[]]$Lines, [int]$From) {
    for ($i = $From; $i -lt $Lines.Count; $i++) {
        if ($Lines[$i] -match "^thread '[^']*'( \(\d+\))? panicked at ") {
            if ($i + 1 -lt $Lines.Count) { return $Lines[$i + 1] }
        }
        if ($Lines[$i] -match "^thread '[^']*'( \(\d+\))? has overflowed its stack") { return 'stack overflow' }
    }
    return ''
}

switch ($cmd) {
    'start' { Write-StartEvent $log 'rust' $rest; exit 0 }
    'new' {
        if ($rest.Count -lt 1) { Show-Usage }
        $n = [int]$rest[0]
        $file = Join-Path $root ('rust\src\bin\day{0:D2}.rs' -f $n)
        if (Test-Path $file) { Write-Error "$file already exists"; exit 1 }
        New-Item -ItemType Directory -Force (Split-Path $file) | Out-Null
        $template = @"
//! Advent of Code 2025 day $n.

fn part1(input: &str) -> usize {
    let rows: Vec<&str> = input.lines().collect();
    rows.len()
}

fn part2(_input: &str) -> usize {
    0
}

fn main() {
    aoc::run(part1, part2);
}

#[cfg(test)]
mod tests {
    use super::*;

    // Paste the puzzle's example input here.
    const EXAMPLE: &str = "";

    #[test]
    fn part1_example() {
        assert_eq!(part1(EXAMPLE), 0);
    }
}
"@
        [IO.File]::WriteAllText($file, ($template -replace "`r`n", "`n") + "`n", $script:LogEncoding)
        Write-Host "created $file"
        exit 0
    }
    { $_ -in 'test', 'run', 'check' } {
        $file = @($rest | Where-Object { "$_" -like '*.rs' } | Select-Object -First 1)
        if ($file.Count -eq 0 -or -not (Test-Path $file[0])) { Show-Usage }
        $file = "$($file[0])"
        $bin = [IO.Path]::GetFileNameWithoutExtension($file)
        $part = 0
        $i = [array]::IndexOf($rest, '--part')
        if ($i -ge 0 -and $i + 1 -lt $rest.Count) { $part = [int]$rest[$i + 1] }
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $release = $false
        if ($cmd -eq 'run') {
            $inputPath = Get-InputPath (Get-DayOfPath $file)
            if (-not (Test-Path $inputPath)) {
                Write-Error "No input at $inputPath (the user saves it with scripts\fetch-input.ps1)."
                exit 2
            }
            $release = $true
            $out = Invoke-Merged 'cargo' @('build', '--release', '--manifest-path', $manifest, '--bin', $bin)
            $code = $LASTEXITCODE
            Add-CompileErrors $out $cmd $file
            if ($code -eq 0) {
                $exe = Join-Path $root "rust\target\release\$bin.exe"
                $runArgs = @($inputPath)
                if ($part -ne 0) { $runArgs += "$part" }
                $ran = Invoke-Merged $exe $runArgs
                $code = $LASTEXITCODE
                $out += $ran
                if ($code -ne 0) {
                    $message = Get-PanicMessage $ran 0
                    $errCode = if ($message -eq 'stack overflow') { 'stack-overflow' } elseif ($message) { 'panic' } else { "exit $code" }
                    Add-LogEvent $log ([ordered]@{ kind = 'error'; cmd = 'run'; file = $file; code = $errCode; message = $message })
                }
            }
        } else {
            $cargoArgs = @($cmd, '--manifest-path', $manifest, '--bin', $bin)
            $out = Invoke-Merged 'cargo' $cargoArgs
            $code = $LASTEXITCODE
            Add-CompileErrors $out $cmd $file
            if ($cmd -eq 'test') {
                for ($k = 0; $k -lt $out.Count; $k++) {
                    if ($out[$k] -notmatch '^---- (\S+) stdout ----') { continue }
                    $name = $Matches[1]
                    $message = Get-PanicMessage $out ($k + 1)
                    $status = if ($message -like 'assertion*') { 'fail' } else { 'error' }
                    $errCode = if ($status -eq 'fail') { 'assertion' } elseif ($message -eq 'stack overflow') { 'stack-overflow' } else { 'panic' }
                    Add-LogEvent $log ([ordered]@{ kind = 'test'; cmd = 'test'; file = $file; test = $name; status = $status
                            code = $errCode; message = $message })
                }
            }
        }
        $sw.Stop()
        Add-CallEvent $log 'rust' $cmd $file $code $release $sw.Elapsed.TotalMilliseconds (Read-ToolOutput $out)
        exit $code
    }
    default { Show-Usage }
}
