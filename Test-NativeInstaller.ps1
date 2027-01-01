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
