# Build only from the exact previously recorded upstream release. No game writes.
param([Parameter(Mandatory=$true)][string]$UpstreamFolder,
      [Parameter(Mandatory=$true)][string]$Destination)
$ErrorActionPreference='Stop'
$expected=@(
 @{name='layout_BK_DualVKB_5-0v2_exported.xml';sha='7F0749B15F3944E5643183D96330C5A9E2DB0DFB7BB61135CFE0E0C74D35660F'},
 @{name='JoyToKey Dual VKB 5.0v2.cfg';sha='2D675BC4E379B24C8B76797E3994C6D69019D91C4922A37A2DE1313471557E1F'},
 @{name='JoyToKey Dual VKB Mirrored 5.0v2.cfg';sha='5819132CFBE84E44148FC553715E4CA7FFA85858CC03CA11F7E441656A606732'}
)
foreach($f in $expected){
 $p=Join-Path $UpstreamFolder $f.name
 if(!(Test-Path -LiteralPath $p -PathType Leaf)){throw "Missing: $($f.name). Select the extracted dual VKB 5.0v2 source folder."}
 if((Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash -ne $f.sha){throw "Unexpected source version: $($f.name). No bindings changed."}
}
$doc=New-Object System.Xml.XmlDocument
$doc.XmlResolver=$null
$doc.Load((Join-Path $UpstreamFolder $expected[0].name))
$r=$doc.DocumentElement
if($r.Name -ne 'ActionMaps' -or $r.GetAttribute('version') -ne '1'){throw 'Unexpected source XML format.'}
$name='BlackReach_HOSAS_50v2_05_NATIVE'
$snapshotScript={
 param($root)
 @($root.SelectNodes('actionmap/action/rebind')|Where-Object{$_.GetAttribute('input') -match '^js[12]_'}|ForEach-Object{
  $attrs=@($_.Attributes|ForEach-Object{$_.Name+'='+$_.Value}|Sort-Object)
  $_.ParentNode.ParentNode.GetAttribute('name')+'/'+$_.ParentNode.GetAttribute('name')+'/'+($attrs -join '|')
 }|Sort-Object)
}
$before=& $snapshotScript $r
if($before.Count -eq 0){throw 'No native joystick bindings found.'}
$header=$r.SelectSingleNode('CustomisationUIHeader')
if(!$header){throw 'Missing export header.'}
$r.SetAttribute('profileName',$name)
$header.SetAttribute('label',$name)
# Isolate the two physical joysticks. Do not import keyboard/mouse settings or their clears.
foreach($node in @($header.SelectNodes('devices/*')|Where-Object{$_.Name -ne 'joystick'})){[void]$node.ParentNode.RemoveChild($node)}
foreach($node in @($r.SelectNodes('options')|Where-Object{$_.GetAttribute('type') -ne 'joystick'})){[void]$r.RemoveChild($node)}
foreach($node in @($r.SelectNodes('deviceoptions'))){[void]$r.RemoveChild($node)}
foreach($m in @($r.SelectNodes('actionmap'))){
 foreach($a in @($m.SelectNodes('action'))){
  foreach($b in @($a.SelectNodes('rebind')|Where-Object{$_.GetAttribute('input') -notmatch '^js[12]_'})){[void]$a.RemoveChild($b)}
  if($a.SelectNodes('rebind').Count -eq 0){[void]$m.RemoveChild($a)}
 }
 if($m.SelectNodes('action').Count -eq 0){[void]$r.RemoveChild($m)}
}
# No invented actionmaps, no cross-profile patches, no unverified MFD bindings.
$opts=@($r.SelectNodes("options[@type='joystick']"))
if($opts.Count -ne 2 -or !$r.SelectSingleNode("options[@type='joystick' and @instance='1']") -or !$r.SelectSingleNode("options[@type='joystick' and @instance='2']")){throw 'Expected exactly two joystick option entries.'}
if($r.SelectNodes("actionmap/action/rebind[contains(@input,'rctrl+')]").Count -lt 1){throw 'Modifier bindings missing.'}
New-Item -ItemType Directory -Path $Destination -Force|Out-Null
$file=Join-Path $Destination "layout_${name}_exported.xml"
$settings=New-Object System.Xml.XmlWriterSettings
$settings.Indent=$true;$settings.Encoding=New-Object System.Text.UTF8Encoding($false)
$writer=[System.Xml.XmlWriter]::Create($file,$settings)
try{$doc.Save($writer)}finally{$writer.Dispose()}
$check=New-Object System.Xml.XmlDocument
$check.Load($file)
$after=& $snapshotScript $check.DocumentElement
if($before.Count -ne $after.Count -or @(Compare-Object $before $after).Count -gt 0){throw 'Native binding preservation validation failed.'}
if(@($check.SelectNodes('/ActionMaps/actionmap/action/rebind')|Where-Object{$_.GetAttribute('input') -notmatch '^js[12]_'}).Count -ne 0){throw 'Non-VKB binding escaped isolation.'}
$cfg1=Join-Path $Destination 'BlackReach-HOSAS-05.cfg'
$cfg2=Join-Path $Destination 'BlackReach-HOSAS-05-Mirrored.cfg'
Copy-Item -LiteralPath (Join-Path $UpstreamFolder $expected[1].name) -Destination $cfg1 -Force
Copy-Item -LiteralPath (Join-Path $UpstreamFolder $expected[2].name) -Destination $cfg2 -Force
if((Get-FileHash -LiteralPath $cfg1).Hash -ne $expected[1].sha -or (Get-FileHash -LiteralPath $cfg2).Hash -ne $expected[2].sha){throw 'CFG copy validation failed.'}
$data=[ordered]@{xmls=[ordered]@{};cfgs=[ordered]@{}}
$data.xmls[$name]=[IO.File]::ReadAllText($file)
$data.cfgs['standard']=[IO.File]::ReadAllText($cfg1)
$data.cfgs['mirrored']=[IO.File]::ReadAllText($cfg2)
[IO.File]::WriteAllText((Join-Path $Destination 'viewer-data.js'),('window.BLACKREACH_DATA = '+($data|ConvertTo-Json -Depth 8 -Compress)+';'),(New-Object System.Text.UTF8Encoding($false)))
Write-Host "Verified source hashes. Generated $file. JoyToKey profiles unchanged."
