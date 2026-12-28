# Windows PowerShell 5.1. No elevated privileges or driver changes.
$ErrorActionPreference = 'Stop'
try {
 if (Get-Process StarCitizen -ErrorAction SilentlyContinue) { throw 'Close Star Citizen before setup.' }
 Write-Host 'BlackReach HOSAS 0.5 - Subliminal / Joystick Gremlin (compatibility RC)' -ForegroundColor Cyan
 Write-Host 'Read README.md and install/configure the official Gremlin, vJoy and HidHide first.'
 Write-Host 'No firmware, Steam Controller, reWASD or active actionmaps.xml changes.'
 $src = Read-Host 'Path to original pinned XML files (blank = download from original GitHub)'
 $live = (Read-Host 'Full path to the StarCitizen LIVE folder').Trim('"')
 if (!(Test-Path -LiteralPath (Join-Path $live 'Bin64\StarCitizen.exe') -PathType Leaf)) { throw 'Invalid LIVE folder.' }
 $root = Join-Path $env:LOCALAPPDATA ('BlackReach-HOSAS\Gremlin-0.5\'+(Get-Date -Format 'yyyyMMdd-HHmmssfff'))
 New-Item -ItemType Directory -Path $root | Out-Null
 $manifest = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'source-manifest.json') -Raw | ConvertFrom-Json
 $original = Join-Path $root 'original'
 New-Item -ItemType Directory -Path $original | Out-Null
 foreach ($f in $manifest.files) {
   $target = Join-Path $original $f.name
   if ($src) { Copy-Item -LiteralPath (Join-Path $src $f.name) -Destination $target }
   else {
     [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
     $url = 'https://raw.githubusercontent.com/'+$manifest.repository+'/'+$manifest.commit+'/'+[Uri]::EscapeDataString($f.name)
     Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $target
   }
   if ((Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -ne $f.sha256) { throw ('Source hash mismatch: '+$f.name) }
 }
 $working = Join-Path $root 'BlackReach-Gremlin-05-Working.xml'
 Copy-Item -LiteralPath (Join-Path $original $manifest.files[0].name) -Destination $working
 function Get-JoystickRecords([xml]$doc) {
   @($doc.SelectNodes('/ActionMaps/actionmap/action/rebind') | Where-Object { $_.GetAttribute('input') -match '^js[12]_' } | ForEach-Object {
      $_.ParentNode.ParentNode.GetAttribute('name')+'|'+$_.ParentNode.GetAttribute('name')+'|'+$_.OuterXml
   })
 }
 function Make-Preset([string]$inputFile,[string]$name,[int]$expected) {
   [xml]$doc = Get-Content -LiteralPath $inputFile -Raw
   $before = @(Get-JoystickRecords $doc)
   if ($before.Count -ne $expected) { throw 'Unexpected joystick record count.' }
   foreach ($node in @($doc.SelectNodes('/ActionMaps/CustomisationUIHeader/devices/*[not(self::joystick)]|/ActionMaps/options[not(@type="joystick")]|/ActionMaps/deviceoptions[not(starts-with(@name,"vJoy Device"))]'))) { [void]$node.ParentNode.RemoveChild($node) }
   foreach ($node in @($doc.SelectNodes('/ActionMaps/actionmap/action/rebind'))) {
      if ($node.GetAttribute('input') -notmatch '^js[12]_') { [void]$node.ParentNode.RemoveChild($node) }
   }
   foreach ($node in @($doc.SelectNodes('/ActionMaps/actionmap/action[not(rebind)]'))) { [void]$node.ParentNode.RemoveChild($node) }
   foreach ($node in @($doc.SelectNodes('/ActionMaps/actionmap[not(action)]'))) { [void]$node.ParentNode.RemoveChild($node) }
   $doc.DocumentElement.SetAttribute('profileName',$name)
   $doc.SelectSingleNode('/ActionMaps/CustomisationUIHeader').SetAttribute('label',$name)
   $file = Join-Path $root ('layout_'+$name+'_exported.xml')
   $doc.Save($file)
   [xml]$saved = Get-Content -LiteralPath $file -Raw
   $after = @(Get-JoystickRecords $saved)
   if ($after.Count -ne $before.Count -or (($before -join "`n") -cne ($after -join "`n"))) { throw 'Joystick record preservation failed.' }
   if (@($saved.SelectNodes('/ActionMaps/actionmap/action/rebind') | Where-Object {$_.GetAttribute('input') -notmatch '^js[12]_'}).Count -gt 0) { throw 'Non-joystick binding detected.' }
   return $file
 }
 $layout = Make-Preset (Join-Path $original $manifest.files[1].name) 'BlackReach_Gremlin_05_Layout' 438
 $clear = Make-Preset (Join-Path $original $manifest.files[2].name) 'BlackReach_Gremlin_05_Clear' 272
 Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Binding-Viewer.html') -Destination $root
 Write-Host "Prepared verified files in $root"
 if ((Read-Host 'Copy the two NEW named presets to LIVE and back up current actionmaps? Type YES') -cne 'YES') { Write-Host 'Prepared only; no game files changed.'; return }
 if (Get-Process StarCitizen -ErrorAction SilentlyContinue) { throw 'Close Star Citizen first.' }
 $maps = Join-Path $live 'USER\Client\0\Controls\Mappings'
 $active = Join-Path $live 'USER\Client\0\Profiles\default\actionmaps.xml'
 foreach ($f in @($clear,$layout)) {
   $dst = Join-Path $maps ([IO.Path]::GetFileName($f))
   if ((Test-Path -LiteralPath $dst) -and ((Get-FileHash -LiteralPath $dst).Hash -ne (Get-FileHash -LiteralPath $f).Hash)) { throw "Existing different preset: $dst. Move it manually first." }
 }
 $backup = Join-Path $root 'backup'
 New-Item -ItemType Directory -Path $backup,$maps -Force | Out-Null
 if (Test-Path -LiteralPath $active -PathType Leaf) {
   $copy = Join-Path $backup 'actionmaps-before.xml'
   Copy-Item -LiteralPath $active -Destination $copy
   if ((Get-FileHash -LiteralPath $copy).Hash -ne (Get-FileHash -LiteralPath $active).Hash) { throw 'Backup failed.' }
 } else { Write-Warning 'No active actionmaps.xml found. Export or document your settings before import.' }
 foreach ($f in @($clear,$layout)) {
   $dst = Join-Path $maps ([IO.Path]::GetFileName($f))
   if (!(Test-Path -LiteralPath $dst)) { Copy-Item -LiteralPath $f -Destination $dst }
   if ((Get-FileHash -LiteralPath $dst).Hash -ne (Get-FileHash -LiteralPath $f).Hash) { throw 'Preset copy validation failed.' }
 }
 Write-Host "Gremlin working profile: $working"
 Write-Host "Backup: $backup"
 Write-Host 'Next: manually Swap Devices, save, activate, test vJoy, then import Clear and Layout per README.'
 Start-Process -FilePath explorer.exe -ArgumentList ('"'+$root+'"')
 Start-Process -FilePath (Join-Path $root 'Binding-Viewer.html')
} catch { Write-Host $_.Exception.Message -ForegroundColor Red; exit 1 }
