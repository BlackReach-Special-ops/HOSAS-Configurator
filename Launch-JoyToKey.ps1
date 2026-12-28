$ErrorActionPreference='Stop'
try {
 $s=Get-Content -LiteralPath (Join-Path $env:LOCALAPPDATA 'BlackReach-HOSAS\v0.5\install.json') -Raw | ConvertFrom-Json
 if (!(Test-Path -LiteralPath $s.joyToKey -PathType Leaf) -or !(Test-Path -LiteralPath $s.cfg -PathType Leaf)) {throw 'Run Setup again; JoyToKey or profile is missing.'}
 if ((Get-FileHash -LiteralPath $s.cfg -Algorithm SHA256).Hash -ne $s.cfgHash) {throw 'JoyToKey profile differs from the validated copy. Run Setup again; previous profiles are unchanged.'}
 Start-Process -FilePath $s.joyToKey -ArgumentList ('"'+$s.cfg+'"')
 Write-Host 'Check the active profile name and physical joystick order in JoyToKey.'
} catch {Write-Host $_.Exception.Message -ForegroundColor Red; exit 1}
