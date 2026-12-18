# Mirrors T6SP-Mod's latest release and Plutonium's bootstrapper into updater/t6 and hashes it

$ErrorActionPreference = "Stop"

$scriptDir = $PSScriptRoot
$rootDir = Split-Path -Parent $scriptDir
$t6Dir = Join-Path $rootDir "updater\t6"
$updaterDir = Join-Path $rootDir "updater"
$hasherExe = Join-Path $scriptDir "update-hasher.exe"

# Authenticated in CI, where shared runner IPs hit the anonymous API rate limit
$ghHeaders = @{ "User-Agent" = "PowerShell" }
if ($env:GITHUB_TOKEN) { $ghHeaders["Authorization"] = "Bearer $env:GITHUB_TOKEN" }

function Stop-Update {
    param([string]$Message)
    Write-Host "ERROR: $Message" -ForegroundColor Red
    if (-not $env:CI) { Read-Host }
    exit 1
}

function Save-File {
    param([string]$Url, [string]$Name, [int64]$Size = -1, [string]$Sha256)
    $dest = Join-Path $t6Dir $Name
    Write-Host "Downloading $Name..."
    try {
        Invoke-WebRequest -Uri $Url -OutFile $dest
        $actualSize = (Get-Item -LiteralPath $dest).Length
        $actualSha256 = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash
    }
    catch {
        Remove-Item -LiteralPath $dest -Force -ErrorAction SilentlyContinue
        Stop-Update ("could not download or read {0}: {1}" -f $Name, ($_.Exception.Message -replace '\s+', ' '))
    }
    if (($Size -ge 0 -and $actualSize -ne $Size) -or ($Sha256 -and $actualSha256 -ne $Sha256)) {
        Remove-Item -LiteralPath $dest -Force -ErrorAction SilentlyContinue
        Stop-Update ("{0} does not match its release asset (expected {1} bytes, SHA-256 {2}; got {3} bytes, {4})" -f $Name, $Size, $Sha256, $actualSize, $actualSha256)
    }
}

New-Item -ItemType Directory -Path $t6Dir -Force | Out-Null

# 1. Only the dll and exe from the release; the other assets are not shipped
Write-Host "Fetching T6SP-Mod-Release latest release..."
$release = Invoke-RestMethod -Uri "https://api.github.com/repos/Rattpak/T6SP-Mod-Release/releases/latest" -Headers $ghHeaders
Write-Host "Latest release: $($release.tag_name)"
foreach ($name in @("t6sp-mod.dll", "T6SP-Mod.exe")) {
    $asset = @($release.assets | Where-Object { $_.name -ceq $name })[0]
    if (-not $asset) { Stop-Update "$name is not an asset of T6SP-Mod-Release $($release.tag_name)" }
    $sha256 = if ("$($asset.digest)" -like "sha256:*") { $asset.digest.Substring(7) }
    Save-File -Url $asset.browser_download_url -Name $name -Size $asset.size -Sha256 $sha256
}

# 2. The same bootstrapper alt-launchers ships
Save-File -Url "https://cdn.plutonium.pw/updater/plutonium.exe" -Name "plutonium.exe"

# 3. Hash, and keep the manifest only if it lists exactly these three files as they are on disk
Write-Host "Running update-hasher.exe..."
$hasherDest = Join-Path $t6Dir "update-hasher.exe"
$hashedJson = Join-Path $t6Dir "hashed.json"
Copy-Item $hasherExe -Destination $hasherDest
Push-Location $t6Dir
& ".\update-hasher.exe"
$hasherExit = $LASTEXITCODE
Pop-Location
Remove-Item -LiteralPath $hasherDest

$problems = @()
if ($hasherExit) { $problems += "update-hasher.exe exited with $hasherExit" }
$rows = @()
if (Test-Path -LiteralPath $hashedJson) { $rows = @(Get-Content -Raw -LiteralPath $hashedJson | ConvertFrom-Json | Where-Object { $_ -is [array] }) }
$listed = @($rows | ForEach-Object { "$($_[0])" })
if (Compare-Object $listed @("plutonium.exe", "t6sp-mod.dll", "T6SP-Mod.exe") -CaseSensitive) { $problems += "the manifest lists [$($listed -join ', ')]" }
foreach ($row in $rows) {
    $file = Get-Item -LiteralPath (Join-Path $t6Dir $row[0])
    if ([int64]$row[1] -ne $file.Length -or "$($row[2])" -ne (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA1).Hash) {
        $problems += "$($row[0]) was hashed as $($row[1]) bytes, SHA-1 $($row[2])"
    }
}
if ($problems) {
    Remove-Item -LiteralPath $hashedJson -Force -ErrorAction SilentlyContinue
    Stop-Update ("updater/t6.json was not written: " + ($problems -join "; "))
}

Move-Item -LiteralPath $hashedJson -Destination (Join-Path $updaterDir "t6.json") -Force

Write-Host "Done!"
if (-not $env:CI) { Read-Host }
