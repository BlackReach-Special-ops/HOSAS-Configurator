# BlackReach HOSAS 0.4. Requires Windows PowerShell 5.1.
$ErrorActionPreference = 'Stop'
try {
  if (Get-Process StarCitizen -ErrorAction SilentlyContinue) { throw 'Close Star Citizen before installing.' }
  Add-Type -AssemblyName System.Windows.Forms
  $base = Join-Path $env:LOCALAPPDATA 'BlackReach-HOSAS'
  $p = Join-Path $PSScriptRoot 'profiles'
  $profile = 'BlackReach_HOSAS_50v2_TEST'
  Write-Host 'BlackReach HOSAS Configurator 0.4 | Star Citizen 5.0v2 | TEST BUILD' -ForegroundColor Cyan
  Write-Host 'No firmware changes; active control profile is backed up before automatic merge.'
  if (!(Test-Path (Join-Path $p 'layout_BlackReach_HOSAS_50v2_TEST_exported.xml')) -or !(Test-Path (Join-Path $p 'BlackReach-HOSAS.cfg')) -or !(Test-Path (Join-Path $p 'BlackReach-HOSAS-Mirrored.cfg')) -or !(Test-Path (Join-Path $p 'viewer-data.js'))) {
    Write-Host 'First run: download the original 5.0v2 dual VKB files from BuzZzKiller and extract them. They are not bundled.'
    if ((Read-Host 'Open the original download page? [Y/n]') -ne 'n') {Start-Process 'https://www.dropbox.com/sh/kwro3n1lizqaiz3/AAC_h699jLih6zz40ImwQI4Sa?dl=0'}
    $upstream=New-Object System.Windows.Forms.FolderBrowserDialog
    $upstream.Description='Select extracted SC Alpha 5.0v2 / Dual VKB Gladiator NXT folder'
    if($upstream.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK){throw 'Cancelled before installation.'}
    & (Join-Path $PSScriptRoot 'Prepare-Profiles.ps1') -UpstreamFolder $upstream.SelectedPath -Destination $p
  }

  $previous=$null
  $statePath=Join-Path $base 'install.json'
  if(Test-Path $statePath){try{$previous=Get-Content $statePath -Raw | ConvertFrom-Json}catch{}}
  $paths=@()
  if($previous -and $previous.live){$paths+=$previous.live}
  foreach($drive in Get-PSDrive -PSProvider FileSystem) {
    foreach($rel in @('Program Files\Roberts Space Industries\StarCitizen\LIVE','Roberts Space Industries\StarCitizen\LIVE','StarCitizen\LIVE','Games\StarCitizen\LIVE','Games\Roberts Space Industries\StarCitizen\LIVE')){$paths+=Join-Path $drive.Root $rel}
  }
  $found=@($paths | Select-Object -Unique | Where-Object {Test-Path (Join-Path $_ 'Bin64\StarCitizen.exe')})
  $live=$null
  if($found.Count -eq 1){
    Write-Host ('Found Star Citizen: '+$found[0])
    if((Read-Host 'Use this installation? [Y/n]') -ne 'n'){$live=$found[0]}
  }
  if(!$live){
    $dialog=New-Object System.Windows.Forms.FolderBrowserDialog
    $dialog.Description='Select Star Citizen LIVE folder containing Bin64\StarCitizen.exe'
    if($found.Count -gt 0){$dialog.SelectedPath=$found[0]}
    if($dialog.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK){throw 'Cancelled.'}
    $live=$dialog.SelectedPath
  }
  if (!(Test-Path (Join-Path $live 'Bin64\StarCitizen.exe'))) {throw 'Invalid game folder.'}
  if ((Read-Host 'Install optional experimental MFD profile also? [y/N]') -eq 'y') { $mfd = $true } else { $mfd = $false }
  $mapDir = Join-Path $live 'USER\Client\0\Controls\Mappings'
  $dest = Join-Path $base 'profiles'
  $names = @("layout_${profile}_exported.xml")
  if ($mfd) { $names += 'layout_BlackReach_HOSAS_50v2_MFD_EXPERIMENT_exported.xml' }
  try {
    $devices=Get-PnpDevice -PresentOnly -ErrorAction Stop | Where-Object {$_.InstanceId -match 'VID_231D.*PID_(0200|3201)'}
    if($devices){Write-Host 'Detected VKB USB devices:'; $devices | Select-Object -ExpandProperty FriendlyName -Unique | ForEach-Object {Write-Host ('  '+$_)}}else{Write-Warning 'Expected VKB IDs not detected. Connect both sticks and verify before playing.'}
  }catch{Write-Warning 'Could not enumerate connected VKB devices.'}
  Write-Host 'JoyToKey device numbering is independent of Star Citizen. Standard CFG assumes JoyToKey 1=right, 2=left.'
  $order = Read-Host 'JoyToKey order: left as Joystick 1? Type M for mirrored; R for right first; Enter uses saved order or right first (verify in JoyToKey after setup)'
  if(!$order -and $previous -and $previous.cfg -like '*Mirrored.cfg'){$order='M'}
  $cfg = if ($order -eq 'M') {'BlackReach-HOSAS-Mirrored.cfg'} else {'BlackReach-HOSAS.cfg'}
  $jtk = $null
  $running = Get-Process JoyToKey -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($running) { $jtk = $running.Path }
  $candidates = @((Join-Path $base 'JoyToKey\JoyToKey.exe'),(Join-Path $env:ProgramFiles 'JoyToKey\JoyToKey.exe'))
  if (${env:ProgramFiles(x86)}) { $candidates += Join-Path ${env:ProgramFiles(x86)} 'JoyToKey\JoyToKey.exe' }
  if (!$jtk -and $previous -and $previous.joyToKey -and (Test-Path -LiteralPath $previous.joyToKey)) {$jtk=$previous.joyToKey}
  if (!$jtk) { $jtk = $candidates | Where-Object {Test-Path $_} | Select-Object -First 1 }
  if (!$jtk) {
    $pick = Read-Host 'JoyToKey not found. [Enter/D] download official portable version, [E] locate existing exe, [S] install XML only'
    if ($pick -eq 'E') {
      $file = New-Object System.Windows.Forms.OpenFileDialog
      $file.Filter = 'JoyToKey executable|JoyToKey.exe'
      if ($file.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) {throw 'Cancelled.'}
      $jtk = $file.FileName
    } elseif ($pick -eq 'D' -or !$pick) {
      Write-Host 'Downloading official portable JoyToKey. Shareware; vendor license terms apply: https://joytokey.net/en/download'
      $temp = Join-Path $env:TEMP ('blackreach-jtk-'+[guid]::NewGuid().ToString())
      New-Item -ItemType Directory $temp | Out-Null
      try {
        $zip=Join-Path $temp 'jtk.zip'
        Invoke-WebRequest -UseBasicParsing 'https://joytokey.net/download/JoyToKey_en.zip' -OutFile $zip
        $unpack=Join-Path $temp 'unpack'
        Expand-Archive -LiteralPath $zip -DestinationPath $unpack
        $exe=Get-ChildItem $unpack -Recurse -Filter JoyToKey.exe | Select-Object -First 1
        if (!$exe) {throw 'JoyToKey.exe not found in archive.'}
        $sig=Get-AuthenticodeSignature -LiteralPath $exe.FullName
        if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'FREE COLORS') {throw 'Vendor executable signature could not be verified. Install from official site manually.'}
        $portable=Join-Path $base 'JoyToKey'
        New-Item -ItemType Directory $portable -Force | Out-Null
        Copy-Item (Join-Path $exe.DirectoryName '*') $portable -Recurse -Force
        $jtk=Join-Path $portable 'JoyToKey.exe'
      } finally {Remove-Item $temp -Recurse -Force -ErrorAction SilentlyContinue}
    } elseif ($pick -ne 'S') {throw 'Choose E, D or S. No bindings installed.'}
  }
  if ($jtk -and !(Test-Path -LiteralPath $jtk)) {throw 'JoyToKey path invalid.'}
  New-Item -ItemType Directory $mapDir,$dest -Force | Out-Null
  $backup=Join-Path $base ('backups\'+(Get-Date -Format 'yyyyMMdd-HHmmssfff'))
  New-Item -ItemType Directory $backup -Force | Out-Null
  foreach ($name in $names) {
    $from=Join-Path $p $name; $to=Join-Path $mapDir $name
    [xml]$xml=Get-Content -LiteralPath $from -Raw
    if ($xml.ActionMaps.version -ne '1') {throw 'Unexpected XML format.'}
    if (Test-Path $to) {Copy-Item -LiteralPath $to -Destination $backup}
    Copy-Item -LiteralPath $from -Destination $to
    if ((Get-FileHash $from).Hash -ne (Get-FileHash $to).Hash) {throw 'Copy validation failed.'}
  }
  $replaceCfg=$true
  if($previous -and (Test-Path (Join-Path $dest 'BlackReach-HOSAS.cfg'))){$replaceCfg=(Read-Host 'Existing BlackReach JoyToKey configs found. Replace them with packaged defaults? [y/N]') -eq 'y'}
  foreach ($file in @('BlackReach-HOSAS.cfg','BlackReach-HOSAS-Mirrored.cfg')) {
    $to=Join-Path $dest $file
    if (Test-Path $to) {if(!$replaceCfg){continue};Copy-Item -LiteralPath $to -Destination $backup}
    Copy-Item -LiteralPath (Join-Path $p $file) -Destination $to -Force
  }
  $selected=Join-Path $dest $cfg
  $active=$null
  $applyDefault='n'
  $choice=Read-Host ('Apply BlackReach directly to active game controls now? ['+ $(if($applyDefault -eq 'y'){'Y/n'}else{'y/N'})+']')
  if(!$choice){$choice=$applyDefault}
  if($choice -eq 'y'){
    $scOrder=Read-Host 'If Star Citizen joystick order is left first, type L. Enter for right first (recognized saved product IDs override this)'
    $orientation=if($scOrder -eq 'L'){'LeftFirst'}else{'RightFirst'}
    try {
      $active=& (Join-Path $PSScriptRoot 'Apply-ActiveProfile.ps1') -Live $live -Profile (Join-Path $p $names[0]) -Backup $backup -UnidentifiedOrder $orientation
      Write-Host ('Applied '+$active.actions+' joystick action entries to the active profile; backup: '+$backup) -ForegroundColor Green
      if($active.collisions -gt 0){Write-Warning ('Potential collisions with retained existing controls: '+$active.collisions+'; review '+$active.report)}
    }catch{Write-Warning ('Automatic activation not completed: '+$_.Exception.Message)}
  }
  $rollbackBase=$backup
  if(!$active -and $previous -and $previous.active){$active=$previous.active;$rollbackBase=$previous.backup}
  $settings=[ordered]@{live=$live; mappings=$mapDir; joyToKey=$jtk; cfg=$selected; xml=$names; backup=$rollbackBase; active=$active}
  $settings | ConvertTo-Json | Set-Content (Join-Path $base 'install.json') -Encoding UTF8
  Copy-Item (Join-Path $PSScriptRoot 'Launch-JoyToKey.ps1') $base -Force
  Copy-Item (Join-Path $PSScriptRoot 'Launch-JoyToKey.cmd') $base -Force
  Copy-Item (Join-Path $PSScriptRoot 'Restore-ActiveProfile.ps1') $base -Force
  Copy-Item (Join-Path $PSScriptRoot 'Restore-ActiveProfile.cmd') $base -Force
  if ($jtk) {
    $shell=New-Object -ComObject WScript.Shell
    $shortcut=$shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) 'BlackReach HOSAS - JoyToKey.lnk'))
    $shortcut.TargetPath=Join-Path $base 'Launch-JoyToKey.cmd'
    $shortcut.WorkingDirectory=$base
    $shortcut.Save()
    if ((Read-Host 'Start or switch JoyToKey to BlackReach profile now? [Y/n]') -ne 'n') {
      Start-Process -FilePath $jtk -ArgumentList ('"'+$selected+'"')
    }
  }
  Write-Host ('Installed to '+$mapDir) -ForegroundColor Green
  Write-Host ('Backup of replaced BlackReach files: '+$backup)
  if($choice -eq 'y' -and $active -and $active.report -like ($backup+'*')){Write-Host 'Active XML populated. Launch Star Citizen and verify both physical sticks; native import should not be necessary if game accepts the file.'}else{Write-Host 'If not already active, select Options > Keybindings > Advanced Controls Customization > Control Profiles > BlackReach_HOSAS_50v2_TEST.'}
  Write-Host 'Assign right stick as device 1, left as device 2. Keep keyboard and mouse profiles unchanged when importing.'
  if (!$jtk) {Write-Warning 'XML only: modifier chords and mouse emulation will NOT work until JoyToKey is configured.'}
  Start-Process (Join-Path $PSScriptRoot 'Binding-Viewer.html')
} catch {Write-Host $_.Exception.Message -ForegroundColor Red; exit 1}
