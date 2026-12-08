# Downloads your Advent of Code input for a day into locus/dayNN/dayNN_input.txt.
#   .\scripts\fetch-input.ps1 6
#
# The session cookie comes from Windows Credential Manager, as the generic credential
# "adventofcode-session". Save it once in your own terminal (cmdkey prompts for the value, so it stays
# out of your shell history; paste the `session` cookie from your browser's adventofcode.com cookies):
#   cmdkey /generic:adventofcode-session /user:aoc /pass
# Replace it the same way when it expires, or remove it with `cmdkey /delete:adventofcode-session`.
# $env:AOC_SESSION still works when no credential is saved.
#
# With -Puzzle it saves the puzzle text instead, as Markdown in puzzles/dayNN.md (gitignored: AoC asks
# that puzzle text is not republished), with every part the page shows: part 2 appears once part 1's
# answer is accepted, so run it again then. -Part 1 keeps only part 1.
#   .\scripts\fetch-input.ps1 6 -Puzzle
#
# This script never prints the cookie or a response body, so Claude may run it. AoC asks automated
# tools to identify themselves; set $env:AOC_USER_AGENT to something with your contact details.
param(
    [Parameter(Mandatory = $true)][int]$Day,
    [int]$Year = 2025,
    [switch]$Puzzle,
    [int]$Part = 0
)

$target = 'adventofcode-session'

