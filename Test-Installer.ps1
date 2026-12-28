# No driver, HID or game modifications. Windows PowerShell 5.1 static and fixture tests.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'InstallerCore.ps1')
foreach($file in Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*.ps1' -File){
 $tokens=$null;$errors=$null
 [void][System.Management.Automation.Language.Parser]::ParseFile($file.FullName,[ref]$tokens,[ref]$errors)
 if($errors.Count){throw "Syntax error in $($file.Name): $($errors -join '; ')"}
}
# Pure launch argument and startup ownership checks (no process or shortcut changes).
if((Get-GremlinLaunchArgs 'C:\Example Folder\profile.xml') -cne '--profile "C:\Example Folder\profile.xml" --enable'){throw 'Gremlin launch flags invalid'}
$rejected=$false;try{Get-GremlinLaunchArgs 'invalid"profile' | Out-Null}catch{$rejected=$true}
if(!$rejected){throw 'Invalid launch argument accepted'}
if(!(Test-GremlinStartupOwner 'C:\Example Folder\Launch.cmd' 'C:\Example Folder') -or (Test-GremlinStartupOwner 'C:\Other\Launch.cmd' 'C:\Example Folder')){throw 'Startup ownership check failed'}
if(!(Test-VJoyReport 'vJoyConfig 1 -f -a X Y Z Rx Ry Rz Sl0 Sl1 -b 128 -p 4' 1 128)){throw 'vJoy config test failed'}
if(Test-VJoyReport 'vJoyConfig 2 -f -a X Y Z Rx Ry Rz Sl0 Sl1 -b 128 -p 4' 2 127){throw 'vJoy mismatch not detected'}
if(Test-VJoyReport 'vJoyConfig 1 -f -a X Y Z Rx Ry Rz Sl0 Sl1 -b 128 -s 4' 1 128){throw 'POV mismatch not detected'}
$status="Device 1:`tStatus: FREE`nDevice 2:`tStatus: FREE`nDevice 3:`tStatus: MISSING"
$report="vJoyConfig 1 -f -a X Y Z Rx Ry Rz Sl0 Sl1 -b 128 -p 4`nvJoyConfig 2 -f -a X Y Z Rx Ry Rz Sl0 Sl1 -b 127 -p 4"
Assert-VJoyReady $report $status
$missing="`nvJoy driver is not installed or disabled`n"
if((Get-VJoyRecoveryAction $missing $missing) -ne 'OfferRepair'){throw 'Exact field failure did not offer repair'}
if((Get-VJoyRecoveryAction $missing $missing @(22)) -ne 'Disabled'){throw 'Disabled driver should not be reinstalled'}
if((Get-VJoyRecoveryAction $missing $missing @(52)) -ne 'Blocked' -or (Get-VJoyRecoveryAction $missing $missing @(48)) -ne 'Blocked'){throw 'Windows-blocked driver should not be reinstalled'}
if((Get-VJoyRecoveryAction $missing $missing @() $true) -ne 'AlreadyAttempted'){throw 'Repeated repair allowed'}
if((Get-VJoyRecoveryAction $missing $missing @() $false $true) -ne 'RollbackFirst'){throw 'Repair allowed with active cloak'}
if((Get-VJoyRecoveryAction $status $report) -ne 'NoRepair'){throw 'Unexpected repair of working driver'}
if((Get-VJoyRecoveryAction 'Unrecognised status' 'Unrecognised report') -ne 'NoRepair'){throw 'Unknown output must not trigger repair'}
if((Get-VJoyStatus $status 3) -ne 'MISSING' -or (Get-VJoyStatus 'vJoy driver is not installed or disabled' 1) -ne 'UNKNOWN'){throw 'Status parsing failed'}
$rejected=$false;try{Assert-VJoyReady $report ($status -replace 'Device 2:\tStatus: FREE','Device 2: Status: BUSY')}catch{$rejected=$true}
if(!$rejected){throw 'Busy vJoy was accepted'}
if(!(Test-GremlinWindowProfile 'C:/Users/Test/Joystick Gremlin/BlackReach HOSAS/BlackReach-Gremlin-06.xml' 'C:\Users\Test\Joystick Gremlin\BlackReach HOSAS\BlackReach-Gremlin-06.xml')){throw 'Expected profile window title not matched'}
if((Test-GremlinWindowProfile 'Joystick Gremlin' 'C:\Users\Test\profile.xml') -or (Test-GremlinWindowProfile 'C:\Other\profile.xml' 'C:\Users\Test\profile.xml')){throw 'Unloaded or other profile was accepted'}
if(Find-VerifiedGremlin @('C:\Nonexistent\joystick_gremlin.exe')){throw 'Missing Gremlin binary accepted'}
if((Get-VJoyInstallArgs) -notcontains '/COMPONENTS=Apps,Apps\vJoyConf,Apps\vJoyMon,Apps\vJoyFeeder,Apps\vJoyList'){throw 'Companion application install args missing'}
if((Get-HidPaths 'C:\Program Files') -notcontains 'C:\Program Files\Nefarius Software Solutions\HidHide\x64\HidHideCLI.exe'){throw 'Legacy HidHide path missing'}
if((Get-Role ' VKBsim Gladiator EVO  OT L  ') -ne 'Left' -or (Get-Role 'Steam Controller') -ne ''){throw 'Physical role detection failed'}
$dir=Join-Path $env:TEMP ('BlackReach-test-'+[guid]::NewGuid().ToString('N'));New-Item -ItemType Directory -Path $dir|Out-Null
try{
 $manifest=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'source-manifest.json') -Raw|ConvertFrom-Json
 foreach($f in $manifest.files){
   $dst=Join-Path $dir $f.name
   $url="https://raw.githubusercontent.com/$($manifest.repository)/$($manifest.commit)/"+[Uri]::EscapeDataString($f.name)
   $tmpFile=Join-Path $dir ('download-'+[guid]::NewGuid().ToString('N')+'.tmp')
   Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $tmpFile
   Move-Item -LiteralPath $tmpFile -Destination $dst
   if((Get-FileHash -LiteralPath $dst).Hash -ne $f.sha256){throw 'Pinned fixture hash mismatch'}
 }
 Bind-DeviceGuids (Join-Path $dir $manifest.files[0].name) (Join-Path $dir 'local.xml') '11111111-1111-1111-1111-111111111111' '22222222-2222-2222-2222-222222222222'
 [xml]$a=Get-Content -LiteralPath (Join-Path $dir $manifest.files[0].name) -Raw
 [xml]$b=Get-Content -LiteralPath (Join-Path $dir 'local.xml') -Raw
 if($a.SelectSingleNode('/profile/library').OuterXml -cne $b.SelectSingleNode('/profile/library').OuterXml){throw 'Unexpected alteration of Gremlin action library'}
 # User-visible profile deployment must work with no Gremlin executable, vJoy or HidHide installed.
 $fakeHome=Join-Path $dir 'fake-user'
 $target=Get-GremlinProfilePath $fakeHome
 $backup=Join-Path $dir 'profile-backups'
 $left='11111111-1111-1111-1111-111111111111';$right='22222222-2222-2222-2222-222222222222'
 $source=Join-Path $dir $manifest.files[0].name
 $first=Install-VerifiedGremlinProfile $source $target $left $right $backup
 Assert-LocalGremlinProfile $target $left $right
 if($first -ne (Get-FileHash -LiteralPath $target).Hash){throw 'Profile file verification failed'}
 $second=Install-VerifiedGremlinProfile $source $target $left $right $backup
 if($first -ne $second -or (Test-Path -LiteralPath $backup)){throw 'Repeat profile deployment was not idempotent'}
 Remove-Item -LiteralPath $target
 $repaired=Install-VerifiedGremlinProfile $source $target $left $right $backup
 if($repaired -ne $first){throw 'Missing profile was not repaired'}
 'User-modified profile' | Set-Content -LiteralPath $target
 $customHash=(Get-FileHash -LiteralPath $target).Hash
 $rejected=$false;try{Install-VerifiedGremlinProfile $source $target $left $right $backup | Out-Null}catch{if($_.Exception.Message -like 'PROFILE_CONFLICT:*'){$rejected=$true}else{throw}}
 if(!$rejected -or (Get-FileHash -LiteralPath $target).Hash -ne $customHash){throw 'Profile conflict not preserved'}
 $repaired=Install-VerifiedGremlinProfile $source $target $left $right $backup $true
 $backups=@(Get-ChildItem -LiteralPath $backup -File)
 if($backups.Count -ne 1 -or (Get-FileHash -LiteralPath $backups[0].FullName).Hash -ne $customHash -or $repaired -ne $first){throw 'Profile repair backup or replacement failed'}
 $rejected=$false;try{Assert-LocalGremlinProfile $target $right $left}catch{$rejected=$true}
 if(!$rejected){throw 'Swapped physical roles accepted'}
 Make-Preset (Join-Path $dir $manifest.files[1].name) (Join-Path $dir 'standard.xml') 'BlackReach_Standard' 438
 Make-Preset (Join-Path $dir $manifest.files[1].name) (Join-Path $dir 'precision.xml') 'BlackReach_Precision' 438 $true
 Make-Preset (Join-Path $dir $manifest.files[2].name) (Join-Path $dir 'clear.xml') 'BlackReach_Clear' 272
 [xml]$precision=Get-Content -LiteralPath (Join-Path $dir 'precision.xml') -Raw
 if(@($precision.SelectNodes('/ActionMaps/deviceoptions/option[@deadzone="0.02"]')).Count -ne 2){throw 'Precision option test failed'}
 # Exercise exact deploy helper in a temporary fake game folder; active XML must never change.
 $presets=Join-Path $dir 'presets';New-Item -ItemType Directory -Path $presets|Out-Null
 $names=@('layout_BlackReach_Gremlin_06_Clear_exported.xml','layout_BlackReach_Gremlin_06_Standard_exported.xml','layout_BlackReach_Gremlin_06_Precision_exported.xml')
 $sources=@('clear.xml','standard.xml','precision.xml')
 foreach($i in 0..2){Copy-Item -LiteralPath (Join-Path $dir $sources[$i]) -Destination (Join-Path $presets $names[$i])}
 $maps=Join-Path $dir 'fakeLIVE\USER\Client\0\Controls\Mappings'
 $active=Join-Path $dir 'actionmaps.xml';'Existing unrelated active binds'|Set-Content -LiteralPath $active
 $activeHash=(Get-FileHash -LiteralPath $active).Hash
 Copy-VerifiedPresets $presets $maps
 Copy-VerifiedPresets $presets $maps
 foreach($name in $names){if((Get-FileHash -LiteralPath (Join-Path $maps $name)).Hash -ne (Get-FileHash -LiteralPath (Join-Path $presets $name)).Hash){throw 'Game deployment mismatch'}}
 'Conflicting existing custom preset'|Set-Content -LiteralPath (Join-Path $maps $names[0])
 $conflict=(Get-FileHash -LiteralPath (Join-Path $maps $names[0])).Hash
 $rejected=$false;try{Copy-VerifiedPresets $presets $maps}catch{$rejected=$true}
 if(!$rejected -or (Get-FileHash -LiteralPath (Join-Path $maps $names[0])).Hash -ne $conflict -or (Get-FileHash -LiteralPath $active).Hash -ne $activeHash){throw 'Existing mapping was overwritten'}
 # Explicit current-name conflict repair: original must be backed up before replacement.
 $conflicts=@(Get-ScPresetConflicts $presets $maps)
 if($conflicts.Count -ne 1 -or $conflicts[0].Hash -ne $conflict){throw 'Current-name conflict not detected'}
 $archiveRoot=Join-Path $dir 'SC-Mapping-Backups'
 $restoreBatch=Archive-ScMappingFiles $conflicts $maps $archiveRoot
 if((Get-FileHash -LiteralPath (Join-Path $restoreBatch $names[0])).Hash -ne $conflict){throw 'Current-name conflict backup not verified'}
 Copy-VerifiedPresets $presets $maps
 # Real profile fixtures: exact copy, same-name modified export, obsolete v0.5,
 # unrelated unique third-party profile, invalid XML and active settings.
 $copy=Join-Path $maps 'layout_BlackReach_Gremlin_06_Standard_exported (1).xml'
 Copy-Item -LiteralPath (Join-Path $maps $names[1]) -Destination $copy
 $modified=Join-Path $maps 'layout_BlackReach_Gremlin_06_Standard_exported - Copy.xml'
 [xml]$custom=Get-Content -LiteralPath (Join-Path $maps $names[1]) -Raw
 $custom.DocumentElement.SetAttribute('testCustom','retained in backup')
 $custom.Save($modified)
 $old=Join-Path $maps 'layout_BlackReach_Gremlin_05_Layout_exported.xml'
 Make-Preset (Join-Path $dir $manifest.files[1].name) $old 'BlackReach_Gremlin_05_Layout' 438
 $unrelated=Join-Path $maps 'layout_External_ unique_exported.xml'
 Make-Preset (Join-Path $dir $manifest.files[1].name) $unrelated 'External_Unique' 438
 $invalid=Join-Path $maps 'layout_unknown_invalid.xml'
 'Not an ActionMaps document' | Set-Content -LiteralPath $invalid
 $plan=@(Get-ScCleanupPlan $presets $maps)
 if($plan.Count -ne 3){throw "Unexpected cleanup candidate count: $($plan.Count)"}
 $safe=@($plan | Where-Object {!$_.Review});$review=@($plan | Where-Object {$_.Review})
 if($safe.Count -ne 1 -or $safe[0].Path -ne $copy -or $safe[0].Keep -ne (Join-Path $maps $names[1]) -or $review.Count -ne 2){throw ('Cleanup plan classification incorrect: '+(ConvertTo-Json -InputObject $plan -Depth 4 -Compress))}
 $changed=@($safe | ForEach-Object {[pscustomobject]@{Path=$_.Path;Name=$_.Name;Hash=('0'*64);Reason=$_.Reason;Keep=$_.Keep}})
 $rejected=$false;try{Archive-ScMappingFiles $changed $maps $archiveRoot | Out-Null}catch{$rejected=$true}
 if(!$rejected -or !(Test-Path -LiteralPath $copy)){throw 'Changed mapping accepted'}
 $batch=Archive-ScMappingFiles $safe $maps $archiveRoot
 if((Test-Path -LiteralPath $copy) -or !(Test-Path -LiteralPath $modified) -or !(Test-Path -LiteralPath $old) -or (Get-FileHash -LiteralPath (Join-Path $batch ([IO.Path]::GetFileName($copy)))).Hash -ne $safe[0].Hash){throw 'Safe cleanup altered reviewed files or backup failed'}
 $reviewBatch=Archive-ScMappingFiles $review $maps $archiveRoot
 $records=Get-Content -LiteralPath (Join-Path $reviewBatch 'manifest.json') -Raw | ConvertFrom-Json
 if(@($records).Count -ne 2){throw 'Restore manifest missing records'}
 foreach($record in $records){
   if((Test-Path -LiteralPath $record.OriginalPath) -or (Get-FileHash -LiteralPath $record.BackupPath).Hash -ne $record.SHA256){throw 'Reviewed archive failed'}
 }
 if(@(Get-ScCleanupPlan $presets $maps).Count -ne 0 -or !(Test-Path -LiteralPath $unrelated) -or !(Test-Path -LiteralPath $invalid) -or (Get-FileHash -LiteralPath $active).Hash -ne $activeHash){throw 'Cleanup not idempotent or unrelated mapping changed'}
 foreach($name in $names){if((Get-FileHash -LiteralPath (Join-Path $maps $name)).Hash -ne (Get-FileHash -LiteralPath (Join-Path $presets $name)).Hash){throw 'Cleanup damaged current preset'}}
 # External profile duplicate identities: canonical filename wins even if another export is newer.
 $externalName='layout_External_Unique_exported.xml'
 Copy-Item -LiteralPath $unrelated -Destination (Join-Path $maps $externalName)
 $externalPlan=@(Get-ScCleanupPlan $presets $maps)
 if($externalPlan.Count -ne 1 -or $externalPlan[0].Review -or $externalPlan[0].Keep -ne (Join-Path $maps $externalName)){throw 'External duplicate keeper incorrect'}
 # Fetch the real vendor artifacts; verify pinned digest and Authenticode on Windows.
 # Never execute a vendor installer or alter drivers in CI.
 $vj=Get-ReleaseAsset 'jshafer817/vJoy' 'v2.1.9.1' '^vJoySetup\.exe$' $dir $true 'f103ced4e7ff7ccb49c8415a542c56768ed4da4fea252b8f4ffdac343074654a' 'Justin Shafer'
 $hh=Get-ReleaseAsset 'nefarius/HidHide' 'v1.5.230.0' '^HidHide_1\.5\.230_x64\.exe$' $dir $true 'f4bbbcb82e6258641b887c74bc81c4c5f66e4aa811808dfc304347687b7605f6' 'Nefarius Software Solutions'
 $gz=Get-ReleaseAsset 'WhiteMagic/JoystickGremlin' 'Release_16.2' '^Joystick\.Gremlin\.R16\.2\.zip$' $dir $false 'a8005ba0a296c40348b607d7a744bffba03e69758c2ace95602d3761f14814d3'
 $extract=Join-Path $dir 'Gremlin';Expand-Archive -LiteralPath $gz -DestinationPath $extract
 $ge=@(Get-ChildItem -LiteralPath $extract -Recurse -Filter joystick_gremlin.exe -File)
 if($ge.Count -ne 1){throw 'Gremlin archive layout changed'}
 Assert-GremlinFiles $ge[0].FullName
 if((Find-VerifiedGremlin @('C:\Nonexistent\joystick_gremlin.exe',$ge[0].FullName)) -ne $ge[0].FullName){throw 'Existing portable Gremlin detection failed'}
 # Compile the device probe but do not access hardware.
 Add-Type -TypeDefinition (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'DeviceProbe.cs') -Raw) -Language CSharp -OutputAssembly (Join-Path $dir 'probe.exe') -OutputType ConsoleApplication
 Write-Host 'PASS: syntax; vJoy status/config; pinned official vendor artifacts/signatures; Gremlin archive and existing executable reuse; GUID substitution; independent profile deployment, missing-file repair, conflict preservation, backup replacement and exact window-title match; isolated presets; repeatable and conflict-safe game deployment; precision delta; verified duplicate/superseded profile backup, different-content review, active XML and unrelated profile protection, canonical retention and repeat cleanup; device probe compiled. No live driver or hardware test.'
}finally{Remove-Item -LiteralPath $dir -Recurse -Force}

