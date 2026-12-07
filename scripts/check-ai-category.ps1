<#
.SYNOPSIS
    Checks that every package the team has on Thunderstore carries the AI Generated category and is publicly listed.

.DESCRIPTION
    Thunderstore rejects these mods when the AI Generated category is missing, so this check covers every package of the
    team in the community (charms and any other mod), not only the one being released. One line is written per package:

      OK          it has the ai-generated category and it is publicly listed
      NO-AI       the ai-generated category is missing: add it in Manage Package
      HIDDEN      it is not in the public listing: rejected or waiting for review (the page shows the reason)
      UNVERIFIED  Thunderstore could not be reached or answered with an unexpected error

    Exit codes: 0 everything OK, 4 at least one NO-AI or HIDDEN, 2 Thunderstore could not be read.

.PARAMETER Owner
    Thunderstore team (namespace).

.PARAMETER Community
    Thunderstore community identifier.

.PARAMETER BaseUrl
    Thunderstore address.
#>

[CmdletBinding()]
param(
    [string]$Owner = "OsmarBriones",
    [string]$Community = "repo",
    [string]$BaseUrl = "https://thunderstore.io"
)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

function Get-Text([string]$Url) {
    $response = Invoke-WebRequest -Uri $Url -UseBasicParsing -UserAgent "repokit-ai-category-check" -TimeoutSec 120
    $stream = $response.RawContentStream
    $stream.Position = 0
    return (New-Object System.IO.StreamReader($stream, [System.Text.Encoding]::UTF8)).ReadToEnd()
}

# Every package of the team, rejected ones included, with its categories.
try {
    $packages = [System.Collections.Generic.List[object]]::new()
    $url = "$BaseUrl/api/cyberstorm/listing/$Community/$Owner/"
    while ($url) {
        $page = Get-Text $url | ConvertFrom-Json
        foreach ($item in $page.results) { $packages.Add($item) }
        $url = $page.next
    }
} catch {
    Write-Output "UNVERIFIED the package list of $Owner could not be read: $($_.Exception.Message)"
    exit 2
}

# The public community listing leaves out rejected packages and those waiting for review.
try {
    $listing = Get-Text "$BaseUrl/c/$Community/api/v1/package/"
    $listed = @{}
    foreach ($match in [regex]::Matches($listing, '"full_name":\s*"' + [regex]::Escape($Owner) + '-([^"]+)"')) {
        $listed[$match.Groups[1].Value] = $true
    }
} catch {
    Write-Output "UNVERIFIED the public listing of $Community could not be read: $($_.Exception.Message)"
    exit 2
}

$problems = 0
foreach ($package in $packages | Sort-Object name) {
    $slugs = @($package.categories | ForEach-Object { $_.slug })
    $hasAi = $slugs -contains "ai-generated"
    $isListed = $listed.ContainsKey($package.name)
    if (-not $hasAi) {
        Write-Output "NO-AI      $Owner-$($package.name) : add the AI Generated category in Manage Package ($BaseUrl/c/$Community/p/$Owner/$($package.name)/)"
        $problems++
    }
    if (-not $isListed) {
        Write-Output "HIDDEN     $Owner-$($package.name) : not in the public listing (rejected or waiting for review); see $BaseUrl/c/$Community/p/$Owner/$($package.name)/"
        $problems++
    }
    if ($hasAi -and $isListed) {
        Write-Output "OK         $Owner-$($package.name)"
    }
}

if ($problems -gt 0) { exit 4 }
exit 0
