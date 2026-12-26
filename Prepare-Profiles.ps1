# Create local profiles from the original author-provided download.
# The upstream XML and CFG are not distributed by this repository.
param([Parameter(Mandatory=$true)][string]$UpstreamFolder,
      [string]$Destination=(Join-Path $PSScriptRoot 'profiles'))
$ErrorActionPreference='Stop'
$original=@(
 @{name='layout_BK_DualVKB_5-0v2_exported.xml';sha='7F0749B15F3944E5643183D96330C5A9E2DB0DFB7BB61135CFE0E0C74D35660F'},
 @{name='JoyToKey Dual VKB 5.0v2.cfg';sha='2D675BC4E379B24C8B76797E3994C6D69019D91C4922A37A2DE1313471557E1F'},
 @{name='JoyToKey Dual VKB Mirrored 5.0v2.cfg';sha='5819132CFBE84E44148FC553715E4CA7FFA85858CC03CA11F7E441656A606732'}
)
foreach($f in $original){
 $path=Join-Path $UpstreamFolder $f.name
 if(!(Test-Path -LiteralPath $path -PathType Leaf)){throw "Missing upstream file: $($f.name). Select the extracted Dual VKB Gladiator NXT 5.0v2 folder."}
 if((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $f.sha){throw "Unrecognised upstream file: $($f.name). This tested patch is pinned to the exact 5.0v2 source; do not apply blindly to other versions."}
}
$changes=Get-Content (Join-Path $PSScriptRoot 'changes.json') -Raw | ConvertFrom-Json
New-Item -ItemType Directory $Destination -Force|Out-Null
$data=[ordered]@{xmls=[ordered]@{};cfgs=[ordered]@{}}
foreach($experimental in @($false,$true)){
 $name=if($experimental){'BlackReach_HOSAS_50v2_MFD_EXPERIMENT'}else{'BlackReach_HOSAS_50v2_TEST'}
 $doc=New-Object System.Xml.XmlDocument
 $doc.Load((Join-Path $UpstreamFolder $original[0].name))
 $active=$doc.DocumentElement
 if($active.Name -ne 'ActionMaps' -or $active.GetAttribute('version') -ne '1'){throw 'Unexpected XML format.'}
 $active.SetAttribute('profileName',$name)
 $active.SelectSingleNode('CustomisationUIHeader').SetAttribute('label',$name)
 foreach($c in $changes){
  if(!$experimental -and $c.map -eq 'vehicle_mfd'){continue}
  $map=$active.SelectSingleNode("actionmap[@name='$($c.map)']")
  if(!$map){$map=$doc.CreateElement('actionmap');$map.SetAttribute('name',$c.map);[void]$active.AppendChild($map)}
  $act=$map.SelectSingleNode("action[@name='$($c.action)']")
  if(!$act){$act=$doc.CreateElement('action');$act.SetAttribute('name',$c.action);[void]$map.AppendChild($act)}
  foreach($node in @($act.SelectNodes('rebind')|Where-Object{$_.GetAttribute('input') -match '^js[12]_'})){[void]$act.RemoveChild($node)}
  $rb=$doc.CreateElement('rebind');$rb.SetAttribute('input',[string]$c.new);[void]$act.AppendChild($rb)
 }
 $file=Join-Path $Destination "layout_${name}_exported.xml"
 $writerSettings=New-Object System.Xml.XmlWriterSettings
 $writerSettings.Indent=$true;$writerSettings.Encoding=New-Object System.Text.UTF8Encoding($false)
 $writer=[System.Xml.XmlWriter]::Create($file,$writerSettings)
 try{$doc.Save($writer)}finally{$writer.Dispose()}
 $data.xmls[$name]=[System.IO.File]::ReadAllText($file)
}
foreach($mode in @('standard','mirrored')){
 $sourceName=if($mode -eq 'standard'){$original[1].name}else{$original[2].name}
 $targetName=if($mode -eq 'standard'){'BlackReach-HOSAS.cfg'}else{'BlackReach-HOSAS-Mirrored.cfg'}
 $file=Join-Path $Destination $targetName
 Copy-Item -LiteralPath (Join-Path $UpstreamFolder $sourceName) -Destination $file -Force
 $data.cfgs[$mode]=[System.IO.File]::ReadAllText($file)
}
$script='window.BLACKREACH_DATA = '+($data|ConvertTo-Json -Depth 8 -Compress)+';'
[System.IO.File]::WriteAllText((Join-Path $Destination 'viewer-data.js'),$script,(New-Object System.Text.UTF8Encoding($false)))
Write-Host 'Local BlackReach profiles generated. Upstream files unchanged.'
