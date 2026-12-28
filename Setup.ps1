# Integrated Windows x64 online installer; normal UAC, no firmware changes.
$ErrorActionPreference='Stop'
$principal=New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if(!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){
 $elevated=Start-Process -FilePath (Join-Path $PSHOME 'powershell.exe') -Verb RunAs -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -File "'+$PSCommandPath+'"') -Wait -PassThru
 exit $elevated.ExitCode
}
. (Join-Path $PSScriptRoot 'InstallerCore.ps1')
$root=Join-Path $env:LOCALAPPDATA 'BlackReach-HOSAS\Gremlin-0.6'
$statePath=Join-Path $root 'state.json'
function Save-State { $state | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath "$statePath.tmp" -Encoding UTF8; Move-Item -LiteralPath "$statePath.tmp" -Destination $statePath -Force }
function Boot-Stamp { (Get-CimInstance Win32_OperatingSystem).LastBootUpTime.ToUniversalTime().ToString('o') }
function Request-Reboot([string]$reason){
 $state.reboot=Boot-Stamp; Save-State
 Write-Host "$reason. Restart Windows, reconnect both sticks, and run Setup.cmd again. Progress is saved; this is NOT a completed installation." -ForegroundColor Yellow
}
function Deploy-GamePresets {
 $maps=Join-Path $state.live 'USER\Client\0\Controls\Mappings'
 $active=Join-Path $state.live 'USER\Client\0\Profiles\default\actionmaps.xml'
 Require-Closed
 if(!$state.backup){
   $backup=Join-Path $root ('backup-'+(Get-Date -Format 'yyyyMMdd-HHmmssfff'))
   New-Item -ItemType Directory -Path $backup -Force|Out-Null
   if(Test-Path -LiteralPath $active){$b=Join-Path $backup 'actionmaps-before.xml';Copy-Item -LiteralPath $active -Destination $b;if((Get-FileHash -LiteralPath $b).Hash -ne (Get-FileHash -LiteralPath $active).Hash){throw 'Game profile backup failed.'}}
   $settings=Join-Path $env:USERPROFILE 'Joystick Gremlin\configuration.json'
   if(Test-Path -LiteralPath $settings){Copy-Item -LiteralPath $settings -Destination (Join-Path $backup 'gremlin-configuration-before.json')}
   $state.backup=$backup;Save-State
 }
 $cleanupRoot=Join-Path $root 'SC-Mapping-Backups'
 $conflicts=@(Get-ScPresetConflicts $presetDir $maps)
 if($conflicts.Count){
   Write-Warning 'The following exact current BlackReach filenames contain different XML. Setup will not overwrite them without approval.'
   $conflicts | Select-Object Name,Reason | Format-Table -AutoSize | Out-Host
   if((Read-Host 'Type REPLACE to archive verified copies and install the current profiles, or Enter to stop') -cne 'REPLACE'){throw 'Current profile conflict retained. Setup is incomplete.'}
   [void](Archive-ScMappingFiles $conflicts $maps $cleanupRoot)
 }
 Copy-VerifiedPresets $presetDir $maps
 # Preview cleanup once per installer run (this function can execute twice across HidHide stages).
 if(!$script:scCleanupReviewed){
   $script:scCleanupReviewed=$true
   $plan=@(Get-ScCleanupPlan $presetDir $maps)
   if($plan.Count){
     Write-Host 'Duplicate/superseded imported-profile files detected. Current BlackReach Clear, Standard and Precision are protected.'
     foreach($entry in $plan){
       Write-Host "  Archive: $($entry.Name) | $($entry.Reason)"
       Write-Host "     Keep: $([IO.Path]::GetFileName($entry.Keep))"
     }
     $choice=Read-Host 'Type CLEAN to archive byte-identical duplicates only, ALL to also archive reviewed same-name/different-content and superseded profiles, or Enter to keep everything'
     $selection=@()
     if($choice -ceq 'CLEAN'){$selection=@($plan | Where-Object {!$_.Review})}
     elseif($choice -ceq 'ALL'){$selection=$plan}
     if($selection.Count){[void](Archive-ScMappingFiles $selection $maps $cleanupRoot)}
   }else{Write-Host 'No duplicate or confirmed superseded Star Citizen exported profiles found.'}
 }
 Write-Host "Verified 3 installed Star Citizen presets: $maps" -ForegroundColor Green
}
function Get-Probe {
 $out=Join-Path $root 'DeviceProbe.exe'
 if(!(Test-Path -LiteralPath $out)){
   Add-Type -TypeDefinition (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'DeviceProbe.cs') -Raw) -Language CSharp -OutputAssembly $out -OutputType ConsoleApplication
 }
 return $out
}
function Select-Physical([string]$probe){
 $raw=Run-Tool $probe @()
 $devices=@(foreach($line in ($raw -split '\r?\n')){if($line -match '^([0-9a-fA-F-]{36})\t([^\t]+)\t(.*)$'){[pscustomobject]@{guid=$Matches[1];name=$Matches[2];role=(Get-Role $Matches[2])}}})
 $pair=@{}
 foreach($role in @('Left','Right')){
   $hits=@($devices | Where-Object {$_.role -eq $role})
   if($hits.Count -ne 1){throw "Expected exactly one detectable $role VKB stick. Found $($hits.Count). Inventory: $($devices.name -join '; ')"}
   $pair[$role]=$hits[0]
 }
 return $pair
}
function Get-HiddenPaths([string]$cli) {
 @((Run-Tool $cli @('--dev-list')) -split '\r?\n' | ForEach-Object {if($_ -match '^\s*--dev-hide\s+"([^"]+)"'){$Matches[1]}})
}
function Get-AppPaths([string]$cli) {
 @((Run-Tool $cli @('--app-list')) -split '\r?\n' | ForEach-Object {if($_ -match '^\s*--app-reg\s+"([^"]+)"'){$Matches[1]}})
}
try{
 New-Item -ItemType Directory -Path $root -Force|Out-Null
 $log=Join-Path $root ('setup-'+(Get-Date -Format 'yyyyMMdd-HHmmssfff')+'.log')
 Start-Transcript -LiteralPath $log | Out-Null
 Write-Host 'BlackReach HOSAS Advanced Installer - Gremlin Edition 0.11 RC'
 if(Get-Process joystick_gremlin -ErrorAction SilentlyContinue){
   Write-Warning 'Gremlin is already running. Close it completely (including its tray icon) so setup can deploy and verify the profile. No program will be forcibly closed.'
   [void](Read-Host 'Press Enter after closing Gremlin')
 }
 Require-Closed
 if(![Environment]::Is64BitOperatingSystem -or ![Environment]::Is64BitProcess){throw 'Use Windows 10/11 x64 PowerShell.'}
 [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
 New-Item -ItemType Directory -Path $root -Force|Out-Null
 $cache=Join-Path $root 'downloads'; New-Item -ItemType Directory -Path $cache -Force|Out-Null
 if(Test-Path -LiteralPath $statePath){$state=Get-Content -LiteralPath $statePath -Raw|ConvertFrom-Json}
 else {
   $state=[pscustomobject]@{version='0.11';vjoyRepairAttempted=$false;reboot='';live='';gremlin='';vjoy='';hid='';vjoyBefore='';vjoyStatusBefore='';vjoyChanged=$false;vjoyInstallAttempt=$false;hidInstallAttempt=$false;hidStarted=$false;hidBefore=@();appBefore=@();cloakBefore='';addedDevices=@();addedApps=@();profile='';backup='';completed=$false}
   Write-Host 'BlackReach HOSAS Advanced Installer - Gremlin Edition 0.11 RC' -ForegroundColor Cyan
   Write-Host 'Will deploy and verify the Gremlin XML, reuse verified Gremlin R16.2 or download its official ZIP, check existing vJoy #1/#2 and HidHide, prepare SC presets, and create launch/rollback shortcuts. Existing reWASD and keyboard/mouse mappings remain untouched.'
   if((Read-Host 'Type INSTALL to begin') -cne 'INSTALL'){return}
   Save-State
 }
 if($state.version -in @('0.6','0.7')){
   Write-Host "Resuming legacy $($state.version) state; preserving all existing backup and rollback records."
   $state | Add-Member -NotePropertyName vjoyRepairAttempted -NotePropertyValue $false -Force
   $state.version='0.11';Save-State
 }
 if($state.version -in @('0.8','0.9','0.10')){Write-Host "Resuming $($state.version) state; preserving driver repair and rollback history.";$state.version='0.11';Save-State}
 if($state.version -ne '0.11'){throw 'Unknown installer state version. Do not overwrite it.'}
 foreach($field in @('profileSha256','profileLeft','profileRight')){if(!$state.PSObject.Properties[$field]){$state | Add-Member -NotePropertyName $field -NotePropertyValue ''}}
 Save-State
 # Save the rollback tools before any driver modifications.
 foreach($f in @('Setup.ps1','Setup.cmd','DeviceProbe.cs','source-manifest.json','InstallerCore.ps1','Rollback.ps1','Rollback.cmd','Launch.ps1','Launch.cmd','Binding-Viewer.html','COMPARE.md','README.md')){
   $from=Join-Path $PSScriptRoot $f;$to=Join-Path $root $f
   if($from -ne $to){Copy-Item -LiteralPath $from -Destination $to -Force}
 }
 $desktop=[Environment]::GetFolderPath('Desktop')
 $resume=Join-Path $desktop 'BlackReach HOSAS 0.6 - Continue setup.lnk'
 $shell=New-Object -ComObject WScript.Shell
 $link=$shell.CreateShortcut($resume);$link.TargetPath=Join-Path $root 'Setup.cmd';$link.WorkingDirectory=$root;$link.Save()
 $rollbackLink=$shell.CreateShortcut((Join-Path $desktop 'BlackReach HOSAS 0.6 - Rollback.lnk'));$rollbackLink.TargetPath=Join-Path $root 'Rollback.cmd';$rollbackLink.WorkingDirectory=$root;$rollbackLink.Save()
 if($state.reboot){
   if($state.reboot -eq (Boot-Stamp)){Write-Host 'A Windows restart is still required. Rerun Setup.cmd after restarting.';return}
   $state.reboot='';Save-State
 }
 if($state.completed){
   Write-Host "Previously reported complete: $root. Rechecking installed files and dependencies."
   $state.completed=$false;Save-State
 }

 if(!$state.live){
   $candidates=@(foreach($drive in Get-PSDrive -PSProvider FileSystem){foreach($rel in @('Program Files\Roberts Space Industries\StarCitizen\LIVE','Roberts Space Industries\StarCitizen\LIVE','StarCitizen\LIVE','Games\StarCitizen\LIVE','Games\Roberts Space Industries\StarCitizen\LIVE')){ $p=Join-Path $drive.Root $rel;if(Test-Path -LiteralPath (Join-Path $p 'Bin64\StarCitizen.exe')){$p}}})
   if($candidates.Count -eq 1 -and (Read-Host "Use $($candidates[0])? [Y/n]") -ne 'n'){$state.live=$candidates[0]}
   else{$state.live=(Read-Host 'Path to StarCitizen LIVE folder').Trim('"')}
   if(!(Test-Path -LiteralPath (Join-Path $state.live 'Bin64\StarCitizen.exe') -PathType Leaf)){throw 'Invalid LIVE folder.'}
   Save-State
 }
 if(!(Test-Path -LiteralPath (Join-Path $state.live 'Bin64\StarCitizen.exe') -PathType Leaf)){throw 'Saved LIVE folder no longer exists. Restore the path or run Rollback before selecting a new installation.'}
 # Original data is pinned and hash checked before drivers or profile writes.
 $manifest=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'source-manifest.json') -Raw|ConvertFrom-Json
 $src=Join-Path $root 'original';New-Item -ItemType Directory -Path $src -Force|Out-Null
 foreach($f in $manifest.files){
   $dst=Join-Path $src $f.name
   if(!(Test-Path -LiteralPath $dst)){
     $url="https://raw.githubusercontent.com/$($manifest.repository)/$($manifest.commit)/"+[Uri]::EscapeDataString($f.name)
     $tempDownload=Join-Path $src ('download-'+[guid]::NewGuid().ToString('N')+'.tmp')
     Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $tempDownload
     if((Get-FileHash -LiteralPath $tempDownload).Hash -ne $f.sha256){throw 'Original binding checksum mismatch.'}
     Move-Item -LiteralPath $tempDownload -Destination $dst
   }
   if((Get-FileHash -LiteralPath $dst).Hash -ne $f.sha256){throw "Source checksum mismatch: $dst"}
 }
 # Prepare the actual game files before any new cloaking; leave active actionmaps untouched.
 $presetDir=Join-Path $root 'presets';New-Item -ItemType Directory -Path $presetDir -Force|Out-Null
 $base=Join-Path $src $manifest.files[1].name;$clear=Join-Path $src $manifest.files[2].name
 Make-Preset $clear (Join-Path $presetDir 'layout_BlackReach_Gremlin_06_Clear_exported.xml') 'BlackReach_Gremlin_06_Clear' 272
 Make-Preset $base (Join-Path $presetDir 'layout_BlackReach_Gremlin_06_Standard_exported.xml') 'BlackReach_Gremlin_06_Standard' 438
 Make-Preset $base (Join-Path $presetDir 'layout_BlackReach_Gremlin_06_Precision_exported.xml') 'BlackReach_Gremlin_06_Precision' 438 $true
 # Profile staging is independent of vJoy reconfiguration and new HidHide installation.
 $probe=Get-Probe
 $hid=Find-Tool (Get-HidPaths $env:ProgramFiles)
 $probeAdded=$false
 try{
   if($hid){
     $currentCloak=(Run-Tool $hid @('--cloak-state')).Trim()
     if($currentCloak -eq '--cloak-on'){
       if((Run-Tool $hid @('--inv-state')).Trim() -ne '--inv-off'){throw 'HidHide inverse mode is enabled. No shared settings changed.'}
       if($probe -notin @(Get-AppPaths $hid)){
         Run-Tool $hid @('--app-reg',$probe)|Out-Null;$probeAdded=$true
       }
     }elseif($currentCloak -ne '--cloak-off'){throw 'Unexpected HidHide cloak state.'}
   }
   $pair=Select-Physical $probe
 }finally{if($probeAdded){Run-Tool $hid @('--app-unreg',$probe)|Out-Null}}
 Write-Host "Detected Left: $($pair.Left.name) $($pair.Left.guid)"
 Write-Host "Detected Right: $($pair.Right.name) $($pair.Right.guid)"
 $profilePath=Get-GremlinProfilePath $env:USERPROFILE
 $sourceProfile=Join-Path $src $manifest.files[0].name
 $profileBackupDir=Join-Path $root 'profile-backups'
 try{$profileHash=Install-VerifiedGremlinProfile $sourceProfile $profilePath $pair.Left.guid $pair.Right.guid $profileBackupDir}
 catch{
   if($_.Exception.Message -notlike 'PROFILE_CONFLICT:*'){throw}
   Write-Warning "Existing BlackReach profile at $profilePath differs from the verified profile. It will be backed up if you approve replacement; other Gremlin profiles are untouched."
   if((Read-Host 'Type REPAIRPROFILE to back up and repair this named profile, or Enter to stop') -cne 'REPAIRPROFILE'){return}
   $profileHash=Install-VerifiedGremlinProfile $sourceProfile $profilePath $pair.Left.guid $pair.Right.guid $profileBackupDir $true
 }
 $state.profile=$profilePath;$state.profileSha256=$profileHash;$state.profileLeft=$pair.Left.guid;$state.profileRight=$pair.Right.guid;Save-State
 Write-Host "Gremlin profile deployed and verified: $profilePath" -ForegroundColor Green
 Write-Host 'Use this exact XML in Gremlin File > Load Profile if needed. It is NOT the Star Citizen Control Profile XML.'
 $profileLink=$shell.CreateShortcut((Join-Path $desktop 'BlackReach HOSAS - Gremlin profile folder.lnk'))
 $profileLink.TargetPath=Split-Path -Parent $profilePath;$profileLink.Save()

 # Locate an existing exact R16.2 install, including portable/manual installations.
 # Never silently switch paths after HidHide has been configured.
 $gremlinDir=Join-Path $root 'Gremlin-R16.2'
 if($state.hidStarted){
   if(!(Test-GremlinFiles $state.gremlin)){throw 'The previously allow-listed Gremlin executable is missing or different. Restore it or use Rollback before selecting a new executable.'}
 }else{
   $existingGremlin=Find-VerifiedGremlin @(Get-GremlinCandidates $root $state.gremlin)
   if(!$existingGremlin){
     Write-Host 'No verified Gremlin R16.2 copy detected. If already manually extracted, paste the full path to joystick_gremlin.exe (or its containing folder).'
     $manual=(Read-Host 'Existing Gremlin path, or Enter to download the official portable ZIP').Trim().Trim('"')
     if($manual){
       if(Test-Path -LiteralPath $manual -PathType Container){
         $manualFiles=@(Get-ChildItem -LiteralPath $manual -Filter joystick_gremlin.exe -Recurse -File -ErrorAction SilentlyContinue | ForEach-Object {$_.FullName})
       }else{$manualFiles=@($manual)}
       $existingGremlin=Find-VerifiedGremlin $manualFiles
       if(!$existingGremlin){Write-Warning 'That copy is not verified as the pinned R16.2 release. It will not be changed.'}
     }
   }
   if(!$existingGremlin){
     Write-Host 'Downloading and extracting official Joystick Gremlin R16.2 portable application (no separate setup EXE).'
     $zip=Get-ReleaseAsset 'WhiteMagic/JoystickGremlin' 'Release_16.2' '^Joystick\.Gremlin\.R16\.2\.zip$' $cache $false 'a8005ba0a296c40348b607d7a744bffba03e69758c2ace95602d3761f14814d3'
     $temp=Join-Path $root ('extract-'+[guid]::NewGuid().ToString('N'))
     try{
       Expand-Archive -LiteralPath $zip -DestinationPath $temp
       $found=@(Get-ChildItem -LiteralPath $temp -Filter joystick_gremlin.exe -Recurse -File)
       if($found.Count -ne 1){throw 'Unexpected Gremlin archive layout.'}
       Assert-GremlinFiles $found[0].FullName
       $relative=$found[0].FullName.Substring($temp.Length).TrimStart('\')
       if(Test-Path -LiteralPath $gremlinDir){
         $oldDir=Join-Path $root ('Gremlin-R16.2-incomplete-'+[guid]::NewGuid().ToString('N'))
         Move-Item -LiteralPath $gremlinDir -Destination $oldDir
         Write-Host "Preserved previous incomplete extraction: $oldDir"
       }
       Move-Item -LiteralPath $temp -Destination $gremlinDir
       $existingGremlin=Join-Path $gremlinDir $relative
     }finally{if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -Recurse -Force}}
   }else{Write-Host "Reusing verified existing Gremlin R16.2: $existingGremlin"}
   Assert-GremlinFiles $existingGremlin
   $state.gremlin=$existingGremlin;Save-State
 }
 Assert-GremlinFiles $state.gremlin
 Write-Host "Gremlin executable verified: $($state.gremlin)" -ForegroundColor Green

 # Both vendor applications require the Microsoft VC++ x64 runtime.
 if(!(Test-VCRuntime)){
   if((Read-Host 'Microsoft Visual C++ x64 runtime not detected. Type RUNTIME to install from Microsoft') -cne 'RUNTIME'){return}
   $runtimeExit=Install-VCRuntime $cache
   if($runtimeExit -in @(1641,3010)){Request-Reboot 'Microsoft runtime installed';return}
   if(!(Test-VCRuntime)){throw 'Microsoft runtime installation did not verify.'}
 }
 # Install vJoy including companion tools and verify before HidHide.
 $vjoy=Find-Tool (Get-VJoyToolPaths 'vJoyConfig.exe')
 $vjoyGui=Find-Tool (Get-VJoyToolPaths 'vJoyConf.exe')
 if(!$vjoy -or !$vjoyGui){
   if($state.hidStarted){throw 'Legacy setup already changed HidHide. Run the saved Rollback.cmd before changing driver software.'}
   $existing=@(Get-CimInstance Win32_PnPSignedDriver | Where-Object {$_.DeviceName -match '(?i)vJoy' })
   if($existing.Count){
     Write-Host ($existing | Select-Object DeviceName,DriverVersion,DriverProviderName | Format-Table | Out-String)
     Write-Warning 'A vJoy driver is already present but required companion tools are missing. Reinstallation may affect other vJoy applications. This installer will not silently downgrade or remove it.'
     if((Read-Host 'Type REINSTALL to run the recommended vendor installer, or Enter to stop') -cne 'REINSTALL'){return}
   } elseif($state.vjoyInstallAttempt){
     if((Read-Host 'Previous vJoy install did not verify. Type RETRY to rerun the official installer') -cne 'RETRY'){return}
   }
   Write-Host 'Installing Gremlin-recommended vJoy 2.1.9.1 with companion applications. Follow vendor prompts. Windows 11 driver compatibility must be verified locally.'
   $file=Get-ReleaseAsset 'jshafer817/vJoy' 'v2.1.9.1' '^vJoySetup\.exe$' $cache $true 'f103ced4e7ff7ccb49c8415a542c56768ed4da4fea252b8f4ffdac343074654a' 'Justin Shafer'
   $state.vjoyInstallAttempt=$true;Save-State
   [void](Install-Vendor $file (Get-VJoyInstallArgs))
   Request-Reboot 'vJoy installer finished; driver and tools verification pending';return
 }
 $state.vjoy=$vjoy;Save-State
 Write-Host "vJoy CLI: $vjoy"
 Write-Host "vJoy GUI: $vjoyGui"
 # Verify real vJoy status and existing device configurations before other dependency changes.
 $status=Run-Tool $vjoy @('-t')
 $report=Run-Tool $vjoy @('-t','-c','1','2')
 $status | Set-Content -LiteralPath (Join-Path $root 'vjoy-status-current.txt')
 $report | Set-Content -LiteralPath (Join-Path $root 'vjoy-config-current.txt')
 Write-Host "vJoy status report:`n$status"
 $recovery=Get-VJoyRecoveryAction $status $report @() $state.vjoyRepairAttempted $state.hidStarted
 if($recovery -ne 'NoRepair'){
   $diagnostic=Get-VJoyDiagnostic $root
   $recovery=Get-VJoyRecoveryAction $status $report $diagnostic.problemCodes $state.vjoyRepairAttempted $state.hidStarted
   switch($recovery){
     'RollbackFirst' {throw 'HidHide was previously configured. Use Rollback before repairing shared vJoy software.'}
     'Disabled' {throw 'Windows reports a disabled vJoy device (Code 22). Review Device Manager and enable it only if intended, then rerun Setup.'}
     'Blocked' {throw 'Windows reports a blocked or unverifiable vJoy driver (Code 48 or 52). Do not bypass protection. Send vjoy-driver-diagnostic.txt.'}
     'AlreadyAttempted' {throw 'Official vJoy repair already attempted but the driver remains unavailable. Send vjoy-driver-diagnostic.txt. No repeated reinstall.'}
     'OfferRepair' {
       Write-Warning 'The installed vJoy tools cannot access the driver. The official vendor installer may repair or replace the previous shared vJoy installation; other vJoy apps may be affected. No Windows security settings will be changed.'
       if((Read-Host 'Type REPAIR to run the verified official vJoy 2.1.9.1 installer, or Enter to stop') -cne 'REPAIR'){return}
       Backup-VJoyService $root
       $file=Get-ReleaseAsset 'jshafer817/vJoy' 'v2.1.9.1' '^vJoySetup\.exe$' $cache $true 'f103ced4e7ff7ccb49c8415a542c56768ed4da4fea252b8f4ffdac343074654a' 'Justin Shafer'
       $state.vjoyRepairAttempted=$true;Save-State
       [void](Install-Vendor $file (Get-VJoyInstallArgs))
       Request-Reboot 'vJoy repair installer finished; driver verification pending';return
     }
   }
 }
 foreach($id in 1,2){
   if((Get-VJoyStatus $status $id) -notin @('FREE','MISSING')){[void](Get-VJoyDiagnostic $root);throw "vJoy ID $id is unavailable or driver status is unknown. Check the log and close any vJoy client."}
 }
 $ok1=Test-VJoyReport $report 1 128;$ok2=Test-VJoyReport $report 2 127
 if(!$ok1 -or !$ok2){
   if($state.vjoyChanged){throw 'vJoy settings still do not match after reboot; use Rollback and saved reports. No repeated device recreation.'}
   $state.vjoyBefore=$report;$state.vjoyStatusBefore=$status
   $status|Set-Content -LiteralPath (Join-Path $root 'vjoy-status-before.txt')
   $report|Set-Content -LiteralPath (Join-Path $root 'vjoy-before.txt');Save-State
   Write-Host "Current vJoy configurations:`n$report"
   Write-Warning 'vJoy IDs 1/2 are shared Windows devices. Other device IDs will not be changed.'
   Write-Host 'Configuration step: both virtual controllers are required. This is ONE choice, not a choice between device 1 and 2.'
   if((Read-Host 'Type CONFIGURE to create/configure BOTH vJoy devices (1=128 buttons; 2=127); each gets eight axes and four continuous POVs, then restart') -cne 'CONFIGURE'){return}
   $state.vjoyChanged=$true;Save-State
   if(!$ok1){Write-Host (Run-Tool $vjoy (Get-VJoyArgs 1 128))}
   if(!$ok2){Write-Host (Run-Tool $vjoy (Get-VJoyArgs 2 127))}
   Request-Reboot 'vJoy configuration changed';return
 }
 Assert-VJoyReady $report $status
 Write-Host 'Verified both vJoy configurations and driver status.' -ForegroundColor Green
 $hid=Find-Tool (Get-HidPaths $env:ProgramFiles)
 if(!$hid){
   if($state.hidStarted){throw 'Previously configured HidHide CLI missing; use vendor repair before proceeding.'}
   if($state.hidInstallAttempt -and (Read-Host 'HidHide previously did not verify. Type RETRY to run vendor installer again') -cne 'RETRY'){return}
   Write-Host 'Installing official HidHide 1.5.230.'
   $file=Get-ReleaseAsset 'nefarius/HidHide' 'v1.5.230.0' '^HidHide_1\.5\.230_x64\.exe$' $cache $true 'f4bbbcb82e6258641b887c74bc81c4c5f66e4aa811808dfc304347687b7605f6' 'Nefarius Software Solutions'
   $state.hidInstallAttempt=$true;Save-State
   [void](Install-Vendor $file)
   Request-Reboot 'HidHide installer finished; verification pending';return
 }
 $state.hid=$hid;Save-State
 # Detect exact physical GUIDs, then deploy the author profile with the two local GUIDs.
 $probe=Get-Probe
 $preVisible=Run-Tool $probe @()
 if(@($preVisible -split '\r?\n'|Where-Object{$_ -match '(?i)vJoy Device'}).Count -ne 2){throw 'Expected exactly two visible vJoy devices before configuring HidHide. Check joy.cpl and existing HidHide settings.'}
 $cloak=(Run-Tool $hid @('--cloak-state')).Trim()
 if($cloak -notin @('--cloak-on','--cloak-off')){throw 'Unexpected HidHide cloak state.'}
 if((Run-Tool $hid @('--inv-state')).Trim() -ne '--inv-off'){throw 'HidHide inverse mode is enabled. Installer will not change shared polarity.'}
 if(!$state.hidStarted){
   $state.hidBefore=@(Get-HiddenPaths $hid);$state.appBefore=@(Get-AppPaths $hid);$state.cloakBefore=$cloak;Save-State
   $groups=(Run-Tool $hid @('--dev-gaming'))|ConvertFrom-Json
   $chosen=@()
   foreach($role in @('Left','Right')){
     $eligible=@(foreach($g in $groups){foreach($d in $g.devices){
       if($d.present -and $d.gamingDevice -and $d.deviceInstancePath -match '^HID\\' -and ((Get-Role $d.product) -eq $role -or (Get-Role $g.friendlyName) -eq $role)){$d.deviceInstancePath}
     }})
     $eligible=@($eligible|Select-Object -Unique)
     if($eligible.Count -ne 1){throw "HidHide could not uniquely identify $role VKB joystick HID endpoint. Found $($eligible.Count). No hiding changed."}
     $chosen+=$eligible[0]
   }
   if($chosen[0] -eq $chosen[1]){throw 'Duplicate HID endpoints.'}
   if($cloak -eq '--cloak-off' -and @($state.hidBefore|Where-Object{$_ -notin $chosen}).Count){throw 'Enabling cloak would affect other previously blacklisted devices. Stop; no shared settings changed.'}
   Write-Host "Left:  $($pair.Left.name) $($pair.Left.guid) `n       $($chosen[0])"
   Write-Host "Right: $($pair.Right.name) $($pair.Right.guid) `n       $($chosen[1])"
   if((Read-Host 'Confirm these two VKB devices only. Type VKB') -cne 'VKB'){return}
   Deploy-GamePresets
   Write-Host "Gremlin profile verified on disk: $($state.profile)" -ForegroundColor Green
   $state.addedDevices=@($chosen|Where-Object{$_ -notin $state.hidBefore})
   $state.addedApps=@($state.gremlin|Where-Object{$_ -notin $state.appBefore})
   $state.hidStarted=$true;Save-State
   foreach($a in $state.addedApps){Run-Tool $hid @('--app-reg',$a)|Out-Null}
   foreach($d in $state.addedDevices){Run-Tool $hid @('--dev-hide',$d)|Out-Null}
   Run-Tool $hid @('--cloak-on')|Out-Null
   Request-Reboot 'HidHide configured for the two VKBs';return
 }
 if((Run-Tool $hid @('--cloak-state')).Trim() -ne '--cloak-on'){throw 'HidHide cloak is not enabled. Run Rollback then repair.'}
 foreach($d in $state.addedDevices){if($d -notin @(Get-HiddenPaths $hid)){throw 'Expected VKB cloak entry missing.'}}
 if($state.gremlin -notin @(Get-AppPaths $hid)){throw 'Gremlin allow-list entry missing.'}
 if(!(Test-Path -LiteralPath $state.profile -PathType Leaf)){throw 'Gremlin profile missing; run Rollback before reconfiguring.'}
 Assert-LocalGremlinProfile $state.profile $state.profileLeft $state.profileRight
 if((Get-FileHash -LiteralPath $state.profile).Hash -ne $state.profileSha256){throw 'Installed Gremlin profile changed during setup.'}
 # Verify actual visibility from a normal DirectInput process; vJoy must remain visible.
 $visible=Run-Tool $probe @()
 if($visible -match '(?i)VKBsim\s+Gladiator\s+EVO'){throw 'At least one raw VKB remains visible. Setup is incomplete; use Rollback if needed.'}
 $vvisible=@($visible -split '\r?\n'|Where-Object{$_ -match '(?i)vJoy Device'})
 if($vvisible.Count -ne 2){throw "Expected two visible vJoy devices, found $($vvisible.Count). Other virtual devices are not modified."}
 Deploy-GamePresets
 $shell=New-Object -ComObject WScript.Shell
 foreach($entry in @(@('BlackReach HOSAS 0.6 - Gremlin','Launch.cmd'),@('BlackReach HOSAS 0.6 - Rollback','Rollback.cmd'),@('BlackReach HOSAS 0.6 - Binding Viewer','Binding-Viewer.html'),@('BlackReach HOSAS - Startup settings','Launch.cmd'))){
   $link=$shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) ($entry[0]+'.lnk')))
   $link.TargetPath=Join-Path $root $entry[1];$link.WorkingDirectory=$root
   $link.Arguments=if($entry[0] -eq 'BlackReach HOSAS - Startup settings'){'-ManageStartup'}else{''}
   $link.Save()
 }
 $state.completed=$false;Save-State
 Write-Host 'Deployment files verified. Launch and profile load check pending; no active Star Citizen XML changed.'
 Write-Host 'Starting Joystick Gremlin with the installed profile and requesting activation...'
 & (Join-Path $PSHOME 'powershell.exe') -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'Launch.ps1') -SetupCheck
 if($LASTEXITCODE -ne 0){$state.completed=$false;Save-State;throw 'Gremlin launch/profile load not verified. Close Gremlin, then rerun setup. Profile files are preserved.'}
 $state.completed=$true;Save-State
 if(Test-Path -LiteralPath $resume){Remove-Item -LiteralPath $resume}
 Write-Host 'Deployment complete: Gremlin profile loaded and three Star Citizen presets verified on disk. Activation and physical input testing are still required.' -ForegroundColor Green
 try{
   $choice=Read-Host 'Optional: start Gremlin at Windows sign-in (normal UAC approval required)? Type ON or OFF, or Enter to keep current setting'
   if($choice -in @('ON','OFF')){Set-GremlinStartup $root ($choice -eq 'ON')}
 }catch{Write-Warning "Startup preference not changed: $($_.Exception.Message)"}
 Write-Host 'Check that Gremlin is active, test both virtual sticks in joy.cpl, then import Clear followed by Standard in SC. Precision is optional.'
 if((Read-Host 'Open the dual-stick binding guide now? [Y/n]') -ne 'n'){try{Start-Process -FilePath (Join-Path $root 'Binding-Viewer.html')}catch{Write-Warning 'Open Binding Viewer from the desktop instead.'}}
} catch {
 Write-Host $_.Exception.Message -ForegroundColor Red
 Write-Host $_.ScriptStackTrace
 Write-Host "Progress and rollback tools: $root. Log: $log. Do not play until setup completes."
 exit 1
} finally { if($log){try{Stop-Transcript | Out-Null}catch{}} }