# Reads a generic credential's secret from Credential Manager, or returns $null when there is none.
function Get-StoredSecret([string]$Name) {
    if (-not ('AocCred' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class AocCred {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct CREDENTIAL {
        public int Flags; public int Type; public string TargetName; public string Comment;
        public long LastWritten; public int CredentialBlobSize; public IntPtr CredentialBlob;
        public int Persist; public int AttributeCount; public IntPtr Attributes;
        public string TargetAlias; public string UserName;
    }
    [DllImport("advapi32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern bool CredRead(string target, int type, int flags, out IntPtr cred);
    [DllImport("advapi32.dll")]
    static extern void CredFree(IntPtr cred);
    public static string Read(string target) {
        IntPtr p;
        if (!CredRead(target, 1 /* CRED_TYPE_GENERIC */, 0, out p)) return null;
        try {
            var c = (CREDENTIAL)Marshal.PtrToStructure(p, typeof(CREDENTIAL));
            if (c.CredentialBlobSize == 0) return null;
            return Marshal.PtrToStringUni(c.CredentialBlob, c.CredentialBlobSize / 2);
        } finally { CredFree(p); }
    }
}
'@
    }
    return [AocCred]::Read($Name)
}

# Turns one <article class="day-desc"> of a puzzle page into Markdown.
function ConvertTo-PuzzleMarkdown([string]$Html) {
    $s = $Html
    # Code blocks first, keeping their lines; inline markup inside them is dropped.
    $s = [regex]::Replace($s, '(?s)<pre><code>(.*?)</code></pre>', {
            param($m)
            $code = [regex]::Replace($m.Groups[1].Value, '<[^>]+>', '')
            $fence = '```'
            "`n$fence`n" + $code.TrimEnd("`n") + "`n$fence`n"
        })
    $s = [regex]::Replace($s, '(?s)<h2[^>]*>(.*?)</h2>', { param($m) "`n## " + $m.Groups[1].Value.Trim('- ') + "`n" })
    $s = [regex]::Replace($s, '(?s)<code><em>(.*?)</em></code>', '**`$1`**')
    $s = [regex]::Replace($s, '(?s)<em[^>]*>(.*?)</em>', '**$1**')
    $s = [regex]::Replace($s, '(?s)<code>(.*?)</code>', '`$1`')
    $s = [regex]::Replace($s, '(?s)<a [^>]*href="([^"]*)"[^>]*>(.*?)</a>', '[$2]($1)')
    $s = [regex]::Replace($s, '(?s)<li>(.*?)</li>', "- `$1`n")
    $s = [regex]::Replace($s, '</?(ul|ol)>', "`n")
    $s = [regex]::Replace($s, '(?s)<p>(.*?)</p>', "`n`$1`n")
    $s = [regex]::Replace($s, '<[^>]+>', '')
    $s = [Net.WebUtility]::HtmlDecode($s)
    return ([regex]::Replace($s, "`n{3,}", "`n`n")).Trim()
}

$dd = 'day{0:D2}' -f $Day
if ($Puzzle) {
    $dir = Join-Path $PSScriptRoot '..\puzzles'
    $out = Join-Path $dir "$dd.md"
    $url = "https://adventofcode.com/$Year/day/$Day"
} else {
    $dir = Join-Path $PSScriptRoot "..\locus\$dd"
    $out = Join-Path $dir "$($dd)_input.txt"
    $url = "https://adventofcode.com/$Year/day/$Day/input"
    if (Test-Path $out) {
        Write-Host "$out already exists"
        exit 0
    }
}

$cookie = Get-StoredSecret $target
if (-not $cookie) { $cookie = $env:AOC_SESSION }
if (-not $cookie) {
    Write-Error ("No AoC session cookie. Save it once with: cmdkey /generic:$target /user:aoc /pass " +
        "(or set `$env:AOC_SESSION).")
    exit 1
}
$cookie = $cookie.Trim()

$agent = if ($env:AOC_USER_AGENT) { $env:AOC_USER_AGENT } else { 'locus-aoc-input-fetcher' }
$session = New-Object Microsoft.PowerShell.Commands.WebRequestSession
$session.Cookies.Add((New-Object System.Net.Cookie('session', $cookie, '/', '.adventofcode.com')))
$cookie = $null
try {
    $resp = Invoke-WebRequest -UseBasicParsing -Uri $url `
        -WebSession $session -UserAgent $agent -MaximumRedirection 0 -ErrorAction Stop
} catch {
    $status = $_.Exception.Response.StatusCode.value__
    $why = switch ($status) {
        400 { 'the session cookie was rejected; it has probably expired, so save a new one' }
        404 { 'the puzzle is not released yet' }
        500 { 'the session cookie was rejected; it has probably expired, so save a new one' }
        default { "the request failed ($($_.Exception.Message))" }
    }
    Write-Error "day $Day input: $why"
    exit 1
}
if ($Puzzle) {
    $html = [Text.Encoding]::UTF8.GetString($resp.RawContentStream.ToArray())
    $parts = @([regex]::Matches($html, '(?s)<article class="day-desc">(.*?)</article>') |
            ForEach-Object { ConvertTo-PuzzleMarkdown $_.Groups[1].Value })
    if ($parts.Count -eq 0) {
        Write-Error "day $Day puzzle: no puzzle text on the page (status $($resp.StatusCode))"
        exit 1
    }
    if ($Part -gt 0) { $parts = @($parts | Select-Object -First $Part) }
    New-Item -ItemType Directory -Force $dir | Out-Null
    $md = "# Advent of Code $Year, day $Day`n`n" + ($parts -join "`n`n") + "`n"
    [IO.File]::WriteAllText((Resolve-Path $dir).Path + "\$dd.md", $md, (New-Object Text.UTF8Encoding $false))
    Write-Host "saved $out ($($parts.Count) part$(if ($parts.Count -ne 1) { 's' }))"
    exit 0
}
if ($resp.StatusCode -ne 200 -or "$($resp.Headers['Content-Type'])" -notmatch '^text/plain') {
    Write-Error "day $Day input: unexpected response (status $($resp.StatusCode)); the cookie may have expired"
    exit 1
}
New-Item -ItemType Directory -Force $dir | Out-Null
# Keep the bytes exactly as served (no BOM, no newline translation).
[IO.File]::WriteAllText((Resolve-Path $dir).Path + "\$($dd)_input.txt", $resp.Content, (New-Object Text.UTF8Encoding $false))
$lines = @($resp.Content -split "`n" | Where-Object { $_ -ne '' }).Count
Write-Host "saved $out ($lines lines)"
exit 0
