# Script: update-iw4x.ps1
# Downloads IW4x rawfiles and client DLL, generates hashes, and updates the manifest

$ErrorActionPreference = "Stop"

# Define paths relative to script location
$scriptDir = $PSScriptRoot
$rootDir = Split-Path -Parent $scriptDir
$iw4xDir = Join-Path $rootDir "updater\iw4x"
$updaterDir = Join-Path $rootDir "updater"
$hasherExe = Join-Path $scriptDir "update-hasher.exe"

# Authenticated in CI, where shared runner IPs hit the anonymous API rate limit
$ghHeaders = @{ "User-Agent" = "PowerShell" }
if ($env:GITHUB_TOKEN) { $ghHeaders["Authorization"] = "Bearer $env:GITHUB_TOKEN" }

# The client moves the old layout at each start, so files go where IW4x's own launcher installs them
function Get-Iw4xInstallPath {
    param([string]$Name)
    $path = $Name -replace '\\', '/'
    if ($path -ieq "iw4x (x86).exe") { return "iw4x.exe" }
    if ($path -clike "codo/*") { $path = "zone/" + $path.Substring(5) }
    if ($path -clike "zone/*") {
        if ($path -clike "zone/iw4x/x86/*" -or $path -clike "zone/iw4x/x64/*") { return $path }
        return "zone/iw4x/x86/" + $path.Substring(5)
    }
    if ($path -clike "iw4x/*") { return "main/iw4x/x86/" + $path.Substring(5) }
    if (-not $path.Contains("/")) {
        if ($path -ilike "*.iwd") { return "main/iw4x/x86/$path" }
        if ($path -ilike "*.ff") { return "zone/iw4x/x86/dlc/$path" }
    }
    $path
}

