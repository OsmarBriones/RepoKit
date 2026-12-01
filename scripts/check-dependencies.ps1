<#
.SYNOPSIS
    Checks that every dependency in a mod's manifest.json is published on Thunderstore.

.DESCRIPTION
    Reads the "dependencies" list (Namespace-Name-X.Y.Z) and asks Thunderstore about each entry. One line is written per
    dependency, starting with its verdict:

      OK          the version is published and is the latest one
      WARN        the version is published but a newer one exists, or the package is deprecated
      MISSING     the reference is malformed, or the package or that version is not published
      UNVERIFIED  Thunderstore could not be reached or answered with an unexpected error

    Exit codes: 0 all published (warnings included), 3 at least one MISSING, 2 nothing missing but something UNVERIFIED.
    A mod whose dependency is missing cannot be installed, so publish-mod stops on exit code 3: publish the dependency
    first.

.PARAMETER Path
    Mod repository root (the folder with manifest.json). Defaults to the current directory.

.PARAMETER BaseUrl
    Thunderstore address.
#>

[CmdletBinding()]
param(
    [string]$Path = ".",
    [string]$BaseUrl = "https://thunderstore.io"
)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$manifestPath = Join-Path (Resolve-Path $Path).Path "manifest.json"
if (-not (Test-Path $manifestPath)) {
    Write-Output "MISSING    manifest.json was not found in $Path"
    exit 3
}

# Returns @{ Status = 'found' | 'notfound' | 'error'; Body; Message }
function Get-ThunderstoreResource([string]$Resource) {
    try {
        $body = Invoke-RestMethod -Uri "$BaseUrl/api/experimental/package/$Resource/" -UserAgent "repokit-dependency-check" -TimeoutSec 30
        return @{ Status = 'found'; Body = $body }
    } catch {
        $code = 0
        if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode }
        if ($code -eq 404) { return @{ Status = 'notfound' } }
        return @{ Status = 'error'; Message = $_.Exception.Message }
    }
}

$manifest = Get-Content $manifestPath -Raw | ConvertFrom-Json
$missing = 0
$unverified = 0

foreach ($dependency in @($manifest.dependencies | Where-Object { $_ })) {
    if ($dependency -notmatch '^([^-\s]+)-([^-\s]+)-(\d+\.\d+\.\d+)$') {
        Write-Output "MISSING    $dependency : not a Namespace-Name-X.Y.Z reference"
        $missing++
        continue
    }

    $namespace = $Matches[1]
    $name = $Matches[2]
    $wanted = $Matches[3]

    $package = Get-ThunderstoreResource "$namespace/$name"
    if ($package.Status -eq 'notfound') {
        Write-Output "MISSING    $dependency : the package $namespace/$name is not published on Thunderstore"
        $missing++
        continue
    }

    $version = if ($package.Status -eq 'found') { Get-ThunderstoreResource "$namespace/$name/$wanted" } else { $package }
    if ($version.Status -eq 'notfound') {
        Write-Output "MISSING    $dependency : version $wanted is not published (latest: $($package.Body.latest.version_number))"
        $missing++
        continue
    }

    if ($version.Status -eq 'error') {
        Write-Output "UNVERIFIED $dependency : $($version.Message)"
        $unverified++
        continue
    }

    $latest = $package.Body.latest.version_number
    if ($package.Body.is_deprecated) {
        Write-Output "WARN       $dependency : the package is deprecated"
    } elseif ($latest -and ([version]$latest -gt [version]$wanted)) {
        Write-Output "WARN       $dependency : a newer version exists ($latest)"
    } else {
        Write-Output "OK         $dependency"
    }
}

if ($missing -gt 0) { exit 3 }
if ($unverified -gt 0) { exit 2 }
exit 0
