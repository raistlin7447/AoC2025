# Runs the Locus toolchain: $env:LOCUS if set, otherwise the Go build in the sibling locus repo.
#   .\scripts\locus.ps1 start 6                 # first thing in a day's session (start 6 2 for part 2)
#   .\scripts\locus.ps1 test locus\day01\day01.loc
#   .\scripts\locus.ps1 run locus\day01\day01.loc --part 2
#   $env:LOCUS = '..\locus\bin\rust\locus.exe'   # switch implementations
# Every diagnostic, failing test and runtime error is appended to .locus-log.jsonl (LOCUS_LOG, see
# ..\locus\spec\CLI.md); .\scripts\drafts.ps1 summarizes it into DRAFTS.md. This script adds a `start`
# event per part and a `call` event per command, with the tests that passed and the answers printed
# (scripts\toolchain-log.ps1), which scripts\baseline.ps1 turns into times to the first correct answers.
. (Join-Path $PSScriptRoot 'toolchain-log.ps1')
$log = Join-Path $PSScriptRoot '..\.locus-log.jsonl'
if ($args.Count -ge 1 -and $args[0] -eq 'start') {
    Write-StartEvent $log 'locus' ($args | Select-Object -Skip 1)
    exit 0
}
$exe = if ($env:LOCUS) { $env:LOCUS } else { Join-Path $PSScriptRoot '..\..\locus\bin\go\locus.exe' }
if (-not (Test-Path $exe)) {
    Write-Error "No locus binary at $exe. Build it with ..\locus\scripts\build.ps1 or set `$env:LOCUS."
    exit 2
}
$cmd = if ($args.Count -ge 1) { "$($args[0])" } else { '' }
$saved = $env:LOCUS_LOG
$env:LOCUS_LOG = $log
$sw = [Diagnostics.Stopwatch]::StartNew()
try {
    if ('run', 'test', 'check' -contains $cmd) {
        $out = Invoke-Merged $exe $args
        $code = $LASTEXITCODE
    } else {
        & $exe @args
        $code = $LASTEXITCODE
    }
} finally {
    $env:LOCUS_LOG = $saved
}
$sw.Stop()
if ('run', 'test', 'check' -contains $cmd) {
    $file = @($args | Where-Object { "$_" -like '*.loc' } | Select-Object -First 1)
    Add-CallEvent $log 'locus' $cmd "$($file)" $code ($args -contains '--release') $sw.Elapsed.TotalMilliseconds `
        (Read-ToolOutput $out)
}
exit $code
