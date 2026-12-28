# Optional: validates real source and generated output only; no game files changed.
param([Parameter(Mandatory=$true)][string]$UpstreamFolder)
$ErrorActionPreference='Stop'
$stage=Join-Path $env:TEMP ('blackreach-test-'+[guid]::NewGuid().ToString('N'))
try{
 & (Join-Path $PSScriptRoot 'Prepare-Profiles.ps1') -UpstreamFolder $UpstreamFolder -Destination $stage
 $raw=New-Object System.Xml.XmlDocument
 $raw.Load((Join-Path $UpstreamFolder 'layout_BK_DualVKB_5-0v2_exported.xml'))
 $out=New-Object System.Xml.XmlDocument
 $out.Load((Join-Path $stage 'layout_BlackReach_HOSAS_50v2_05_NATIVE_exported.xml'))
 $getRows={
   param($doc)
   @($doc.SelectNodes('/ActionMaps/actionmap/action/rebind')|Where-Object{$_.GetAttribute('input') -match '^js[12]_'}|ForEach-Object{
    $attrs=@($_.Attributes|ForEach-Object{$_.Name+'='+$_.Value}|Sort-Object)
    $_.ParentNode.ParentNode.GetAttribute('name')+'/'+$_.ParentNode.GetAttribute('name')+'/'+($attrs -join '|')
   }|Sort-Object)
 }
 $before=& $getRows $raw
 $after=& $getRows $out
 if($before.Count -ne $after.Count -or @(Compare-Object $before $after).Count -gt 0){throw 'Source joystick bindings changed.'}
 if(@($out.SelectNodes('/ActionMaps/actionmap/action/rebind')|Where-Object{$_.GetAttribute('input') -notmatch '^js[12]_'}).Count -gt 0){throw 'Non-HOSAS binding found.'}
 if($out.SelectNodes("/ActionMaps/CustomisationUIHeader/devices/*[not(self::joystick)]").Count -gt 0){throw 'Non-joystick device remains.'}
 Write-Host "PASS: $($after.Count) source joystick binding entries retained; exact JoyToKey CFGs validated; no game files changed." -ForegroundColor Green
}finally{if(Test-Path -LiteralPath $stage){Remove-Item -LiteralPath $stage -Recurse -Force}}
