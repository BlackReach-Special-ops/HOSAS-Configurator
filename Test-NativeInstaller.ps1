param([switch]$Offline)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'DependencyCore.ps1')
foreach($file in Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*.ps1' -File){
 $tokens=$null;$errors=$null
 [void][System.Management.Automation.Language.Parser]::ParseFile($file.FullName,[ref]$tokens,[ref]$errors)
 if($errors.Count){throw "Syntax error: $($file.Name) $($errors -join '; ')"}
}
$r="vJoyConfig 1 -f -a X Y Z Rx Ry Rz Sl0 Sl1 -b 128 -p 4`nvJoyConfig 2 -f -a X Y Z -b 127"
if(!(Test-NativeVJoyReport $r 1 64) -or !(Test-NativeVJoyReport $r 2 127)){throw 'Compatible vJoy rejected'}
if(Test-NativeVJoyReport 'vJoyConfig 2 -f -a X Y Z -b 126' 2 127){throw 'PTT button requirement not enforced'}
if(Test-NativeVJoyReport 'vJoyConfig 2 -f -a X Z -b 127' 2 127){throw 'Missing axis accepted'}
if(Test-NativeVJoyReport ($r+"`n"+$r) 2 127){throw 'Ambiguous vJoy report accepted'}
if((Get-GremlinLaunchArgs 'C:\Example Folder\profile.xml') -cne '--profile "C:\Example Folder\profile.xml" --enable'){throw 'Gremlin argument quoting failed'}
$missing='vJoy driver is not installed or disabled'
if((Get-VJoyRecoveryAction $missing $missing @()) -ne 'OfferRepair' -or (Get-VJoyRecoveryAction $missing $missing @(52)) -ne 'Blocked' -or (Get-VJoyRecoveryAction $missing $missing @() $false $true) -ne 'RollbackFirst'){throw 'Driver repair policy invalid'}
if((Get-Role 'VKBsim Gladiator EVO OT L') -ne 'Left' -or (Get-Role 'VKBsim Gladiator EVO R') -ne 'Right' -or (Get-Role 'Steam Controller') -ne ''){throw 'Device role check failed'}
if(!$Offline){
 $dir=Join-Path $env:TEMP ('BlackReach-native-test-'+[guid]::NewGuid().ToString('N'))
 New-Item -ItemType Directory -Path $dir|Out-Null
 try{
  [void](Get-ReleaseAsset 'jshafer817/vJoy' 'v2.1.9.1' '^vJoySetup\.exe$' $dir $true 'f103ced4e7ff7ccb49c8415a542c56768ed4da4fea252b8f4ffdac343074654a' 'Justin Shafer')
  [void](Get-ReleaseAsset 'nefarius/HidHide' 'v1.5.230.0' '^HidHide_1\.5\.230_x64\.exe$' $dir $true 'f4bbbcb82e6258641b887c74bc81c4c5f66e4aa811808dfc304347687b7605f6' 'Nefarius Software Solutions')
  $zip=Get-ReleaseAsset 'WhiteMagic/JoystickGremlin' 'Release_16.2' '^Joystick\.Gremlin\.R16\.2\.zip$' $dir $false 'a8005ba0a296c40348b607d7a744bffba03e69758c2ace95602d3761f14814d3'
  Expand-Archive -LiteralPath $zip -DestinationPath (Join-Path $dir 'Gremlin')
  $found=@(Get-ChildItem -LiteralPath $dir -Filter joystick_gremlin.exe -Recurse -File)
  if($found.Count -ne 1){throw 'Unexpected Gremlin archive layout'}
  Assert-GremlinFiles $found[0].FullName
  Add-Type -Path (Join-Path $PSScriptRoot 'DeviceProbe.cs') -OutputAssembly (Join-Path $dir 'probe.exe') -OutputType ConsoleApplication
 }finally{Remove-Item -LiteralPath $dir -Recurse -Force}
}
Write-Host 'PASS: PowerShell syntax, compatible vJoy capabilities, repair guards, launch argument quoting, exact device role checks; vendor downloads/signatures and probe compile when online. No driver or hardware execution.'

