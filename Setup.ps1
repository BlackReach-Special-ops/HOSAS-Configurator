# Windows PowerShell 5.1; no admin, no automatic active XML editing.
$ErrorActionPreference='Stop'
try{
 if(Get-Process StarCitizen -ErrorAction SilentlyContinue){throw 'Close Star Citizen first.'}
 Add-Type -AssemblyName System.Windows.Forms
 $root=Join-Path $env:LOCALAPPDATA 'BlackReach-HOSAS\v0.5'
 $statePath=Join-Path $root 'install.json'
 $previous=$null
 if(Test-Path -LiteralPath $statePath){try{$previous=Get-Content -LiteralPath $statePath -Raw|ConvertFrom-Json}catch{}}
 if(!$previous){$old=Join-Path $env:LOCALAPPDATA 'BlackReach-HOSAS\install.json';if(Test-Path -LiteralPath $old){try{$previous=Get-Content -LiteralPath $old -Raw|ConvertFrom-Json}catch{}}}
 function PickFolder([string]$title,[string]$initial){
  $d=New-Object System.Windows.Forms.FolderBrowserDialog
  $d.Description=$title
  if($initial -and (Test-Path -LiteralPath $initial -PathType Container)){$d.SelectedPath=$initial}
  try{if($d.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK){throw 'Cancelled before deployment.'};return $d.SelectedPath}finally{$d.Dispose()}
 }
 Write-Host 'BlackReach HOSAS Configurator 0.5 — native baseline / JoyToKey' -ForegroundColor Cyan
 Write-Host 'No active game XML edits, no Steam Controller changes, no firmware or virtual drivers.'
 $upstream=$null
 if($previous -and $previous.upstream -and (Test-Path -LiteralPath $previous.upstream)){if((Read-Host "Reuse source $($previous.upstream)? [Y/n]") -ne 'n'){$upstream=$previous.upstream}}
 if(!$upstream){
  if((Read-Host 'Open the original BuzzKiller download page? [y/N]') -eq 'y'){Start-Process 'https://www.dropbox.com/sh/kwro3n1lizqaiz3/AAC_h699jLih6zz40ImwQI4Sa?dl=0'}
  $upstream=PickFolder 'Select the extracted SC Alpha 5.0v2 Dual VKB Gladiator NXT folder' ''
 }
 $live=$null
 $candidates=@()
 if($previous -and $previous.live){$candidates+=$previous.live}
 foreach($drive in Get-PSDrive -PSProvider FileSystem){
  foreach($rel in @('Program Files\Roberts Space Industries\StarCitizen\LIVE','Roberts Space Industries\StarCitizen\LIVE','StarCitizen\LIVE','Games\StarCitizen\LIVE','Games\Roberts Space Industries\StarCitizen\LIVE')){
   $candidates+=Join-Path $drive.Root $rel
  }
 }
 $found=@($candidates|Select-Object -Unique|Where-Object{Test-Path -LiteralPath (Join-Path $_ 'Bin64\StarCitizen.exe') -PathType Leaf})
 if($found.Count -eq 1 -and (Read-Host "Use LIVE at $($found[0])? [Y/n]") -ne 'n'){$live=$found[0]}
 if(!$live){$live=PickFolder 'Select Star Citizen LIVE folder' $(if($found.Count -gt 0){$found[0]}else{''})}
 if(!(Test-Path -LiteralPath (Join-Path $live 'Bin64\StarCitizen.exe') -PathType Leaf)){throw 'Invalid LIVE location.'}
 $jtk=$null
 $running=Get-Process JoyToKey -ErrorAction SilentlyContinue|Select-Object -First 1
 if($running -and $running.Path){$jtk=$running.Path}
 $paths=@()
 if($previous -and $previous.joyToKey){$paths+=$previous.joyToKey}
 $paths+=Join-Path $env:ProgramFiles 'JoyToKey\JoyToKey.exe'
 if(${env:ProgramFiles(x86)}){$paths+=Join-Path ${env:ProgramFiles(x86)} 'JoyToKey\JoyToKey.exe'}
 $paths+=Join-Path $env:LOCALAPPDATA 'BlackReach-HOSAS\JoyToKey\JoyToKey.exe'
 if(!$jtk){$jtk=$paths|Where-Object{Test-Path -LiteralPath $_ -PathType Leaf}|Select-Object -First 1}
 if(!$jtk){
  Write-Host 'JoyToKey is required for this complete profile. Install from the official vendor if needed.'
  if((Read-Host 'Open JoyToKey official download page? [y/N]') -eq 'y'){Start-Process 'https://joytokey.net/en/download'}
  $dlg=New-Object System.Windows.Forms.OpenFileDialog
  $dlg.Filter='JoyToKey executable|JoyToKey.exe'
  try{if($dlg.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK){throw 'JoyToKey not selected. No game files changed.'};$jtk=$dlg.FileName}finally{$dlg.Dispose()}
 }
 if(!(Test-Path -LiteralPath $jtk -PathType Leaf) -or [IO.Path]::GetFileName($jtk) -ne 'JoyToKey.exe'){throw 'Invalid JoyToKey executable.'}
 Write-Host 'Set preferred joystick numbers in JoyToKey: Settings > Configure joysticks > Advanced setting for each device.'
 Write-Host 'Recommended right = 1 and left Omni = 2. This order is independent of Star Citizen. Other controller numbers may change if you change JoyToKey global preferences.'
 Write-Host 'Check the two joystick tabs react to the intended sticks. Left Button 05 is the modifier. Do not guess.'
 Start-Process -FilePath $jtk
 do{$order=Read-Host 'Confirmed JoyToKey order? [R] right first / [L] left first / [Q] cancel';if($order -eq 'Q'){throw 'Cancelled.'}}while($order -notin @('R','L'))
 $stage=Join-Path $root ('staging-'+[guid]::NewGuid().ToString('N'))
 try{
  & (Join-Path $PSScriptRoot 'Prepare-Profiles.ps1') -UpstreamFolder $upstream -Destination $stage
  $mapDir=Join-Path $live 'USER\Client\0\Controls\Mappings'
  $mapName='layout_BlackReach_HOSAS_50v2_05_NATIVE_exported.xml'
  $target=Join-Path $mapDir $mapName
  $profile=Join-Path $stage $mapName
  $active=Join-Path $live 'USER\Client\0\Profiles\default\actionmaps.xml'
  $backup=Join-Path $root ('backups\'+(Get-Date -Format 'yyyyMMdd-HHmmssfff'))
  Write-Host 'Ready: only a new named XML will be copied to Controls\Mappings; active actionmaps.xml will be backed up, never modified by Setup.'
  if((Read-Host 'Install validated profile? Type YES') -ne 'YES'){throw 'Cancelled before deployment.'}
  if(Get-Process StarCitizen -ErrorAction SilentlyContinue){throw 'Close Star Citizen before deployment.'}
  New-Item -ItemType Directory -Path $backup,$mapDir -Force|Out-Null
  if(Test-Path -LiteralPath $active -PathType Leaf){
   Copy-Item -LiteralPath $active -Destination (Join-Path $backup 'actionmaps-before.xml')
   if((Get-FileHash -LiteralPath $active).Hash -ne (Get-FileHash -LiteralPath (Join-Path $backup 'actionmaps-before.xml')).Hash){throw 'Backup validation failed.'}
  }
  if(Test-Path -LiteralPath $target -PathType Leaf){
   if((Get-FileHash -LiteralPath $target).Hash -ne (Get-FileHash -LiteralPath $profile).Hash){throw 'A different file with the v0.5 name exists. Move it aside manually; nothing overwritten.'}
  }else{Copy-Item -LiteralPath $profile -Destination $target}
  if((Get-FileHash -LiteralPath $target).Hash -ne (Get-FileHash -LiteralPath $profile).Hash){throw 'Mapping copy validation failed.'}
  # Keep the complete generated release in a unique folder, so old runs are never overwritten.
  Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Binding-Viewer.html') -Destination $stage
  $profiles=Join-Path $stage 'profiles'
  New-Item -ItemType Directory -Path $profiles|Out-Null
  foreach($name in @($mapName,'BlackReach-HOSAS-05.cfg','BlackReach-HOSAS-05-Mirrored.cfg','viewer-data.js')){Move-Item -LiteralPath (Join-Path $stage $name) -Destination $profiles}
  $cfg=Join-Path $profiles $(if($order -eq 'R'){'BlackReach-HOSAS-05.cfg'}else{'BlackReach-HOSAS-05-Mirrored.cfg'})
  $state=[ordered]@{version='0.5';upstream=$upstream;live=$live;joyToKey=$jtk;cfg=$cfg;cfgHash=(Get-FileHash -LiteralPath $cfg).Hash;backup=$backup;active=$active;profile=$target;viewer=(Join-Path $stage 'Binding-Viewer.html')}
  $tmp=Join-Path $root ('state-'+[guid]::NewGuid().ToString('N')+'.json')
  $state|ConvertTo-Json|Set-Content -LiteralPath $tmp -Encoding UTF8
  if(Test-Path -LiteralPath $statePath){[IO.File]::Replace($tmp,$statePath,$null)}else{[IO.File]::Move($tmp,$statePath)}
  foreach($f in @('Launch-JoyToKey.ps1','Launch-JoyToKey.cmd')){Copy-Item -LiteralPath (Join-Path $PSScriptRoot $f) -Destination $root -Force}
  $ws=New-Object -ComObject WScript.Shell
  $sc=$ws.CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) 'BlackReach HOSAS 0.5 - JoyToKey.lnk'))
  $sc.TargetPath=Join-Path $root 'Launch-JoyToKey.cmd';$sc.WorkingDirectory=$root;$sc.Save()
  Start-Process -FilePath $jtk -ArgumentList ('"'+$cfg+'"')
  Start-Process -FilePath $state.viewer
  Write-Host "Installed named preset: $target" -ForegroundColor Green
  Write-Host "Backup: $backup"
  Write-Host 'In Star Citizen use Options > Keybindings > Advanced Controls Customization > Control Profiles > BlackReach_HOSAS_50v2_05_NATIVE.'
  Write-Host 'Assign right VKB to XML joystick 1; left Omni to XML joystick 2; do not replace keyboard/mouse or gamepad settings.'
  Write-Host 'Complete the desktop preflight and six-axis test in START HERE.md before normal play.'
 }catch{throw}
}catch{Write-Host $_.Exception.Message -ForegroundColor Red;exit 1}
