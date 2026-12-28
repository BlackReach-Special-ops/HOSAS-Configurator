$ErrorActionPreference='Stop'
$principal=New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if(!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){
 Start-Process -FilePath (Join-Path $PSHOME 'powershell.exe') -Verb RunAs -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -File "'+$PSCommandPath+'"') -Wait
 return
}
. (Join-Path $PSScriptRoot 'InstallerCore.ps1')
try{
 Require-Closed
 $path=Join-Path $PSScriptRoot 'state.json'
 $s=Get-Content -LiteralPath $path -Raw|ConvertFrom-Json
 if((Read-Host 'Restore the pre-Gremlin physical stick visibility and optionally game/vJoy settings? Type ROLLBACK') -cne 'ROLLBACK'){return}
 try{Set-GremlinStartup $PSScriptRoot $false}catch{Write-Warning "Startup shortcut not removed: $($_.Exception.Message)"}
 if($s.hidStarted){
   if((Run-Tool $s.hid @('--inv-state')).Trim() -ne '--inv-off'){throw 'HidHide polarity changed since installation. No automatic rollback.'}
   $before=@($s.hidBefore)
   foreach($d in $s.addedDevices){Run-Tool $s.hid @('--dev-unhide',$d)|Out-Null}
   foreach($a in $s.addedApps){Run-Tool $s.hid @('--app-unreg',$a)|Out-Null}
   $now=@((Run-Tool $s.hid @('--dev-list')) -split '\r?\n'|ForEach-Object{if($_ -match '^\s*--dev-hide\s+"([^"]+)"'){$Matches[1]}})
   if($s.cloakBefore -eq '--cloak-off' -and @($now|Where-Object{$_ -notin $before}).Count -eq 0){Run-Tool $s.hid @('--cloak-off')|Out-Null}
   elseif($s.cloakBefore -eq '--cloak-off'){Write-Warning 'Other hidden entries were added since installation. Leaving global cloak enabled.'}
 }
 if($s.vjoyChanged -and (Read-Host 'Restore prior vJoy 1/2 configuration? Other vJoy users must be closed. Type RESTORE') -ceq 'RESTORE'){
   $current=Run-Tool $s.vjoy @('-t','-c','1','2')
   if(!(Test-VJoyReport $current 1 128) -or !(Test-VJoyReport $current 2 127)){throw 'vJoy config changed after deployment or incomplete installation. Restore manually using vjoy-before.txt; no automatic overwrite.'}
   foreach($id in 1,2){
     $lines=@($s.vjoyBefore -split '\r?\n'|Where-Object{$_ -match "^\s*vJoyConfig\s+$id\s"})
     if($lines.Count -eq 1){
       $args=@(($lines[0].Trim() -split '\s+')|Select-Object -Skip 1)
       if($args[0] -ne "$id" -or @($args|Where-Object{$_ -notmatch '^[A-Za-z0-9-]+$'}).Count){throw 'Invalid saved vJoy command.'}
       Run-Tool $s.vjoy $args|Out-Null
     }elseif($lines.Count -eq 0){
       if($s.vjoyStatusBefore -match "(?im)^\s*Device\s+$id\s*:\s*Status:\s*MISSING\s*$"){
         Run-Tool $s.vjoy @('-d',"$id")|Out-Null
       }else{Write-Host "vJoy ID $id had no saved configuration line and absence was not proved. Preserving it."}
     }else{throw 'Ambiguous saved vJoy configuration.'}
   }
 }
 if($s.vjoyInstallAttempt -and (Read-Host 'vJoy was installed during this setup. If no other app uses IDs 1/2, type REMOVE to remove these virtual devices before switching to native HOSAS. Otherwise press Enter') -ceq 'REMOVE'){
   foreach($id in 1,2){
     $status=Run-Tool $s.vjoy @('-t')
     if($status -match "(?im)^\s*Device\s+$id\s*:\s*Status:\s*FREE\s*$"){Run-Tool $s.vjoy @('-d',"$id")|Out-Null}
   }
 }
 if($s.backup){
   $old=Join-Path $s.backup 'actionmaps-before.xml'
   $active=Join-Path $s.live 'USER\Client\0\Profiles\default\actionmaps.xml'
   if((Test-Path -LiteralPath $old) -and ((Read-Host 'Restore the entire original SC actionmaps backup (includes keyboard/mouse changes since test)? Type GAME') -ceq 'GAME')){
     if(Test-Path -LiteralPath $active){Copy-Item -LiteralPath $active -Destination (Join-Path $PSScriptRoot ('actionmaps-after-'+(Get-Date -Format 'yyyyMMdd-HHmmssfff')+'.xml'))}
     Copy-Item -LiteralPath $old -Destination $active -Force
   }
 }
 $archived=Join-Path $PSScriptRoot ('state-rolledback-'+(Get-Date -Format 'yyyyMMdd-HHmmssfff')+'.json')
 Move-Item -LiteralPath $path -Destination $archived
 Write-Host 'Rollback complete. Reboot before using JoyToKey. Vendor drivers and unused named presets are kept, not globally uninstalled.'
}catch{Write-Host $_.Exception.Message -ForegroundColor Red;exit 1}

