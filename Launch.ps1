$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'InstallerCore.ps1')
try{
 $state=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'state.json') -Raw|ConvertFrom-Json
 if(!$state.completed){throw 'Setup has not completed.'}
 if(Get-Process JoyToKey -ErrorAction SilentlyContinue){throw 'Exit JoyToKey before running the Gremlin edition.'}
 if(Get-Process joystick_gremlin -ErrorAction SilentlyContinue){throw 'Gremlin is already running; close it to start the pinned profile, or use its active profile.'}
 if(!(Test-Path -LiteralPath $state.gremlin) -or !(Test-Path -LiteralPath $state.profile)){throw 'Installed executable or profile missing.'}
 if((& $state.hid --cloak-state|Out-String).Trim() -ne '--cloak-on'){throw 'HidHide not active. Repair before use.'}
 Assert-GremlinFiles $state.gremlin
 Start-Process -FilePath $state.gremlin -WorkingDirectory (Split-Path -Parent $state.gremlin) -Verb RunAs -ArgumentList ('--profile "'+$state.profile+'" --enable')
}catch{Write-Host $_.Exception.Message -ForegroundColor Red;exit 1}

