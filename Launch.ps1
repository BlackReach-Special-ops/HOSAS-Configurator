param([switch]$ManageStartup,[switch]$SetupCheck)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'InstallerCore.ps1')
try{
 $state=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'state.json') -Raw|ConvertFrom-Json
 if((!$state.completed -and !$SetupCheck) -or $state.reboot){throw 'Setup has not completed. Resume setup after any requested restart.'}
 if($ManageStartup){
   $choice=Read-Host 'Start this Gremlin profile at Windows sign-in (normal UAC approval required)? Type ON or OFF, or Enter to keep current setting'
   if($choice -in @('ON','OFF')){Set-GremlinStartup $PSScriptRoot ($choice -eq 'ON');Write-Host "Windows startup: $choice"}
   exit 0
 }
 if(Get-Process JoyToKey -ErrorAction SilentlyContinue){throw 'Exit JoyToKey before running the Gremlin edition.'}
 if(Get-Process joystick_gremlin -ErrorAction SilentlyContinue){throw 'Gremlin is already running. Verify its active profile yourself or close it and relaunch.'}
 if($SetupCheck -and $ManageStartup){throw 'Invalid launch mode.'}
 $principal=New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
 if(!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){
   if($SetupCheck){throw 'Setup check must run from the elevated installer.'}
   $p=Start-Process -FilePath (Join-Path $PSHOME 'powershell.exe') -Verb RunAs -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -File "'+$PSCommandPath+'"') -Wait -PassThru
   exit $p.ExitCode
 }
 if(!(Test-Path -LiteralPath $state.gremlin -PathType Leaf) -or !(Test-Path -LiteralPath $state.profile -PathType Leaf)){throw 'Installed executable or profile missing.'}
 if((Run-Tool $state.hid @('--cloak-state')).Trim() -ne '--cloak-on'){throw 'HidHide not active. Repair before use.'}
 Assert-GremlinFiles $state.gremlin
 Assert-LocalGremlinProfile $state.profile $state.profileLeft $state.profileRight
 if(!$state.profileSha256 -or (Get-FileHash -LiteralPath $state.profile).Hash -ne $state.profileSha256){throw 'Gremlin profile changed or was not verified by setup. Close Gremlin and run Setup.cmd to repair.'}
 $report=Run-Tool $state.vjoy @('-t','-c','1','2')
 $status=Run-Tool $state.vjoy @('-t')
 Assert-VJoyReady $report $status
 $p=Start-Process -FilePath $state.gremlin -WorkingDirectory (Split-Path -Parent $state.gremlin) -ArgumentList (Get-GremlinLaunchArgs $state.profile) -PassThru
 # R16.2 sets the main window title to backend.profile.fpath. Verify that
 # the actual launched process displays this exact path, not an empty or unrelated profile.
 $deadline=(Get-Date).AddSeconds(45);$loaded=$false
 do{
   if($p.WaitForExit(500)){throw "Gremlin exited during launch (code $($p.ExitCode)). See %USERPROFILE%\Joystick Gremlin\system.log; do not start Star Citizen."}
   $p.Refresh()
   if(Test-GremlinWindowProfile $p.MainWindowTitle $state.profile){$loaded=$true;break}
 }while((Get-Date) -lt $deadline)
 if(!$loaded){throw "Gremlin did not display the verified profile within 45 seconds. Window title: '$($p.MainWindowTitle)'. Check Gremlin's system.log and File > Load Profile: $($state.profile). Do not start Star Citizen."}
 Write-Host "Verified Gremlin opened the requested profile: $($state.profile)" -ForegroundColor Green
 Write-Host 'Activation requested using --enable. Check the Active indicator and test both virtual sticks before playing.'
 exit 0
}catch{Write-Host $_.Exception.Message -ForegroundColor Red;exit 1}
