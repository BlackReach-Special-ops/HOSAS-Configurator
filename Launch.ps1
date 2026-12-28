param([switch]$ManageStartup)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'InstallerCore.ps1')
try{
 $state=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'state.json') -Raw|ConvertFrom-Json
 if(!$state.completed -or $state.reboot){throw 'Setup has not completed. Resume setup after any requested restart.'}
 if($ManageStartup){
   $choice=Read-Host 'Start this Gremlin profile at Windows sign-in (normal UAC approval required)? Type ON or OFF, or Enter to keep current setting'
   if($choice -in @('ON','OFF')){Set-GremlinStartup $PSScriptRoot ($choice -eq 'ON');Write-Host "Windows startup: $choice"}
   exit 0
 }
 if(Get-Process JoyToKey -ErrorAction SilentlyContinue){throw 'Exit JoyToKey before running the Gremlin edition.'}
 if(Get-Process joystick_gremlin -ErrorAction SilentlyContinue){throw 'Gremlin is already running. Verify its active profile yourself or close it and relaunch.'}
 $principal=New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
 if(!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){
   $p=Start-Process -FilePath (Join-Path $PSHOME 'powershell.exe') -Verb RunAs -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -File "'+$PSCommandPath+'"') -Wait -PassThru
   exit $p.ExitCode
 }
 if(!(Test-Path -LiteralPath $state.gremlin -PathType Leaf) -or !(Test-Path -LiteralPath $state.profile -PathType Leaf)){throw 'Installed executable or profile missing.'}
 if((Run-Tool $state.hid @('--cloak-state')).Trim() -ne '--cloak-on'){throw 'HidHide not active. Repair before use.'}
 Assert-GremlinFiles $state.gremlin
 $report=Run-Tool $state.vjoy @('-t','-c','1','2')
 $status=Run-Tool $state.vjoy @('-t')
 Assert-VJoyReady $report $status
 $p=Start-Process -FilePath $state.gremlin -WorkingDirectory (Split-Path -Parent $state.gremlin) -ArgumentList (Get-GremlinLaunchArgs $state.profile) -PassThru
 if($p.WaitForExit(4000)){throw "Gremlin exited during launch (code $($p.ExitCode)). See Gremlin logs; do not start Star Citizen."}
 Write-Host 'Gremlin launched with the installed profile and --enable. Check its activation indicator and test both sticks before playing.'
 exit 0
}catch{Write-Host $_.Exception.Message -ForegroundColor Red;exit 1}
