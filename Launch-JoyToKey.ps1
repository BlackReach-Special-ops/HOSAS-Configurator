$ErrorActionPreference='Stop'
try {
  $s=Get-Content (Join-Path $env:LOCALAPPDATA 'BlackReach-HOSAS\install.json') -Raw | ConvertFrom-Json
  if (!$s.joyToKey -or !(Test-Path -LiteralPath $s.joyToKey) -or !(Test-Path -LiteralPath $s.cfg)) {throw 'Run Setup again and select a valid JoyToKey executable.'}
  Start-Process -FilePath $s.joyToKey -ArgumentList ('"'+$s.cfg+'"')
} catch {Write-Host $_.Exception.Message; exit 1}
