# No driver, HID or game modifications. Windows PowerShell 5.1 static and fixture tests.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'InstallerCore.ps1')
foreach($file in Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*.ps1' -File){
 $tokens=$null;$errors=$null
 [void][System.Management.Automation.Language.Parser]::ParseFile($file.FullName,[ref]$tokens,[ref]$errors)
 if($errors.Count){throw "Syntax error in $($file.Name): $($errors -join '; ')"}
}
if(!(Test-VJoyReport 'vJoyConfig 1 -f -a X Y Z Rx Ry Rz Sl0 Sl1 -b 128 -p 4' 1 128)){throw 'vJoy config test failed'}
if(Test-VJoyReport 'vJoyConfig 2 -f -a X Y Z Rx Ry Rz Sl0 Sl1 -b 128 -p 4' 2 127){throw 'vJoy mismatch not detected'}
if(Test-VJoyReport 'vJoyConfig 1 -f -a X Y Z Rx Ry Rz Sl0 Sl1 -b 128 -s 4' 1 128){throw 'POV mismatch not detected'}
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
 Make-Preset (Join-Path $dir $manifest.files[1].name) (Join-Path $dir 'standard.xml') 'BlackReach_Standard' 438
 Make-Preset (Join-Path $dir $manifest.files[1].name) (Join-Path $dir 'precision.xml') 'BlackReach_Precision' 438 $true
 Make-Preset (Join-Path $dir $manifest.files[2].name) (Join-Path $dir 'clear.xml') 'BlackReach_Clear' 272
 [xml]$precision=Get-Content -LiteralPath (Join-Path $dir 'precision.xml') -Raw
 if(@($precision.SelectNodes('/ActionMaps/deviceoptions/option[@deadzone="0.02"]')).Count -ne 2){throw 'Precision option test failed'}
 $checks=@(
   [pscustomobject]@{repo='BrunnerInnovation/vJoy';tag='v2.2.2.0';pattern='^vJoySetup_v2\.2\.2\.0_Win10_Win11\.exe$'},
   [pscustomobject]@{repo='nefarius/HidHide';tag='v1.5.230.0';pattern='^HidHide_1\.5\.230_x64\.exe$'},
   [pscustomobject]@{repo='WhiteMagic/JoystickGremlin';tag='Release_16.2';pattern='^Joystick\.Gremlin\.R16\.2\.zip$'}
 )
 foreach($c in $checks){
   $rel=Invoke-RestMethod -Headers @{'User-Agent'='BlackReach-CI';Accept='application/vnd.github+json'} -Uri "https://api.github.com/repos/$($c.repo)/releases/tags/$($c.tag)"
   $found=@($rel.assets|Where-Object{$_.name -match $c.pattern})
   if($found.Count -ne 1){throw "Release asset selector mismatch for $($c.repo): $($rel.assets.name -join ', ')"}
   Write-Host "Official asset: $($c.repo) / $($found[0].name)"
 }
 # Compile the device probe but do not access hardware.
 Add-Type -TypeDefinition (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'DeviceProbe.cs') -Raw) -Language CSharp -OutputAssembly (Join-Path $dir 'probe.exe') -OutputType ConsoleApplication
 Write-Host 'PASS: all PowerShell parsed; role/report checks; pinned profiles; GUID substitution; isolated presets; precision delta; device probe compiled.'
}finally{Remove-Item -LiteralPath $dir -Recurse -Force}
