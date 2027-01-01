param([ValidateSet('Prepare','Deploy','Rollback','Launch','Cleanup')][string]$Mode='Prepare',[string]$Package='', [string]$Live='', [string]$Profile='', [string]$LeftGuid='', [string]$RightGuid='')
$ErrorActionPreference='Stop'
$root=Join-Path $env:LOCALAPPDATA 'BlackReach-HOSAS\Native-Advanced'
# Normal UAC for system driver setup. No scheduled task or security bypass.
$principal=New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if(!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){
 try{
   $args='-NoProfile -ExecutionPolicy Bypass -File "'+$PSCommandPath+'" -Mode '+$Mode
   foreach($key in @('Package','Live','Profile','LeftGuid','RightGuid')){
     $value=Get-Variable $key -ValueOnly
     if($value){if($value.Contains('"')){throw 'Invalid quoted path.'};$args+=' -'+$key+' "'+$value+'"'}
   }
   $p=Start-Process -FilePath (Join-Path $PSHOME 'powershell.exe') -Verb RunAs -ArgumentList $args -Wait -PassThru
   exit $p.ExitCode
 }catch{Write-Host $_.Exception.Message;exit 1}
}
. (Join-Path $PSScriptRoot 'DependencyCore.ps1')
New-Item -ItemType Directory -Path $root -Force|Out-Null
$log=Join-Path $root ('setup-'+(Get-Date -Format 'yyyyMMdd-HHmmssfff')+'.log')
$statePath=Join-Path $root 'dependency-state.json'
$deploymentPath=Join-Path $root 'deployment.json'
$boot=(Get-CimInstance Win32_OperatingSystem).LastBootUpTime.ToUniversalTime().ToString('o')
function Ask([string]$prompt,[string]$word){if((Read-Host "$prompt Type $word to proceed") -cne $word){throw 'Cancelled; no further changes made.'}}
function Restart-Required([string]$message){
 $state.reboot=$boot;Save-Json $statePath $state
 Write-Host "RESTART REQUIRED: $message. Select Start > Power > Restart, then rerun Setup.cmd." -ForegroundColor Yellow
 exit 3010
}
function Copy-Checked([string]$from,[string]$to){
 $hash=(Get-FileHash -LiteralPath $from -Algorithm SHA256).Hash
 if(Test-Path -LiteralPath $to){if((Get-FileHash -LiteralPath $to -Algorithm SHA256).Hash -ne $hash){throw "Existing different file: $to. Back it up and choose a distinct output; no overwrite."}}
 else{Copy-Item -LiteralPath $from -Destination $to; if((Get-FileHash -LiteralPath $to -Algorithm SHA256).Hash -ne $hash){throw "Copy verification failed: $to"}}
}
function Start-Native($d){
 Assert-GremlinFiles $d.gremlin
 if(!(Test-Path -LiteralPath $d.profile -PathType Leaf)){throw 'Deployed Gremlin profile missing.'}
 if((Get-FileHash -LiteralPath $d.profile).Hash -ne $d.profileHash){throw 'Deployed Gremlin profile changed since setup. Deliberate customization must be reviewed manually.'}
 Assert-NativeVJoy $d.vjoy
 if((Run-Tool $d.hid @('--cloak-state')).Trim() -ne '--cloak-on'){throw 'HidHide is not active.'}
 if($d.gremlin -notin @(Read-HidEntries $d.hid 'app')){throw 'Gremlin not allow-listed.'}
 foreach($path in $d.endpoints){if($path -notin @(Read-HidEntries $d.hid 'dev')){throw 'Expected VKB cloak missing.'}}
 $visible=Run-Tool $d.probe @()
 if($visible -match '(?i)VKBsim\s+Gladiator\s+EVO' -or @($visible -split '\r?\n'|Where-Object{$_ -match '(?i)vJoy Device'}).Count -ne 2){throw 'Expected two virtual sticks and no raw VKBs. Do not import game profile until verified.'}
 if(!(Test-Path -LiteralPath $d.mapping) -or (Get-FileHash -LiteralPath $d.mapping).Hash -ne $d.mappingHash){throw 'Star Citizen exported mapping missing or changed.'}
 $p=Start-Process -FilePath $d.gremlin -WorkingDirectory (Split-Path -Parent $d.gremlin) -ArgumentList (Get-GremlinLaunchArgs $d.profile) -PassThru
 if($p.WaitForExit(4000)){throw "Gremlin exited during startup (code $($p.ExitCode))."}
 $d.completed=$true;Save-Json $deploymentPath $d
 Write-Host 'DEPLOYMENT COMPLETE: verified exported SC mapping, HidHide and vJoy visibility; Gremlin launched with profile and activation requested.' -ForegroundColor Green
 Write-Host 'Check Gremlin activation, both PTT inputs and all six axes at neutral in joy.cpl. Import only the new v03 profile and two joystick slots in Star Citizen. No active actionmaps or Wingman keybinds were changed.'
}
try{
 Start-Transcript -LiteralPath $log|Out-Null
 Write-Host "BlackReach Native Advanced 0.3.0 Preview - $Mode"
 Require-Closed
 if(![Environment]::Is64BitOperatingSystem -or ![Environment]::Is64BitProcess){throw 'Use Windows x64.'}
 [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
 $state=if(Test-Path -LiteralPath $statePath){Get-Content -LiteralPath $statePath -Raw|ConvertFrom-Json}else{[pscustomobject]@{reboot='';repairAttempted=$false;vjoyTried=$false;hidTried=$false;configTried=$false}}
 $prior=if(Test-Path -LiteralPath $deploymentPath){Get-Content -LiteralPath $deploymentPath -Raw|ConvertFrom-Json}else{$null}
 if($Mode -eq 'Cleanup'){
   if(!$Live -and $prior -and $prior.mapping){$Live=$prior.mapping -replace '\\USER\\Client\\0\\Controls\\Mappings\\[^\\]+$',''}
   if(!$Live -or !(Test-Path -LiteralPath (Join-Path $Live 'Bin64\StarCitizen.exe') -PathType Leaf)){$Live=(Read-Host 'Path to Star Citizen LIVE folder').Trim('"')}
   if(!(Test-Path -LiteralPath (Join-Path $Live 'Bin64\StarCitizen.exe') -PathType Leaf)){throw 'Select actual Star Citizen LIVE folder.'}
   $current=if($prior){$prior.mapping}else{''}
   Review-MappingExports (Join-Path $Live 'USER\Client\0\Controls\Mappings') $root $current
   Write-Host 'Export review complete. No active actionmaps or Wingman AI settings changed.';exit 0
 }
 if($Mode -eq 'Rollback'){
   if(!$prior){throw 'No Native Advanced deployment recorded.'}
   Ask 'Remove only the HidHide entries added by Native Advanced? Shared drivers and SC files remain installed.' 'ROLLBACK'
   if((Run-Tool $prior.hid @('--inv-state')).Trim() -ne '--inv-off'){throw 'HidHide polarity changed; manual rollback required.'}
   foreach($d in $prior.addedDevices){if($d -in @(Read-HidEntries $prior.hid 'dev')){Run-Tool $prior.hid @('--dev-unhide',$d)|Out-Null}}
   foreach($a in $prior.addedApps){if($a -in @(Read-HidEntries $prior.hid 'app')){Run-Tool $prior.hid @('--app-unreg',$a)|Out-Null}}
   if($prior.cloakBefore -eq '--cloak-off' -and @((Read-HidEntries $prior.hid 'dev')|Where-Object{$_ -notin @($prior.hiddenBefore)}).Count -eq 0){Run-Tool $prior.hid @('--cloak-off')|Out-Null}
   Move-Item -LiteralPath $deploymentPath -Destination (Join-Path $root ('rolled-back-'+(Get-Date -Format 'yyyyMMdd-HHmmssfff')+'.json'))
   $state.reboot=$boot;Save-Json $statePath $state
   Write-Host 'Rollback recorded. Restart Windows before switching control profiles. Drivers and named mapping exports retained.'
   exit 3010
 }
 if($state.reboot){
   if($state.reboot -eq $boot){Write-Host 'RESTART REQUIRED: restart Windows and rerun Setup.cmd.';exit 3010}
   $state.reboot='';Save-Json $statePath $state
 }
 if($Mode -eq 'Launch'){
   if(!$prior -or !$prior.completed){throw 'Deployment has not completed. Run Setup.cmd.'}
   Start-Native $prior;exit 10
 }
 if($Mode -eq 'Prepare' -and $prior -and !$prior.completed){Start-Native $prior;exit 10}
 $cache=Join-Path $root 'downloads';New-Item -ItemType Directory -Path $cache -Force|Out-Null
 if(!(Test-VCRuntime)){Ask 'Install official Microsoft VC++ x64 runtime?' 'RUNTIME';$code=Install-VCRuntime $cache;if($code -in @(1641,3010)){Restart-Required 'Microsoft runtime installed'};if(!(Test-VCRuntime)){throw 'Runtime did not verify.'}}
 $existingHid=Find-Tool (Get-HidPaths $env:ProgramFiles)
 $existingCloak=if($existingHid){(Run-Tool $existingHid @('--cloak-state')).Trim()}else{'--cloak-off'}
 $vjoy=Find-Tool (Get-VJoyToolPaths 'vJoyConfig.exe')
 $vjoyGui=Find-Tool (Get-VJoyToolPaths 'vJoyConf.exe')
 if(!$vjoy -or !$vjoyGui){
   if($existingCloak -eq '--cloak-on'){throw 'HidHide is already active; review/rollback existing cloak before repairing shared driver software.'}
   Ask 'Install/reinstall official signed vJoy 2.1.9.1 including companion tools? This is shared software.' 'INSTALL'
   if($state.vjoyTried){throw 'Previous install did not verify. Review setup log and vendor installer; no automatic repeat.'}
   $file=Get-ReleaseAsset 'jshafer817/vJoy' 'v2.1.9.1' '^vJoySetup\.exe$' $cache $true 'f103ced4e7ff7ccb49c8415a542c56768ed4da4fea252b8f4ffdac343074654a' 'Justin Shafer'
   $state.vjoyTried=$true;Save-Json $statePath $state
   [void](Install-Vendor $file (Get-VJoyInstallArgs));Restart-Required 'vJoy installed, driver verification pending'
 }
 $status=Run-Tool $vjoy @('-t');$report=Run-Tool $vjoy @('-t','-c','1','2')
 $status|Set-Content -LiteralPath (Join-Path $root 'vjoy-status-current.txt');$report|Set-Content -LiteralPath (Join-Path $root 'vjoy-config-current.txt')
 $recovery=Get-VJoyRecoveryAction $status $report @() $state.repairAttempted ($null -ne $prior -or $existingCloak -eq '--cloak-on')
 if($recovery -ne 'NoRepair'){
   $diag=Get-VJoyDiagnostic $root
   $recovery=Get-VJoyRecoveryAction $status $report $diag.problemCodes $state.repairAttempted ($null -ne $prior -or $existingCloak -eq '--cloak-on')
   if($recovery -ne 'OfferRepair'){throw "vJoy unavailable: $recovery. Review diagnostics; no Windows security settings changed."}
   Ask 'Run one signed vJoy repair? Other vJoy software may be affected.' 'REPAIR'
   Backup-VJoyService $root
   $file=Get-ReleaseAsset 'jshafer817/vJoy' 'v2.1.9.1' '^vJoySetup\.exe$' $cache $true 'f103ced4e7ff7ccb49c8415a542c56768ed4da4fea252b8f4ffdac343074654a' 'Justin Shafer'
   $state.repairAttempted=$true;Save-Json $statePath $state;[void](Install-Vendor $file (Get-VJoyInstallArgs));Restart-Required 'vJoy repair'
 }
 $change=@()
 foreach($id in 1,2){
   $s=Get-VJoyStatus $status $id;$min=if($id -eq 1){64}else{127}
   if($s -notin @('FREE','MISSING')){throw "vJoy $id not available ($s). Close other remappers and review logs."}
   if($s -eq 'MISSING' -or !(Test-NativeVJoyReport $report $id $min)){$change+=$id}
 }
 if($change.Count){
   if($existingCloak -eq '--cloak-on'){throw 'HidHide is active; review/rollback existing cloak before recreating shared virtual devices.'}
   if($state.configTried){throw 'vJoy config still incompatible after prior configuration. Check reports; no repeat recreation.'}
   Write-Host $report
   Ask "Configure only vJoy IDs $($change -join ', ') for Native Advanced (1=128 buttons, 2=127)? Existing shared IDs may be affected." 'CONFIGURE'
   $report|Set-Content -LiteralPath (Join-Path $root 'vjoy-before.txt');$status|Set-Content -LiteralPath (Join-Path $root 'vjoy-status-before.txt')
   $state.configTried=$true;Save-Json $statePath $state
   foreach($id in $change){$n=if($id -eq 1){128}else{127};Write-Host (Run-Tool $vjoy (Get-VJoyArgs $id $n))}
   Restart-Required 'vJoy virtual devices configured'
 }
 Assert-NativeVJoy $vjoy
 $gremlinDir=Join-Path $root 'Gremlin-R16.2'
 if(!(Test-Path -LiteralPath $gremlinDir)){
   $zip=Get-ReleaseAsset 'WhiteMagic/JoystickGremlin' 'Release_16.2' '^Joystick\.Gremlin\.R16\.2\.zip$' $cache $false 'a8005ba0a296c40348b607d7a744bffba03e69758c2ace95602d3761f14814d3'
   $temp=Join-Path $root ('extract-'+[guid]::NewGuid().ToString('N'))
   Expand-Archive -LiteralPath $zip -DestinationPath $temp
   $found=@(Get-ChildItem -LiteralPath $temp -Recurse -Filter joystick_gremlin.exe -File)
   if($found.Count -ne 1){throw 'Unexpected official Gremlin archive layout.'}
   Assert-GremlinFiles $found[0].FullName;Move-Item -LiteralPath $temp -Destination $gremlinDir
 }
 $found=@(Get-ChildItem -LiteralPath $gremlinDir -Recurse -Filter joystick_gremlin.exe -File)
 if($found.Count -ne 1){throw 'Dedicated Gremlin executable not found.'}
 $gremlin=$found[0].FullName;Assert-GremlinFiles $gremlin
 $hid=Find-Tool (Get-HidPaths $env:ProgramFiles)
 if(!$hid){
   if($state.hidTried){throw 'HidHide previously failed to verify. Inspect logs, no automatic repeat.'}
   Ask 'Install official signed HidHide 1.5.230?' 'INSTALL'
   $file=Get-ReleaseAsset 'nefarius/HidHide' 'v1.5.230.0' '^HidHide_1\.5\.230_x64\.exe$' $cache $true 'f4bbbcb82e6258641b887c74bc81c4c5f66e4aa811808dfc304347687b7605f6' 'Nefarius Software Solutions'
   $state.hidTried=$true;Save-Json $statePath $state;[void](Install-Vendor $file);Restart-Required 'HidHide installed'
 }
 if((Run-Tool $hid @('--inv-state')).Trim() -ne '--inv-off'){throw 'HidHide inverse mode is not supported; no changes.'}
 $probe=Join-Path $root 'NativeDeviceProbe.exe'
 if(!(Test-Path -LiteralPath $probe)){Add-Type -Path (Join-Path $PSScriptRoot 'DeviceProbe.cs') -OutputAssembly $probe -OutputType ConsoleApplication}
 $pair=Get-NativePair $hid $probe
 if($Mode -eq 'Prepare'){
   Save-Json (Join-Path $root 'inventory.json') @($pair.Left,$pair.Right)
   Write-Host 'DEPENDENCIES READY: vJoy, Gremlin R16.2 and HidHide verified. Opening profile setup next.' -ForegroundColor Green
   exit 0
 }
 if($Mode -ne 'Deploy'){throw 'Unexpected mode.'}
 if($pair.Left.guid -ine $LeftGuid -or $pair.Right.guid -ine $RightGuid){throw 'Selected GUIDs no longer match detected left/right VKBs.'}
 if(!(Test-Path -LiteralPath (Join-Path $Live 'Bin64\StarCitizen.exe') -PathType Leaf)){throw 'Select actual Star Citizen LIVE folder.'}
 $package=(Resolve-Path -LiteralPath $Package).Path
 $verification=Get-Content -LiteralPath (Join-Path $package 'Verification.json') -Raw|ConvertFrom-Json
 foreach($f in $verification.sha256.PSObject.Properties){
   if($f.Name -notmatch '^[A-Za-z0-9_.-]+(?:/[A-Za-z0-9_.-]+)?$' -or $f.Name -match '\.\.') {throw 'Unexpected package path.'}
   if((Get-FileHash -LiteralPath (Join-Path $package $f.Name)).Hash -ne $f.Value){throw "Generated package hash mismatch: $($f.Name)"}
 }
 if($Profile -notin @('BlackReach-Native-Advanced-Gremlin.xml','Voice-Companion/BlackReach-Native-Advanced-Voice-Gremlin.xml')){throw 'Invalid profile choice.'}
 $profilePath=Join-Path $package $Profile
 if(!(Test-Path -LiteralPath $profilePath -PathType Leaf)){throw 'Generated Gremlin profile missing.'}
 $maps=Join-Path $Live 'USER\Client\0\Controls\Mappings'
 $exports=@(Get-ChildItem -LiteralPath $package -Filter 'layout_BlackReach_Native_Advanced_*_exported.xml' -File)
 if($exports.Count -ne 1){throw 'Expected one generated joystick-only export.'}
 $endpoints=@(Get-NativeEndpoints $hid)
 $hidden=@(Read-HidEntries $hid 'dev');$allowed=@(Read-HidEntries $hid 'app')
 $cloak=(Run-Tool $hid @('--cloak-state')).Trim()
 if($cloak -notin @('--cloak-on','--cloak-off')){throw 'Unexpected cloak state.'}
 if($cloak -eq '--cloak-off' -and @($hidden|Where-Object{$_ -notin $endpoints}).Count){throw 'Enabling cloak would affect unrelated devices; no change.'}
 if($prior -and (!$prior.completed -or $prior.hid -ine $hid -or $prior.gremlin -ine $gremlin -or @($prior.endpoints|Where-Object{$_ -notin $endpoints}).Count)){throw 'A previous Native deployment is incomplete or devices changed. Use Rollback first.'}
 Write-Host "Left: $($pair.Left.product) $($endpoints[0])"
 Write-Host "Right: $($pair.Right.product) $($endpoints[1])"
 Ask 'Deploy only the new SC joystick export and hide these two VKBs from the game? Do not run other remappers.' 'DEPLOY'
 New-Item -ItemType Directory -Path $maps -Force|Out-Null
 $mapping=Join-Path $maps $exports[0].Name
 # Different same-named exports are never silently overwritten.
 if(Test-Path -LiteralPath $mapping){
   $oldHash=(Get-FileHash -LiteralPath $mapping).Hash
   if($oldHash -ne (Get-FileHash -LiteralPath $exports[0].FullName).Hash){
     Ask 'An older same-named BlackReach Native export differs. Archive it and replace ONLY that named export? Active actionmaps remain untouched.' 'REPLACE'
     $backup=Join-Path $root ('mapping-backup-'+(Get-Date -Format 'yyyyMMdd-HHmmssfff'))
     New-Item -ItemType Directory -Path $backup|Out-Null
     $saved=Join-Path $backup $exports[0].Name
     Copy-Checked $mapping $saved
     if((Get-FileHash -LiteralPath $mapping).Hash -ne $oldHash){throw 'Export changed while being backed up.'}
     $staged=Join-Path $maps ('.blackreach-'+[guid]::NewGuid().ToString('N')+'.tmp')
     try{Copy-Checked $exports[0].FullName $staged;Move-Item -LiteralPath $staged -Destination $mapping -Force}
     finally{if(Test-Path -LiteralPath $staged){Remove-Item -LiteralPath $staged -Force}}
   }
 }
 Copy-Checked $exports[0].FullName $mapping
 Review-MappingExports $maps $root $mapping
 # Save owned entries before changing HidHide; retain earlier ownership on update.
 $newDevices=@($endpoints|Where-Object{$_ -notin $hidden})
 $newApps=@($gremlin|Where-Object{$_ -notin $allowed})
 $d=[pscustomobject]@{completed=$false;gremlin=$gremlin;vjoy=$vjoy;hid=$hid;probe=$probe;endpoints=$endpoints;profile=$profilePath;profileHash=(Get-FileHash -LiteralPath $profilePath).Hash;mapping=$mapping;mappingHash=(Get-FileHash -LiteralPath $mapping).Hash;hiddenBefore=if($prior){@($prior.hiddenBefore)}else{$hidden};cloakBefore=if($prior){$prior.cloakBefore}else{$cloak};addedDevices=@(@($prior.addedDevices)+$newDevices|Where-Object{$_}|Select-Object -Unique);addedApps=@(@($prior.addedApps)+$newApps|Where-Object{$_}|Select-Object -Unique)}
 # The launcher and rollback are saved before applying cloak changes.
 foreach($f in @('Setup-Native.ps1','DependencyCore.ps1','Launch-Native.cmd','Rollback-Native.cmd','Cleanup-Mappings.cmd')){Copy-Item -LiteralPath (Join-Path $PSScriptRoot $f) -Destination $root -Force}
 Save-Json $deploymentPath $d
 $shell=New-Object -ComObject WScript.Shell
 $viewer=$shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) 'BlackReach Native HOSAS - Binding Viewer.lnk'))
 $viewer.TargetPath=Join-Path $package 'Binding-Viewer.html';$viewer.WorkingDirectory=$package;$viewer.Save()
 foreach($entry in @(@('BlackReach Native HOSAS','Launch-Native.cmd'),@('BlackReach Native HOSAS - Rollback','Rollback-Native.cmd'),@('BlackReach Native HOSAS - Export Cleanup','Cleanup-Mappings.cmd'))){
  $shortcut=$shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) ($entry[0]+'.lnk')));$shortcut.TargetPath=Join-Path $root $entry[1];$shortcut.WorkingDirectory=$root;$shortcut.Save()
 }
 foreach($a in $newApps){Run-Tool $hid @('--app-reg',$a)|Out-Null}
 foreach($x in $newDevices){Run-Tool $hid @('--dev-hide',$x)|Out-Null}
 if($cloak -eq '--cloak-off'){Run-Tool $hid @('--cloak-on')|Out-Null}
 if($newApps.Count -or $newDevices.Count -or $cloak -eq '--cloak-off'){Restart-Required 'HidHide configured; deployment files saved'}
 Start-Native $d;exit 10
}catch{Write-Host "FAILED: $($_.Exception.Message)" -ForegroundColor Red;Write-Host $_.ScriptStackTrace;Write-Host "Log: $log";exit 1}
finally{try{Stop-Transcript|Out-Null}catch{}}
