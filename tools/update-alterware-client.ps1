# Mirrors one engine's folder of AlterWare's files.json into updater/<client> and hashes it
param(
    [Parameter(Mandatory)][string]$Engine,
    [Parameter(Mandatory)][string]$Client
)

$ErrorActionPreference = "Stop"

$scriptDir = $PSScriptRoot
$rootDir = Split-Path -Parent $scriptDir
$updaterDir = Join-Path $rootDir "updater"
$clientDir = Join-Path $updaterDir $Client
$hasherExe = Join-Path $scriptDir "update-hasher.exe"
$cdn = "https://cdn.alterware.ovh"

function Stop-Update {
    param([string]$Message)
    Write-Host "ERROR: $Message" -ForegroundColor Red
    if (-not $env:CI) { Read-Host }
    exit 1
}

function Get-CacheBuster { [guid]::NewGuid().ToString("N") }

function Test-Download {
    param([string]$Path, [int64]$Size, [string]$Sha1)
    (Get-Item -LiteralPath $Path).Length -eq $Size -and (Get-FileHash -LiteralPath $Path -Algorithm SHA1).Hash -eq $Sha1
}

# 1. Select the engine's rows; Cloudflare caches files.json for hours, so read the origin's copy
Write-Host "Fetching files.json..."
$manifest = Invoke-RestMethod -Uri "$cdn/files.json?$(Get-CacheBuster)"
$prefix = "$Engine/"
$rows = @($manifest | Where-Object { "$($_.name)".StartsWith($prefix, [System.StringComparison]::Ordinal) })
if (-not $rows) { Stop-Update "files.json lists no $prefix files" }
Write-Host "files.json lists $($rows.Count) $prefix file(s)."

$expected = [System.Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::Ordinal)
foreach ($row in $rows) {
    $relPath = $row.name.Substring($prefix.Length)
    $badSegments = @($relPath -split '/' | Where-Object { $_ -in '', '.', '..' })
    if ($relPath.Contains('\') -or $relPath.Contains(':') -or $badSegments.Count) {
        Stop-Update "files.json has an unsafe path: $($row.name)"
    }
    $expected[$relPath] = @{ Name = $row.name; Size = [int64]$row.size; Sha1 = "$($row.hash)".ToUpperInvariant() }
}

# 2. The whole folder is upstream-owned; pruning first also clears a file whose name only changed case
New-Item -ItemType Directory -Path $clientDir -Force | Out-Null
Get-ChildItem -LiteralPath $clientDir -File -Recurse -Force | ForEach-Object {
    $relPath = $_.FullName.Substring($clientDir.Length + 1) -replace '\\', '/'
    if (-not $expected.ContainsKey($relPath)) {
        Write-Host "Pruning $relPath (not in files.json)..."
        Remove-Item -LiteralPath $_.FullName -Force
    }
}
Get-ChildItem -LiteralPath $clientDir -Directory -Recurse -Force | Sort-Object { $_.FullName.Length } -Descending | ForEach-Object {
    if (-not (Get-ChildItem -LiteralPath $_.FullName -Force)) { Remove-Item -LiteralPath $_.FullName -Force }
}

# 3. Download and verify each file, retrying once past the CDN cache as AlterWare's launcher does
$i = 0
foreach ($relPath in $expected.Keys) {
    $i++
    $want = $expected[$relPath]
    $destPath = Join-Path $clientDir ($relPath -replace '/', '\')
    New-Item -ItemType Directory -Path (Split-Path -Parent $destPath) -Force | Out-Null
    $url = "$cdn/" + (($want.Name -split '/' | ForEach-Object { [uri]::EscapeDataString($_) }) -join '/')

    Write-Host ("[{0}/{1}] {2}" -f $i, $expected.Count, $relPath)
    $ok = $false
    try {
        Invoke-WebRequest -Uri $url -OutFile $destPath
        $ok = Test-Download $destPath $want.Size $want.Sha1
        if (-not $ok) {
            Write-Host "  Size or SHA-1 differs from files.json, downloading again past the cache..."
            Invoke-WebRequest -Uri "${url}?$(Get-CacheBuster)" -OutFile $destPath
            $ok = Test-Download $destPath $want.Size $want.Sha1
        }
    }
    catch {
        Remove-Item -LiteralPath $destPath -Force -ErrorAction SilentlyContinue
        Stop-Update ("could not download or read {0}: {1}" -f $relPath, ($_.Exception.Message -replace '\s+', ' '))
    }
    if (-not $ok) {
        Remove-Item -LiteralPath $destPath -Force -ErrorAction SilentlyContinue
        Stop-Update ("{0} does not match files.json (expected {1} bytes, SHA-1 {2})" -f $relPath, $want.Size, $want.Sha1)
    }
}

# 4. Hash, and keep the manifest only if it lists exactly the verified files
Write-Host "Running update-hasher.exe..."
$hasherDest = Join-Path $clientDir "update-hasher.exe"
$hashedJson = Join-Path $clientDir "hashed.json"
Copy-Item $hasherExe -Destination $hasherDest
Push-Location $clientDir
& ".\update-hasher.exe"
$hasherExit = $LASTEXITCODE
Pop-Location
Remove-Item -LiteralPath $hasherDest

$problems = @()
if ($hasherExit) { $problems += "update-hasher.exe exited with $hasherExit" }
$listed = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
if (Test-Path -LiteralPath $hashedJson) {
    foreach ($row in (Get-Content -Raw -LiteralPath $hashedJson | ConvertFrom-Json)) {
        if ($row -isnot [array]) { continue }
        $path = "$($row[0])"
        [void]$listed.Add($path)
        $want = if ($expected.ContainsKey($path)) { $expected[$path] }
        if (-not $want) { $problems += "$path is not in files.json" }
        elseif ([int64]$row[1] -ne $want.Size -or "$($row[2])" -ne $want.Sha1) { $problems += "$path was hashed as $($row[1]) bytes, SHA-1 $($row[2])" }
    }
}
else {
    $problems += "update-hasher.exe wrote no hashed.json"
}
$problems += @($expected.Keys | Where-Object { -not $listed.Contains($_) } | ForEach-Object { "$_ is missing from the manifest" })
if ($problems) {
    Remove-Item -LiteralPath $hashedJson -Force -ErrorAction SilentlyContinue
    Stop-Update ("updater/$Client.json was not written: " + ($problems -join "; "))
}

Move-Item -LiteralPath $hashedJson -Destination (Join-Path $updaterDir "$Client.json") -Force

Write-Host "Done!"
if (-not $env:CI) { Read-Host }
exit 0