# Synthetic exported layouts only: test cleanup without accessing game or
# Wingman folders. Exact duplicates are marked, no automatic deletion.
$testRoot=Join-Path ([IO.Path]::GetTempPath()) ('BlackReach-cleanup-test-'+[guid]::NewGuid().ToString('N'))
$maps=Join-Path $testRoot 'Mappings';$archive=Join-Path $testRoot 'Archived'
New-Item -ItemType Directory -Path $maps -Force|Out-Null
try{
 $kb='<ActionMaps profileName="Old keyboard"><actionmap name="example"><action name="x"><rebind input="kb1_x"/></action></actionmap></ActionMaps>'
 $joy='<ActionMaps profileName="Old joystick"><actionmap name="example"><action name="x"><rebind input="js1_x"/></action></actionmap></ActionMaps>'
 Set-Content -LiteralPath (Join-Path $maps 'layout_old_keyboard_exported.xml') -Value $kb
 Set-Content -LiteralPath (Join-Path $maps 'layout_old_keyboard_copy_exported.xml') -Value $kb
 Set-Content -LiteralPath (Join-Path $maps 'layout_BlackReach_Wingman_exported.xml') -Value $kb
 Set-Content -LiteralPath (Join-Path $maps 'layout_BlackReach_Native_Advanced_v03_Standard_exported.xml') -Value $joy
 Set-Content -LiteralPath (Join-Path $maps 'layout_unique_joystick_exported.xml') -Value $joy
 Set-Content -LiteralPath (Join-Path $testRoot 'actionmaps.xml') -Value $kb
 Set-Content -LiteralPath (Join-Path $maps 'user.cfg') -Value 'not a layout'
 $current=Join-Path $maps 'layout_BlackReach_Native_Advanced_v03_Standard_exported.xml'
 $rows=@(Get-MappingInventory $maps $current)
 if($rows.Count -ne 5){throw 'Export inventory did not classify exact expected files'}
 $old=@($rows|Where-Object{$_.name -eq 'layout_old_keyboard_copy_exported.xml'})
 if($old.Count -ne 1 -or !$old[0].duplicate -or $old[0].kind -ne 'keyboard/mouse'){throw 'Duplicate keyboard layout classification failed'}
 $protected=@($rows|Where-Object{$_.protected})
 if($protected.Count -ne 2){throw 'Wingman or current layout not protected'}
 $failed=$false;try{Archive-MappingSelection $maps $archive $protected $current|Out-Null}catch{$failed=$true}
 if(!$failed -or (Test-Path -LiteralPath $archive)){throw 'Protected archive not rejected safely'}
 $selected=@(Archive-MappingSelection $maps $archive $old $current)
 if($selected.Count -ne 1 -or (Test-Path -LiteralPath $old[0].path) -or !(Test-Path -LiteralPath (Join-Path $archive $old[0].name))){throw 'Archive operation failed'}
 if((Get-FileHash -LiteralPath (Join-Path $archive $old[0].name)).Hash -ne $old[0].hash){throw 'Archive backup differs'}
 foreach($f in @('layout_old_keyboard_exported.xml','layout_BlackReach_Wingman_exported.xml','layout_BlackReach_Native_Advanced_v03_Standard_exported.xml','layout_unique_joystick_exported.xml','user.cfg')){if(!(Test-Path -LiteralPath (Join-Path $maps $f))){throw "Unselected file changed: $f"}}
 if(!(Test-Path -LiteralPath (Join-Path $testRoot 'actionmaps.xml')) -or !(Test-Path -LiteralPath (Join-Path $archive 'manifest.json'))){throw 'Active profile or archive manifest missing'}
 Write-Host 'PASS: duplicate keyboard exports classified, protected current/Wingman files rejected, selected exports archived and hash verified; active and unrelated files preserved.'
}finally{Remove-Item -LiteralPath $testRoot -Recurse -Force}
