# Mirrors IW5-Mod (AlterWare's iw5 files) into updater/iw5-mod
& (Join-Path $PSScriptRoot "update-alterware-client.ps1") -Engine iw5 -Client iw5-mod
exit $LASTEXITCODE
