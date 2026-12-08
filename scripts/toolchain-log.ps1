# Shared by scripts\locus.ps1, scripts\py.ps1 and scripts\rs.ps1 (dot-sourced): the events every
# language's toolchain log holds beside its own diagnostics, so scripts\baseline.ps1 can compare them.
#   {"kind":"start","lang":"python","day":6,"part":1,"ts":...}      the session started work on a part
#   {"kind":"call","lang":"python","cmd":"test","day":6,"file":...,"exit":0,"ms":812,
#    "passed":["part1_example"],"failed":[],"answers":{"1":"142"},"ts":...}    one per toolchain command
# Failures are logged as the Locus toolchain logs them (..\locus\spec\CLI.md, "Event log"): `diagnostic`
# (compile or syntax error), `test` (status fail or error), `error` (runtime error), each with `file`
# and `code`.

$script:LogEncoding = New-Object Text.UTF8Encoding $false

function Get-UtcStamp {
    (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
}

function Add-LogEvent([string]$Log, $Fields) {
    if (-not $Fields.Contains('ts')) { $Fields['ts'] = Get-UtcStamp }
    $line = (ConvertTo-Json -InputObject ([pscustomobject]$Fields) -Compress -Depth 6) + "`n"
    [IO.File]::AppendAllText($Log, $line, $script:LogEncoding)
}

function Get-DayOfPath($Path) {
    if ("$Path" -match 'day(\d\d)') { return [int]$Matches[1] }
    return $null
}

# `<script> start <day> [part]`: run first thing in a session, before reading the puzzle (part 1), and
# again on receiving part 2's text, before reading it.
function Write-StartEvent([string]$Log, [string]$Lang, $Rest) {
    $rest = @($Rest)
    if ($rest.Count -lt 1 -or "$($rest[0])" -notmatch '^\d+$') {
        Write-Error "usage: start <day> [part]"
        exit 2
    }
    $part = 1
    if ($rest.Count -ge 2) { $part = [int]$rest[1] }
    Add-LogEvent $Log ([ordered]@{ kind = 'start'; lang = $Lang; day = [int]$rest[0]; part = $part })
    Write-Host ("day {0} part {1}: started {2} at {3}" -f $rest[0], $part, $Lang, (Get-Date -Format 'HH:mm:ss'))
}

# Reads test results and answers from a toolchain's output: Locus's and the Python harness's
# `ok   name (ms)` / `FAIL name` / `ERROR name` and `part1: answer   (ms)` lines, `locus --json` objects,
# and cargo's `test tests::name ... ok|FAILED`.
function Read-ToolOutput($Lines) {
    $passed = New-Object System.Collections.Generic.List[string]
    $failed = New-Object System.Collections.Generic.List[string]
    $answers = [ordered]@{}
    foreach ($raw in @($Lines)) {
        $line = "$raw"
        if ($line.StartsWith('{')) {
            try { $j = $line | ConvertFrom-Json } catch { continue }
            if ($j.kind -eq 'test') {
                if ($j.status -eq 'pass') { $passed.Add($j.test) } else { $failed.Add($j.test) }
            } elseif ($j.kind -eq 'answer') {
                $answers["$($j.part)"] = "$($j.value)"
            }
        } elseif ($line -match '^ok\s+(\S+)') {
            $passed.Add($Matches[1])
        } elseif ($line -match '^(FAIL|ERROR)\s+([^\s:]+)') {
            $failed.Add($Matches[2])
        } elseif ($line -match '^test (\S+) \.\.\. (ok|FAILED)') {
            if ($Matches[2] -eq 'ok') { $passed.Add($Matches[1]) } else { $failed.Add($Matches[1]) }
        } elseif ($line -match '^part([12]):\s+(\S+)') {
            $answers[$Matches[1]] = $Matches[2]
        }
    }
    return @{ passed = @($passed); failed = @($failed); answers = $answers }
}

function Add-CallEvent([string]$Log, [string]$Lang, [string]$Cmd, [string]$File, [int]$Exit, [bool]$Release,
    [double]$Ms, $Results) {
    Add-LogEvent $Log ([ordered]@{
            kind = 'call'; lang = $Lang; cmd = $Cmd; day = (Get-DayOfPath $File); file = $File; exit = $Exit
            release = $Release; ms = [math]::Round($Ms); passed = @($Results.passed); failed = @($Results.failed)
            answers = $Results.answers
        })
}

# Runs a program with stderr merged into stdout by cmd, so both keep the order they were written in
# (`locus run` prints each answer's time on stderr, on the answer's line), and returns the lines it
# printed after showing them. $LASTEXITCODE is the program's exit code.
function Invoke-Merged([string]$Exe, $Arguments) {
    $quoted = @($Exe) + @($Arguments) | ForEach-Object { '"' + "$_" + '"' }
    $lines = New-Object System.Collections.Generic.List[string]
    & cmd /s /c ('"' + ($quoted -join ' ') + ' 2>&1"') | ForEach-Object { $lines.Add("$_"); Write-Host "$_" }
    return , $lines.ToArray()
}

# Where scripts\fetch-input.ps1 saves a day's input; the Python and Rust wrappers read it from there.
function Get-InputPath([int]$Day) {
    $dd = 'day{0:D2}' -f $Day
    return Join-Path $PSScriptRoot "..\locus\$dd\${dd}_input.txt"
}
