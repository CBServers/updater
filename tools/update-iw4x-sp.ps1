# Mirrors IW4x-SP (AlterWare's iw4 files) into updater/iw4x-sp
& (Join-Path $PSScriptRoot "update-alterware-client.ps1") -Engine iw4 -Client iw4x-sp
exit $LASTEXITCODE