function Remove-Iw4xOldLayout {
    param([string]$Dir)
    $root = [System.IO.Path]::GetFullPath($Dir).TrimEnd('\', '/') + [System.IO.Path]::DirectorySeparatorChar
    $targets = @(Join-Path $Dir "iw4x")
    $zoneDir = Join-Path $Dir "zone"
    if (Test-Path -LiteralPath $zoneDir) {
        $targets += Get-ChildItem -LiteralPath $zoneDir -Force | Where-Object { $_.Name -ne "iw4x" } | ForEach-Object { $_.FullName }
    }
    foreach ($target in $targets) {
        $full = [System.IO.Path]::GetFullPath($target)
        if (-not $full.StartsWith($root, [System.StringComparison]::OrdinalIgnoreCase)) {
            throw "Refusing to remove $full, which is outside $root"
        }
        if (Test-Path -LiteralPath $full) {
            Write-Host "Removing old layout: $($full.Substring($root.Length))"
            Remove-Item -LiteralPath $full -Recurse -Force
        }
    }
}

# 1. Download release.zip from iw4x-rawfiles
Write-Host "Downloading iw4x rawfiles..."
$rawfilesApi = "https://api.github.com/repos/iw4x/iw4x-rawfiles/releases/latest"
$rawfilesRelease = Invoke-RestMethod -Uri $rawfilesApi -Headers $ghHeaders
$rawfilesAsset = $rawfilesRelease.assets | Where-Object { $_.name -eq "release.zip" } | Select-Object -First 1

if (-not $rawfilesAsset) {
    Write-Host "ERROR: Could not find release.zip in latest iw4x-rawfiles release" -ForegroundColor Red
    if (-not $env:CI) { Read-Host }
    exit 1
}

$zipPath = Join-Path ([System.IO.Path]::GetTempPath()) "iw4x-release-temp.zip"
Invoke-WebRequest -Uri $rawfilesAsset.browser_download_url -OutFile $zipPath

# 2. Download iw4x.dll from iw4x-client
Write-Host "Downloading iw4x.dll..."
$clientApi = "https://api.github.com/repos/iw4x/iw4x-client/releases/latest"
$clientRelease = Invoke-RestMethod -Uri $clientApi -Headers $ghHeaders
$dllAsset = $clientRelease.assets | Where-Object { $_.name -eq "iw4x.dll" } | Select-Object -First 1

if (-not $dllAsset) {
    Write-Host "ERROR: Could not find iw4x.dll in latest iw4x-client release" -ForegroundColor Red
    Remove-Item $zipPath -Force -ErrorAction SilentlyContinue
    if (-not $env:CI) { Read-Host }
    exit 1
}

Invoke-WebRequest -Uri $dllAsset.browser_download_url -OutFile (Join-Path $iw4xDir "iw4x.dll")

# 3. Extract release.zip into iw4x directory
Write-Host "Extracting rawfiles..."
$extractPath = Join-Path ([System.IO.Path]::GetTempPath()) "iw4x-release-temp"
if (Test-Path $extractPath) {
    Remove-Item $extractPath -Recurse -Force
}
Expand-Archive -Path $zipPath -DestinationPath $extractPath -Force

# Files left at the old paths would stay in the manifest
Remove-Iw4xOldLayout $iw4xDir

# Copy all extracted files into iw4x directory
Get-ChildItem -Path $extractPath -Recurse -File | ForEach-Object {
    $relativePath = $_.FullName.Substring($extractPath.Length + 1)
    $destPath = Join-Path $iw4xDir (Get-Iw4xInstallPath $relativePath)
    $destDir = Split-Path -Parent $destPath
    if (-not (Test-Path $destDir)) {
        New-Item -ItemType Directory -Path $destDir -Force | Out-Null
    }
    Copy-Item -Path $_.FullName -Destination $destPath -Force
}

# The x64 client imports bink2w64.dll, which only IW4x (mm)'s releases ship
$rawfilesHaveBink = Test-Path -LiteralPath (Join-Path $extractPath "bink2w64.dll")

# Cleanup temp files
Remove-Item $zipPath -Force
Remove-Item $extractPath -Recurse -Force

if (-not $rawfilesHaveBink) {
    Write-Host "Downloading bink2w64.dll from IW4x (mm)..."
    $mmReleases = Invoke-RestMethod -Uri "https://api.github.com/repos/iw4x-x64/Releases/releases?per_page=10" -Headers $ghHeaders
    $mmAsset = $mmReleases | Where-Object { -not $_.draft } | ForEach-Object { $_.assets } |
        Where-Object { $_.name -like "libiw4x-*.zip" } | Select-Object -First 1
    if (-not $mmAsset) {
        Write-Host "ERROR: Could not find a libiw4x zip in the iw4x-x64/Releases releases" -ForegroundColor Red
        if (-not $env:CI) { Read-Host }
        throw "No libiw4x zip"
    }
    $mmZipPath = Join-Path ([System.IO.Path]::GetTempPath()) "iw4x-mm-temp.zip"
    Invoke-WebRequest -Uri $mmAsset.browser_download_url -OutFile $mmZipPath
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $mmZip = [System.IO.Compression.ZipFile]::OpenRead($mmZipPath)
    try {
        $binkEntry = $mmZip.Entries | Where-Object { $_.Name -ieq "bink2w64.dll" } | Select-Object -First 1
        if (-not $binkEntry) {
            Write-Host "ERROR: $($mmAsset.name) has no bink2w64.dll" -ForegroundColor Red
            if (-not $env:CI) { Read-Host }
            throw "No bink2w64.dll in $($mmAsset.name)"
        }
        [System.IO.Compression.ZipFileExtensions]::ExtractToFile($binkEntry, (Join-Path $iw4xDir "bink2w64.dll"), $true)
    }
    finally {
        $mmZip.Dispose()
        Remove-Item $mmZipPath -Force
    }
}

# 4. Download alterware-launcher.exe from its latest release (same source as alt-launchers)
Write-Host "Downloading alterware-launcher.exe..."
$alterwareUrl = "https://github.com/alterware/alterware-launcher/releases/latest/download/alterware-launcher.exe"
Invoke-WebRequest -Uri $alterwareUrl -OutFile (Join-Path $iw4xDir "alterware-launcher.exe")

# 5. Copy hasher to iw4x directory
Write-Host "Copying update-hasher.exe..."
$hasherDest = Join-Path $iw4xDir "update-hasher.exe"
Copy-Item $hasherExe -Destination $hasherDest

# 6. Run hasher in iw4x directory
Write-Host "Running update-hasher.exe..."
Push-Location $iw4xDir
& ".\update-hasher.exe"
Pop-Location

# 7. Move hashed.json to updater/iw4x.json
Write-Host "Moving hashed.json to iw4x.json..."
$hashedJson = Join-Path $iw4xDir "hashed.json"
$destJson = Join-Path $updaterDir "iw4x.json"
Move-Item $hashedJson -Destination $destJson -Force

# 8. Cleanup - remove hasher from iw4x directory
Write-Host "Cleaning up..."
Remove-Item $hasherDest

# 9. A path the client moves at start would be downloaded again at every Play
$oldPaths = foreach ($row in (Get-Content -Raw $destJson | ConvertFrom-Json)) {
    if ($row -isnot [array]) { continue }
    $name = $row[0] -replace '\\', '/'
    if ($name -like "iw4x/*" -or $name -like "codo/*" -or ($name -like "zone/*" -and $name -notlike "zone/iw4x/*")) { $name }
}
if ($oldPaths) {
    Write-Host "ERROR: iw4x.json lists paths the client moves at start: $($oldPaths -join ', ')" -ForegroundColor Red
    if (-not $env:CI) { Read-Host }
    throw "iw4x.json lists old-layout paths"
}

Write-Host "Done!"
if (-not $env:CI) { Read-Host }
