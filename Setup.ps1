# Integrated Windows x64 online installer; normal UAC, no firmware changes.
$ErrorActionPreference='Stop'
$principal=New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if(!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){
 Start-Process -FilePath (Join-Path $PSHOME 'powershell.exe') -Verb RunAs -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -File "'+$PSCommandPath+'"') -Wait
 return
}
. (Join-Path $PSScriptRoot 'InstallerCore.ps1')
$root=Join-Path $env:LOCALAPPDATA 'BlackReach-HOSAS\Gremlin-0.6'
$statePath=Join-Path $root 'state.json'
function Save-State { $state | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath "$statePath.tmp" -Encoding UTF8; Move-Item -LiteralPath "$statePath.tmp" -Destination $statePath -Force }
function Boot-Stamp { (Get-CimInstance Win32_OperatingSystem).LastBootUpTime.ToUniversalTime().ToString('o') }
function Request-Reboot([string]$reason){
 $state.reboot=Boot-Stamp; Save-State
 Write-Host "$reason. Restart Windows, reconnect both sticks, and run Setup.cmd again. Progress is saved." -ForegroundColor Yellow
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
 Require-Closed
 if(![Environment]::Is64BitOperatingSystem -or ![Environment]::Is64BitProcess){throw 'Use Windows 10/11 x64 PowerShell.'}
 [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
 New-Item -ItemType Directory -Path $root -Force|Out-Null
 $cache=Join-Path $root 'downloads'; New-Item -ItemType Directory -Path $cache -Force|Out-Null
 if(Test-Path -LiteralPath $statePath){$state=Get-Content -LiteralPath $statePath -Raw|ConvertFrom-Json}
 else {
   $state=[pscustomobject]@{version='0.6';reboot='';live='';gremlin='';vjoy='';hid='';vjoyBefore='';vjoyStatusBefore='';vjoyChanged=$false;vjoyInstallAttempt=$false;hidInstallAttempt=$false;hidStarted=$false;hidBefore=@();appBefore=@();cloakBefore='';addedDevices=@();addedApps=@();profile='';backup='';completed=$false}
   Write-Host 'BlackReach HOSAS Advanced Installer - Gremlin Edition 0.6 RC' -ForegroundColor Cyan
   Write-Host 'Will download official releases, install missing drivers, configure vJoy #1/#2, hide ONLY your two VKBs, prepare SC profiles and create launch/rollback shortcuts. Existing reWASD and keyboard/mouse mappings remain untouched.'
   if((Read-Host 'Type INSTALL to begin') -cne 'INSTALL'){return}
   Save-State
 }
 if($state.reboot){
   if($state.reboot -eq (Boot-Stamp)){Write-Host 'A Windows restart is still required. Rerun Setup.cmd after restarting.';return}
   $state.reboot='';Save-State
 }
 if($state.completed){
   Write-Host "Already installed: $root. Use Launch Gremlin or Rollback. To repair, first run Rollback."
   return
 }
 # Save the rollback tools before any driver modifications.
 foreach($f in @('Setup.ps1','Setup.cmd','DeviceProbe.cs','source-manifest.json','InstallerCore.ps1','Rollback.ps1','Rollback.cmd','Launch.ps1','Launch.cmd','Binding-Viewer.html','COMPARE.md','README.md')){
   $from=Join-Path $PSScriptRoot $f;$to=Join-Path $root $f
   if($from -ne $to){Copy-Item -LiteralPath $from -Destination $to -Force}
 }
 $desktop=[Environment]::GetFolderPath('Desktop')
 $resume=Join-Path $desktop 'BlackReach HOSAS 0.6 - Continue setup.lnk'
 $shell=New-Object -ComObject WScript.Shell
 $link=$shell.CreateShortcut($resume);$link.TargetPath=Join-Path $root 'Setup.cmd';$link.WorkingDirectory=$root;$link.Save()
 if(!$state.live){
   $candidates=@(foreach($drive in Get-PSDrive -PSProvider FileSystem){foreach($rel in @('Program Files\Roberts Space Industries\StarCitizen\LIVE','Roberts Space Industries\StarCitizen\LIVE','StarCitizen\LIVE','Games\StarCitizen\LIVE','Games\Roberts Space Industries\StarCitizen\LIVE')){ $p=Join-Path $drive.Root $rel;if(Test-Path -LiteralPath (Join-Path $p 'Bin64\StarCitizen.exe')){$p}}})
   if($candidates.Count -eq 1 -and (Read-Host "Use $($candidates[0])? [Y/n]") -ne 'n'){$state.live=$candidates[0]}
   else{$state.live=(Read-Host 'Path to StarCitizen LIVE folder').Trim('"')}
   if(!(Test-Path -LiteralPath (Join-Path $state.live 'Bin64\StarCitizen.exe') -PathType Leaf)){throw 'Invalid LIVE folder.'}
   Save-State
 }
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
 # Install vJoy, then HidHide; no forced upgrade of installed software.
 $vjoy=Find-Tool @((Join-Path $env:ProgramFiles 'vJoy\x64\vJoyConfig.exe'),(Join-Path $env:ProgramFiles 'vJoy\vJoyConfig.exe'))
 if(!$vjoy){
   if($state.vjoyInstallAttempt){throw 'vJoy installer previously ran but vJoyConfig was not found. Check installation before retrying.'}
   Write-Host 'Installing official vJoy 2.2.2.0. Follow the vendor installer prompts.'
   $file=Get-ReleaseAsset 'BrunnerInnovation/vJoy' 'v2.2.2.0' '^vJoySetup_v2\.2\.2\.0_Win10_Win11\.exe$' $cache $true
   $state.vjoyInstallAttempt=$true;Save-State;Install-Vendor $file;Request-Reboot 'vJoy installed';return
 }
 $state.vjoy=$vjoy;Save-State
 $hid=Find-Tool @((Join-Path $env:ProgramFiles 'Nefarius Software Solutions\HidHide\HidHideCLI.exe'),(Join-Path $env:ProgramFiles 'HidHide\HidHideCLI.exe'))
 if(!$hid){
   if($state.hidInstallAttempt){throw 'HidHide installer previously ran but its CLI was not found. Check installation before retrying.'}
   Write-Host 'Installing official HidHide 1.5.230. Follow the vendor installer prompts.'
   $file=Get-ReleaseAsset 'nefarius/HidHide' 'v1.5.230.0' '^HidHide_1\.5\.230_x64\.exe$' $cache $true
   $state.hidInstallAttempt=$true;Save-State;Install-Vendor $file;Request-Reboot 'HidHide installed';return
 }
 $state.hid=$hid;Save-State
 # R16.2 is author-recommended and fixes R16 macro sequencing; use dedicated copy.
 $gremlinDir=Join-Path $root 'Gremlin-R16.2'
 if(!$state.gremlin -or !(Test-Path -LiteralPath $state.gremlin)){
   if(!(Test-Path -LiteralPath $gremlinDir)){
     $zip=Get-ReleaseAsset 'WhiteMagic/JoystickGremlin' 'Release_16.2' '^Joystick\.Gremlin\.R16\.2\.zip$' $cache $false
     $temp=Join-Path $root ('extract-'+[guid]::NewGuid().ToString('N'))
     Expand-Archive -LiteralPath $zip -DestinationPath $temp
     $found=@(Get-ChildItem -LiteralPath $temp -Filter joystick_gremlin.exe -Recurse -File)
     if($found.Count -ne 1){throw 'Unexpected Gremlin archive layout.'}
     Move-Item -LiteralPath $temp -Destination $gremlinDir
   }
   $found=@(Get-ChildItem -LiteralPath $gremlinDir -Filter joystick_gremlin.exe -Recurse -File)
   if($found.Count -ne 1){throw 'Could not locate dedicated Gremlin executable.'}
   $state.gremlin=$found[0].FullName;Save-State
 }
 # vJoy preflight. Never silently modify existing shared devices.
 $report=Run-Tool $vjoy @('-t','-c','1','2')
 $ok1=Test-VJoyReport $report 1 128;$ok2=Test-VJoyReport $report 2 127
 if(!$ok1 -or !$ok2){
   if($state.vjoyChanged){throw 'vJoy settings still do not match after the reboot. Please use the saved report and Rollback rather than repeatedly recreating devices.'}
   if(!$state.vjoyChanged){
     $state.vjoyBefore=$report; $state.vjoyStatusBefore=Run-Tool $vjoy @('-t'); $state.vjoyStatusBefore|Set-Content -LiteralPath (Join-Path $root 'vjoy-status-before.txt'); $report|Set-Content -LiteralPath (Join-Path $root 'vjoy-before.txt');Save-State
     Write-Host "Current vJoy configurations:`n$report"
     Write-Host 'vJoy IDs 1 and 2 are shared Windows devices. Changing them may affect other vJoy-based software. Other device IDs will not be touched.'
     if((Read-Host 'Type CONFIGURE to set 1=128 buttons, 2=127 buttons, eight axes and four continuous POVs') -cne 'CONFIGURE'){return}
     $state.vjoyChanged=$true;Save-State
   }
   if(!$ok1){Write-Host (Run-Tool $vjoy (Get-VJoyArgs 1 128))}
   if(!$ok2){Write-Host (Run-Tool $vjoy (Get-VJoyArgs 2 127))}
   Request-Reboot 'vJoy configuration changed';return
 }
 Write-Host 'Verified both vJoy configurations.' -ForegroundColor Green
 # Detect exact physical GUIDs, then deploy the author profile with the two local GUIDs.
 $probe=Get-Probe
 $cloak=(Run-Tool $hid @('--cloak-state')).Trim()
 if((Run-Tool $hid @('--inv-state')).Trim() -ne '--inv-off'){throw 'HidHide inverse mode is enabled. Installer will not change shared polarity.'}
 if(!$state.hidStarted){
   $state.hidBefore=@(Get-HiddenPaths $hid);$state.appBefore=@(Get-AppPaths $hid);$state.cloakBefore=$cloak;Save-State
   # Probe must see physical sticks even if already cloaked; dedicated helper only, not PowerShell.
   $probeAdded=$false
   try{
     if($cloak -eq '--cloak-on' -and $probe -notin $state.appBefore){
       Run-Tool $hid @('--app-reg',$probe)|Out-Null;$probeAdded=$true
     }
     $pair=Select-Physical $probe
   }finally{if($probeAdded){Run-Tool $hid @('--app-unreg',$probe)|Out-Null}}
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
   $state.profile=Join-Path $root 'BlackReach-Gremlin-06.xml'
   Bind-DeviceGuids (Join-Path $src $manifest.files[0].name) $state.profile $pair.Left.guid $pair.Right.guid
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
 # Verify actual visibility from a normal DirectInput process; vJoy must remain visible.
 $visible=Run-Tool $probe @()
 if($visible -match '(?i)VKBsim\s+Gladiator\s+EVO'){throw 'At least one raw VKB remains visible. No game files copied.'}
 $vvisible=@($visible -split '\r?\n'|Where-Object{$_ -match '(?i)vJoy Device'})
 if($vvisible.Count -ne 2){throw "Expected two visible vJoy devices, found $($vvisible.Count). Other virtual devices are not modified."}
 # Three new game presets; baseline matches the author, precision is optional.
 $maps=Join-Path $state.live 'USER\Client\0\Controls\Mappings'
 $active=Join-Path $state.live 'USER\Client\0\Profiles\default\actionmaps.xml'
 $presetDir=Join-Path $root 'presets';New-Item -ItemType Directory -Path $presetDir -Force|Out-Null
 $base=Join-Path $src $manifest.files[1].name;$clear=Join-Path $src $manifest.files[2].name
 Make-Preset $clear (Join-Path $presetDir 'layout_BlackReach_Gremlin_06_Clear_exported.xml') 'BlackReach_Gremlin_06_Clear' 272
 Make-Preset $base (Join-Path $presetDir 'layout_BlackReach_Gremlin_06_Standard_exported.xml') 'BlackReach_Gremlin_06_Standard' 438
 Make-Preset $base (Join-Path $presetDir 'layout_BlackReach_Gremlin_06_Precision_exported.xml') 'BlackReach_Gremlin_06_Precision' 438 $true
 $files=@(Get-ChildItem -LiteralPath $presetDir -Filter '*.xml' -File)
 foreach($file in $files){$dst=Join-Path $maps $file.Name;if((Test-Path -LiteralPath $dst) -and ((Get-FileHash -LiteralPath $dst).Hash -ne (Get-FileHash -LiteralPath $file.FullName).Hash)){throw "Existing different preset: $dst"}}
 Require-Closed
 $backup=Join-Path $root ('backup-'+(Get-Date -Format 'yyyyMMdd-HHmmssfff'))
 New-Item -ItemType Directory -Path $maps,$backup -Force|Out-Null
 if(Test-Path -LiteralPath $active){$b=Join-Path $backup 'actionmaps-before.xml';Copy-Item -LiteralPath $active -Destination $b;if((Get-FileHash -LiteralPath $b).Hash -ne (Get-FileHash -LiteralPath $active).Hash){throw 'Game profile backup failed.'}}
 $settings=Join-Path $env:USERPROFILE 'Joystick Gremlin\configuration.json'
 if(Test-Path -LiteralPath $settings){Copy-Item -LiteralPath $settings -Destination (Join-Path $backup 'gremlin-configuration-before.json')}
 $state.backup=$backup;Save-State
 foreach($file in $files){$dst=Join-Path $maps $file.Name;if(!(Test-Path -LiteralPath $dst)){Copy-Item -LiteralPath $file.FullName -Destination $dst};if((Get-FileHash -LiteralPath $dst).Hash -ne (Get-FileHash -LiteralPath $file.FullName).Hash){throw "Preset copy failed: $dst"}}
 $shell=New-Object -ComObject WScript.Shell
 foreach($entry in @(@('BlackReach HOSAS 0.6 - Gremlin','Launch.cmd'),@('BlackReach HOSAS 0.6 - Rollback','Rollback.cmd'),@('BlackReach HOSAS 0.6 - Binding Viewer','Binding-Viewer.html'))){
   $link=$shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) ($entry[0]+'.lnk')))
   $link.TargetPath=Join-Path $root $entry[1];$link.WorkingDirectory=$root;$link.Save()
 }
 $state.completed=$true;Save-State
 if(Test-Path -LiteralPath $resume){Remove-Item -LiteralPath $resume}
 Write-Host 'Installation complete. Gremlin profile ready; no active Star Citizen XML changed.' -ForegroundColor Green
 Write-Host 'Launch Gremlin from the desktop, test the virtual sticks in joy.cpl, then import Clear followed by Standard in SC. Precision is optional.'
 Start-Process -FilePath (Join-Path $root 'Binding-Viewer.html')
} catch {
 Write-Host $_.Exception.Message -ForegroundColor Red
 Write-Host "Progress and rollback tools: $root. Do not play until setup completes."
 exit 1
}
