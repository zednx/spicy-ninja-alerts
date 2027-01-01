<#
  Publishes a release: pulls, checks everything is ready, then tags and pushes the tag (the
  workflows then build the GitHub release and upload to CurseForge).

    .\scripts\release.ps1 minor           release the next minor version
    .\scripts\release.ps1 patch -DryRun   check only, tag nothing

  The bump (major, minor or patch) is counted from the latest tag. The addon must already be at
  that version, with its CHANGELOG.md section written (Claude does that in the commits), so the
  script never tags something that isn't ready.

    .\scripts\release.ps1 first         the very first release: tags the version in the .toc
                                        (any bump does the same while there are no releases yet)
#>
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [ValidateSet('first', 'major', 'minor', 'patch')]
    [string]$Bump,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)

function Fail($message) {
    Write-Host $message -ForegroundColor Red
    exit 1
}
function Invoke-Git {
    # (git writes progress to stderr; Windows PowerShell 5.1 would treat that as an error)
    $ErrorActionPreference = 'Continue'
    $out = & git @args 2>&1 | ForEach-Object { "$_" }
    if ($LASTEXITCODE -ne 0) { Fail ("git " + ($args -join ' ') + " failed:`n" + ($out | Out-String)) }
    return $out
}

# 1. Up to date, nothing left uncommitted
Write-Host "Pulling..."
Invoke-Git pull --ff-only | Out-Null
Invoke-Git fetch --tags --quiet | Out-Null
if (Invoke-Git status --porcelain) { Fail "You have uncommitted changes. Commit or stash them first." }

# 2. The next version, from the latest tag
$tags = @(Invoke-Git tag -l 'v*' | Where-Object { $_ -match '^v\d+\.\d+\.\d+$' })
$tocVersion = (Select-String -Path 'SpicyNinjaAlerts/SpicyNinjaAlerts.toc' -Pattern '^## Version:\s*(.+)$').Matches[0].Groups[1].Value.Trim()
if ($Bump -eq 'first') {
    if ($tags.Count -gt 0) { Fail "There are releases already. Use major, minor or patch." }
    $latest = 'nothing'; $v = [version]'0.0.0'; $next = $tocVersion
} elseif ($tags.Count -eq 0) {
    # No releases yet: the first one is the version in the .toc, whichever bump was asked for
    Write-Host "No releases yet, so this is the first one: v$tocVersion."
    $Bump = 'first'; $latest = 'nothing'; $v = [version]'0.0.0'; $next = $tocVersion
} else {
    $latest = $tags | Sort-Object { [version]$_.Substring(1) } | Select-Object -Last 1
    $v = [version]$latest.Substring(1)
}
if ($Bump -ne 'first') { switch ($Bump) {
    'major' { $next = "{0}.0.0" -f ($v.Major + 1) }
    'minor' { $next = "{0}.{1}.0" -f $v.Major, ($v.Minor + 1) }
    'patch' { $next = "{0}.{1}.{2}" -f $v.Major, $v.Minor, ($v.Build + 1) }
} }

# 3. The addon is at that version, with its notes
$toc = (Select-String -Path 'SpicyNinjaAlerts/SpicyNinjaAlerts.toc' -Pattern '^## Version:\s*(.+)$').Matches[0].Groups[1].Value.Trim()
$lua = (Select-String -Path 'SpicyNinjaAlerts/Core.lua' -Pattern '^ns.VERSION = "(.+)"').Matches[0].Groups[1].Value
if ($toc -ne $lua) { Fail "The .toc says $toc but Core.lua says $lua. They must match." }
if ($toc -ne $next) {
    $hint = ''
    foreach ($b in 'major', 'minor', 'patch') {
        $c = switch ($b) { 'major' { "{0}.0.0" -f ($v.Major + 1) } 'minor' { "{0}.{1}.0" -f $v.Major, ($v.Minor + 1) } 'patch' { "{0}.{1}.{2}" -f $v.Major, $v.Minor, ($v.Build + 1) } }
        if ($c -eq $toc) { $hint = " Did you mean: .\scripts\release.ps1 $b" }
    }
    Fail "A $Bump release after $latest is $next, but the addon is at $toc.$hint"
}
if (@(Invoke-Git tag -l "v$next").Count -gt 0) { Fail "v$next is already tagged." }

$changelog = Get-Content 'CHANGELOG.md' -Raw
$pattern = '(?ms)^## v' + [regex]::Escape($next) + '[ \t]*\r?\n(.*?)(?=^## |\z)'
$section = [regex]::Match($changelog, $pattern)
if (-not $section.Success -or $section.Groups[1].Value.Trim() -eq '') { Fail "CHANGELOG.md has no '## v$next' section." }
if ($section.Groups[1].Value -match 'TODO') { Fail "CHANGELOG.md's v$next section still says TODO." }
# 4. Commits on GitHub, then the tag
$ahead = (Invoke-Git rev-list --count '@{u}..HEAD' | Out-String).Trim()
if ($DryRun) {
    Write-Host "Ready: would tag v$next (after $latest)." -ForegroundColor Green
    if ($ahead -ne '0') { Write-Host "  and push $ahead local commit(s) first." }
    exit 0
}
if ($ahead -ne '0') {
    Write-Host "Pushing $ahead commit(s)..."
    Invoke-Git push | Out-Null
}
Invoke-Git tag "v$next" | Out-Null
Invoke-Git push origin "v$next" | Out-Null
Write-Host "Released v$next. The release workflow takes it from here." -ForegroundColor Green
