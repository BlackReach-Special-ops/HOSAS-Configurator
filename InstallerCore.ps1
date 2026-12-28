$ErrorActionPreference = 'Stop'
function Require-Closed {
 if (Get-Process StarCitizen,JoyToKey,joystick_gremlin,HidHideClient,vJoyConf,JoyMonitor,vJoyFeeder -ErrorAction SilentlyContinue) { throw 'Close Star Citizen, JoyToKey, Joystick Gremlin, HidHide Configuration Client and vJoy tools first. No application will be forcibly stopped.' }
}
function Run-Tool([string]$exe,[string[]]$arguments) {
 $oldPreference=$ErrorActionPreference
 try { $ErrorActionPreference='Continue'; $output = @(& $exe @arguments 2>&1 | ForEach-Object { "$_" }); $code=$LASTEXITCODE } finally { $ErrorActionPreference=$oldPreference }
 if ($code -ne 0) { throw "$([IO.Path]::GetFileName($exe)) failed ($code): $($output -join ' ')" }
 return ($output -join "`n")
}
function Normalize-Name([string]$name) { return ((($name+'').Trim() -replace '\s+',' ').ToUpperInvariant()) }
function Get-Role([string]$name) {
 $n=Normalize-Name $name
 if ($n -in @('VKBSIM GLADIATOR EVO OT L','VKBSIM GLADIATOR EVO L')) { return 'Left' }
 if ($n -eq 'VKBSIM GLADIATOR EVO R') { return 'Right' }
 return ''
}
function Get-ReleaseAsset([string]$repo,[string]$tag,[string]$pattern,[string]$cache,[bool]$signed,[string]$pinnedHash,[string]$publisher="") {
 $headers=@{'User-Agent'='BlackReach-HOSAS-Installer';Accept='application/vnd.github+json'}
 $api="https://api.github.com/repos/$repo/releases/tags/$tag"
 $rel=Invoke-RestMethod -Uri $api -Headers $headers
 if ($rel.tag_name -cne $tag -or $rel.draft -or $rel.prerelease) { throw "Unexpected release metadata for $repo $tag." }
 $matches=@($rel.assets | Where-Object { $_.name -match $pattern })
 if ($matches.Count -ne 1) { throw "Cannot uniquely identify the official $repo installer asset. Assets: $($rel.assets.name -join ', ')" }
 $a=$matches[0]
 if ($a.name -ne [IO.Path]::GetFileName($a.name) -or !$a.browser_download_url.StartsWith("https://github.com/$repo/releases/download/$tag/",[StringComparison]::OrdinalIgnoreCase)) { throw 'Unexpected asset origin.' }
 $file=Join-Path $cache $a.name
 if (!(Test-Path -LiteralPath $file) -or (Get-Item -LiteralPath $file).Length -ne $a.size) {
   Invoke-WebRequest -UseBasicParsing -Uri $a.browser_download_url -OutFile "$file.partial"
   if ((Get-Item -LiteralPath "$file.partial").Length -ne $a.size) { throw 'Incomplete download.' }
   Move-Item -LiteralPath "$file.partial" -Destination $file -Force
 }
 $hash=(Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
 if ($hash -ne $pinnedHash) { throw "Pinned official asset checksum mismatch: $file. Delete the cached file and retry." }
 if ($a.digest -match '^sha256:([a-fA-F0-9]{64})$') { if ($hash -ne $Matches[1]) { throw "Official asset checksum mismatch: $file" } }

 if ($signed) {
   $sig=Get-AuthenticodeSignature -LiteralPath $file
   if ($sig.Status -ne 'Valid') { throw "Driver installer signature is not valid: $($sig.Status). Do not bypass Windows signing." }
   if($publisher -and $sig.SignerCertificate.Subject -notmatch $publisher){throw 'Unexpected vendor code signing publisher.'}
   Write-Host "Verified vendor signature: $($sig.SignerCertificate.Subject)"
 }
 return $file
}
function Install-Vendor([string]$file,[string[]]$vendorArgs=@()) {
 if ($file.EndsWith('.msi',[StringComparison]::OrdinalIgnoreCase)) {
   $p=Start-Process -FilePath msiexec.exe -ArgumentList ('/i "'+$file+'" /norestart') -Wait -PassThru
 } elseif($vendorArgs.Count) { $p=Start-Process -FilePath $file -ArgumentList $vendorArgs -Wait -PassThru }
 else { $p=Start-Process -FilePath $file -Wait -PassThru }
 if ($p.ExitCode -notin @(0,1641,3010)) { throw "Installer exited $($p.ExitCode)." }
 return $p.ExitCode
}
function Find-Tool([string[]]$paths) {
 $found=@($paths | Where-Object { $_ -and (Test-Path -LiteralPath $_ -PathType Leaf) } | Select-Object -Unique)
 if ($found.Count -gt 0) { return $found[0] }
 return $null
}
function Get-JoystickRecords([xml]$doc) {
 @($doc.SelectNodes('/ActionMaps/actionmap/action/rebind') | Where-Object { $_.GetAttribute('input') -match '^js[12]_' } | ForEach-Object {
 $_.ParentNode.ParentNode.GetAttribute('name')+'|'+$_.ParentNode.GetAttribute('name')+'|'+$_.OuterXml })
}
function Make-Preset([string]$source,[string]$dest,[string]$name,[int]$expected,[bool]$precision=$false) {
 [xml]$doc=Get-Content -LiteralPath $source -Raw
 $before=@(Get-JoystickRecords $doc)
 if ($before.Count -ne $expected) { throw 'Unexpected source record count.' }
 foreach($node in @($doc.SelectNodes('/ActionMaps/CustomisationUIHeader/devices/*[not(self::joystick)]|/ActionMaps/options[not(@type="joystick")]|/ActionMaps/deviceoptions[not(starts-with(@name,"vJoy Device"))]'))) { [void]$node.ParentNode.RemoveChild($node) }
 foreach($node in @($doc.SelectNodes('/ActionMaps/actionmap/action/rebind'))) { if($node.GetAttribute('input') -notmatch '^js[12]_') { [void]$node.ParentNode.RemoveChild($node) } }
 foreach($node in @($doc.SelectNodes('/ActionMaps/actionmap/action[not(rebind)]|/ActionMaps/actionmap[not(action)]'))) { if($node.ParentNode){[void]$node.ParentNode.RemoveChild($node)} }
 foreach($node in @($doc.SelectNodes('/ActionMaps/actionmap[not(action)]'))) { [void]$node.ParentNode.RemoveChild($node) }
 if($precision) {
   $axes=@($doc.SelectNodes('/ActionMaps/deviceoptions[starts-with(@name,"vJoy Device")]/option[@deadzone and (@input="x" or @input="y")]'))
   if($axes.Count -ne 2){throw 'Unexpected precision axis settings.'}
   foreach($a in $axes){$a.SetAttribute('deadzone','0.02')}
 }
 $doc.DocumentElement.SetAttribute('profileName',$name)
 $doc.SelectSingleNode('/ActionMaps/CustomisationUIHeader').SetAttribute('label',$name)
 $doc.Save($dest)
 [xml]$check=Get-Content -LiteralPath $dest -Raw
 $after=@(Get-JoystickRecords $check)
 if($after.Count -ne $expected -or (($before -join "`n") -cne ($after -join "`n"))){throw 'Joystick record preservation failed.'}
 if(@($check.SelectNodes('/ActionMaps/actionmap/action/rebind')|Where-Object {$_.GetAttribute('input') -notmatch '^js[12]_'}).Count){throw 'Non-joystick binding detected.'}
}
function Bind-DeviceGuids([string]$source,[string]$dest,[string]$left,[string]$right) {
 [xml]$doc=Get-Content -LiteralPath $source -Raw
 $expected=@{'Left'=73;'Right'=68}
 $new=@{'Left'=([guid]$left).ToString('D');'Right'=([guid]$right).ToString('D')}
 if ($new.Left -eq $new.Right) {throw 'Both roles cannot share a GUID.'}
 $map=@{}
 foreach($d in @($doc.SelectNodes('/profile/devices/device'))){
   $role=Get-Role $d.'device-name'
   if(!$role -or $map.ContainsKey($role)){throw 'Unexpected source device.'}
   $old=$d.SelectSingleNode('device-id').InnerText
   $count=@($doc.SelectNodes('/profile/inputs/input/device-id')|Where-Object {$_.InnerText -eq $old}).Count
   if($count -ne $expected[$role]){throw "Unexpected $role input count: $count"}
   $map[$role]=@{old=$old;new=$new[$role]}
 }
 if($map.Count -ne 2){throw 'Source must have exactly two sticks.'}
 # One pass prevents a possible left/right GUID collision from cascading.
 foreach($node in @($doc.SelectNodes('//*[not(*)]'))){
   foreach($role in @('Left','Right')){
     if($node.InnerText -eq $map[$role].old){$node.InnerText=$map[$role].new;break}
   }
 }
 foreach($role in @('Left','Right')){
   $count=@($doc.SelectNodes('/profile/inputs/input/device-id')|Where-Object {$_.InnerText -eq $new[$role]}).Count
   if($count -ne $expected[$role]){throw "Device replacement verification failed ($role)"}
 }
 $doc.Save($dest)
}
function Get-VJoyArgs([int]$id,[int]$buttons) { @("$id",'-f','-a','X','Y','Z','RX','RY','RZ','SL0','SL1','-b',"$buttons",'-p','4') }
function Test-VJoyReport([string]$report,[int]$id,[int]$buttons) {
 $line=@($report -split '\r?\n' | Where-Object { $_ -match "^\s*vJoyConfig\s+$id\s" })
 if($line.Count -ne 1){return $false}
 $s=$line[0].ToUpperInvariant()
 if($s -notmatch "\s-B\s+$buttons(?:\s|$)" -or $s -notmatch '\s-P\s+4(?:\s|$)' -or $s -match '\s-E(?:\s|$)'){return $false}
 $m=[regex]::Match($s,'\s-A\s+([A-Z0-9 ]+?)(?=\s+-|$)')
 if(!$m.Success){return $false}
 $axes=@($m.Groups[1].Value.Trim() -split '\s+' | Sort-Object)
 return (($axes -join ' ') -eq 'RX RY RZ SL0 SL1 X Y Z')
}


# Official Gremlin-recommended vJoy package has both CLI and GUI companion tools.
function Get-VJoyInstallArgs {
 @('/TYPE=custom','/COMPONENTS=Apps,Apps\vJoyConf,Apps\vJoyMon,Apps\vJoyFeeder,Apps\vJoyList','/NORESTART')
}
function Get-VJoyToolPaths([string]$name) {
 $roots=@((Join-Path $env:ProgramFiles 'vJoy'))
 foreach($key in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*')){
   $roots+=@(Get-ItemProperty -Path $key -ErrorAction SilentlyContinue | Where-Object {$_.DisplayName -like 'vJoy*' -and $_.InstallLocation} | ForEach-Object {$_.InstallLocation})
 }
 @($roots | Select-Object -Unique | ForEach-Object { Join-Path $_ "x64\$name"; Join-Path $_ $name })
}
function Get-VJoyStatus([string]$report,[int]$id) {
 $pattern="(?im)^\s*Device\s+$id\s*:\s*Status:\s*(FREE|BUSY|OWNED|MISSING|UNKNOWN)\s*$"
 $hits=[regex]::Matches($report,$pattern)
 if($hits.Count -ne 1){return 'UNKNOWN'}
 return $hits[0].Groups[1].Value.ToUpperInvariant()
}
function Assert-VJoyReady([string]$report,[string]$status) {
 foreach($id in 1,2){
   if((Get-VJoyStatus $status $id) -ne 'FREE'){throw "vJoy ID $id not FREE. Check driver, restart Windows and close any vJoy feeder."}
   $buttons=if($id -eq 1){128}else{127}
   if(!(Test-VJoyReport $report $id $buttons)){throw "vJoy ID $id configuration is not verified."}
 }
}
function Get-HidPaths([string]$programFiles) {
 @('Nefarius Software Solutions\HidHide\HidHideCLI.exe','Nefarius Software Solutions\HidHide\x64\HidHideCLI.exe','HidHide\HidHideCLI.exe','HidHide\x64\HidHideCLI.exe' | ForEach-Object {Join-Path $programFiles $_})
}

function Copy-VerifiedPresets([string]$source,[string]$maps) {
 $names=@(Get-ScCanonicalNames)
 $files=@(foreach($name in $names){Get-Item -LiteralPath (Join-Path $source $name)})
 foreach($file in $files){
   $dst=Join-Path $maps $file.Name
   if((Test-Path -LiteralPath $dst) -and ((Get-FileHash -LiteralPath $dst).Hash -ne (Get-FileHash -LiteralPath $file.FullName).Hash)){throw "Existing different preset: $dst"}
 }
 New-Item -ItemType Directory -Path $maps -Force|Out-Null
 foreach($file in $files){
   $dst=Join-Path $maps $file.Name
   if(!(Test-Path -LiteralPath $dst)){Copy-Item -LiteralPath $file.FullName -Destination $dst}
   if((Get-FileHash -LiteralPath $dst).Hash -ne (Get-FileHash -LiteralPath $file.FullName).Hash){throw "Preset copy failed: $dst"}
 }
}
function Test-VCRuntime {
 $key='HKLM:\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64'
 $r=Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue
 return ($null -ne $r -and $r.Installed -eq 1)
}
function Install-VCRuntime([string]$cache) {
 $path=Join-Path $cache 'vc_redist.x64.exe'
 $temp=Join-Path $cache 'vc_redist.download.exe'
 Invoke-WebRequest -UseBasicParsing -Uri 'https://aka.ms/vc14/vc_redist.x64.exe' -OutFile $temp
 $sig=Get-AuthenticodeSignature -LiteralPath $temp
 if($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch '(?i)Microsoft Corporation'){throw 'Microsoft Visual C++ runtime signature verification failed.'}
 Move-Item -LiteralPath $temp -Destination $path -Force
 return (Install-Vendor $path @('/install','/passive','/norestart'))
}

function Assert-GremlinFiles([string]$exe) {
 $dll=Join-Path (Split-Path -Parent $exe) '_internal\vJoyInterface.dll'
 if(!(Test-Path -LiteralPath $exe -PathType Leaf) -or !(Test-Path -LiteralPath $dll -PathType Leaf)){throw 'Gremlin executable or its vJoy interface DLL is missing.'}
 if((Get-FileHash -LiteralPath $exe).Hash -ne '6912b0666cb529afd3e6a90077284c9363b1376d575e473baea672494adaf33e' -or (Get-FileHash -LiteralPath $dll).Hash -ne '199316aaefac95118e869c07e7f332ce492dd9a8b6dac5a3ca20b1d5bb5058a1'){throw 'Gremlin files do not match pinned R16.2 official ZIP. Do not launch.'}
}

# Both vendor commands can exit zero even though the driver is unavailable.
function Get-VJoyRecoveryAction([string]$status,[string]$report,[int[]]$problemCodes=@(),[bool]$attempted=$false,[bool]$hidStarted=$false) {
 $pattern='(?im)^\s*vJoy driver is not installed or disabled\s*$'
 if($status -notmatch $pattern -or $report -notmatch $pattern){return 'NoRepair'}
 if($hidStarted){return 'RollbackFirst'}
 if($problemCodes -contains 22){return 'Disabled'}
 if($problemCodes -contains 48 -or $problemCodes -contains 52){return 'Blocked'}
 if($attempted){return 'AlreadyAttempted'}
 return 'OfferRepair'
}
function Get-VJoyDiagnostic([string]$root) {
 $devices=@(Get-CimInstance Win32_PnPEntity | Where-Object {$_.Name -match '(?i)vJoy' -or $_.Service -eq 'vjoy'})
 $services=@(Get-CimInstance Win32_SystemDriver | Where-Object {$_.Name -eq 'vjoy'})
 $signed=@(Get-CimInstance Win32_PnPSignedDriver | Where-Object {$_.DeviceName -match '(?i)vJoy'})
 $out=Join-Path $root 'vjoy-driver-diagnostic.txt'
 @("Timestamp: $(Get-Date -Format o)","vJoy PnP devices: $($devices.Count)",($devices | Select-Object Name,Status,ConfigManagerErrorCode,PNPDeviceID | Format-List | Out-String),"vJoy driver services: $($services.Count)",($services | Select-Object Name,State,StartMode,PathName | Format-List | Out-String),"Matching PnP signed drivers:",($signed | Select-Object DeviceName,DriverVersion,DriverProviderName,InfName | Format-List | Out-String)) | Set-Content -LiteralPath $out -Encoding UTF8
 try{
   $events=@(Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-CodeIntegrity/Operational';StartTime=(Get-Date).AddDays(-7)} -ErrorAction Stop | Where-Object {$_.Message -match '(?i)vjoy\.sys'} | Select-Object -First 20 TimeCreated,Id,Message)
   "Recent vJoy Code Integrity events: $($events.Count)" | Add-Content -LiteralPath $out
   $events | Format-List | Out-String | Add-Content -LiteralPath $out
 }catch { 'Code Integrity log unavailable or no matching time-window events.' | Add-Content -LiteralPath $out }
 Write-Host "vJoy diagnostic: $out"
 return [pscustomobject]@{problemCodes=@($devices | ForEach-Object {[int]$_.ConfigManagerErrorCode});deviceCount=$devices.Count;serviceCount=$services.Count;path=$out}
}
function Backup-VJoyService([string]$root) {
 $key='HKLM:\SYSTEM\CurrentControlSet\Services\vjoy'
 if(Test-Path -LiteralPath $key){
   $backup=Join-Path $root ('vjoy-service-before-repair-'+(Get-Date -Format 'yyyyMMdd-HHmmssfff')+'.reg')
   [void](Run-Tool (Join-Path $env:SystemRoot 'System32\reg.exe') @('export','HKLM\SYSTEM\CurrentControlSet\Services\vjoy',$backup,'/y'))
   if(!(Test-Path -LiteralPath $backup -PathType Leaf)){throw 'Could not export existing vJoy service registry settings; stopping repair.'}
   Write-Host "Saved vJoy service registry backup: $backup (manual reference only)."
 }
}

# Startup is opt-in and scoped to the current Windows user's Startup folder.
function Get-GremlinLaunchArgs([string]$profile){
 if([string]::IsNullOrWhiteSpace($profile) -or $profile.Contains('"')){throw 'Invalid Gremlin profile path.'}
 return ('--profile "'+$profile+'" --enable')
}
function Get-GremlinStartupLink {
 Join-Path ([Environment]::GetFolderPath('Startup')) 'BlackReach HOSAS - Gremlin.lnk'
}
function Test-GremlinStartupOwner([string]$target,[string]$root){
 return ($target -ieq (Join-Path $root 'Launch.cmd'))
}
function Set-GremlinStartup([string]$root,[bool]$enabled){
 $path=Get-GremlinStartupLink
 $shell=New-Object -ComObject WScript.Shell
 if(Test-Path -LiteralPath $path){
   $link=$shell.CreateShortcut($path)
   if(!(Test-GremlinStartupOwner $link.TargetPath $root) -or $link.Arguments){throw 'Startup shortcut belongs to another configuration; leaving it untouched.'}
   if(!$enabled){Remove-Item -LiteralPath $path -ErrorAction Stop}
 }elseif($enabled){
   $link=$shell.CreateShortcut($path)
   $link.TargetPath=Join-Path $root 'Launch.cmd'
   $link.WorkingDirectory=$root
   $link.Save()
 }
}

# Gremlin R16.2 is portable (the official asset is a ZIP, not an MSI).
# Reuse an exact verified manual installation; other versions are not modified.
function Test-GremlinFiles([string]$exe) {
 if(!$exe){return $false}
 try{Assert-GremlinFiles $exe;return $true}catch{return $false}
}
function Find-VerifiedGremlin([string[]]$paths) {
 foreach($p in @($paths | Where-Object {$_} | Select-Object -Unique)){
   if(Test-GremlinFiles $p){return (Get-Item -LiteralPath $p).FullName}
 }
 return $null
}
function Get-GremlinCandidates([string]$root,[string]$saved) {
 if($saved){$saved}
 $folders=@((Join-Path $root 'Gremlin-R16.2'))
 foreach($base in @($env:ProgramFiles,${env:ProgramFiles(x86)},$env:LOCALAPPDATA,(Join-Path $env:LOCALAPPDATA 'Programs'),(Join-Path $env:USERPROFILE 'Downloads'),([Environment]::GetFolderPath('Desktop')))){
   if(!$base -or !(Test-Path -LiteralPath $base -PathType Container)){continue}
   $folders+=@(Get-ChildItem -LiteralPath $base -Directory -ErrorAction SilentlyContinue | Where-Object {$_.Name -match '(?i)^(joystick[ ._-]*gremlin|gremlin[ ._-]*r?16)'} | ForEach-Object {$_.FullName})
 }
 foreach($folder in @($folders | Select-Object -Unique)){
   if(Test-Path -LiteralPath $folder -PathType Container){
     # Limit searches to application-named directories, including nested ZIP roots.
     Get-ChildItem -LiteralPath $folder -Filter joystick_gremlin.exe -Recurse -File -ErrorAction SilentlyContinue | ForEach-Object {$_.FullName}
   }
 }
 $shell=New-Object -ComObject WScript.Shell
 foreach($start in @([Environment]::GetFolderPath('Programs'),[Environment]::GetFolderPath('CommonPrograms'),[Environment]::GetFolderPath('Desktop'))){
   if(!$start -or !(Test-Path -LiteralPath $start -PathType Container)){continue}
   foreach($link in @(Get-ChildItem -LiteralPath $start -Filter '*Gremlin*.lnk' -Recurse -File -ErrorAction SilentlyContinue)){
     try{$target=$shell.CreateShortcut($link.FullName).TargetPath;if($target -match '(?i)joystick_gremlin\.exe$'){$target}}catch{}
   }
 }
}
function Get-GremlinProfilePath([string]$userHome) {
 Join-Path (Join-Path (Join-Path $userHome 'Joystick Gremlin') 'BlackReach HOSAS') 'BlackReach-Gremlin-06.xml'
}
function Assert-LocalGremlinProfile([string]$path,[string]$left,[string]$right) {
 if(!(Test-Path -LiteralPath $path -PathType Leaf)){throw "Gremlin profile missing: $path"}
 [xml]$doc=Get-Content -LiteralPath $path -Raw
 if($doc.DocumentElement.Name -ne 'profile' -or $doc.DocumentElement.GetAttribute('version') -ne '14'){throw 'Unexpected Gremlin source profile format.'}
 if(([guid]$left) -eq ([guid]$right)){throw 'Duplicate physical stick GUID.'}
 $expected=@{Left=73;Right=68};$ids=@{Left=([guid]$left).ToString('D');Right=([guid]$right).ToString('D')}
 $devices=@($doc.SelectNodes('/profile/devices/device'))
 if($devices.Count -ne 2){throw 'Expected exactly two physical stick definitions.'}
 foreach($role in @('Left','Right')){
   $match=@($devices | Where-Object {(Get-Role $_.'device-name') -eq $role})
   if($match.Count -ne 1 -or $match[0].'device-id' -ne $ids[$role]){throw "Local $role device ID not verified."}
   $count=@($doc.SelectNodes('/profile/inputs/input/device-id') | Where-Object {$_.InnerText -eq $ids[$role]}).Count
   if($count -ne $expected[$role]){throw "Local $role mapped input count not verified."}
 }
}
function Install-VerifiedGremlinProfile([string]$source,[string]$dest,[string]$left,[string]$right,[string]$backupDir,[bool]$replace=$false) {
 $parent=Split-Path -Parent $dest
 New-Item -ItemType Directory -Path $parent -Force | Out-Null
 $temp=Join-Path $parent ('profile-'+[guid]::NewGuid().ToString('N')+'.tmp')
 try{
   Bind-DeviceGuids $source $temp $left $right
   Assert-LocalGremlinProfile $temp $left $right
   [xml]$original=Get-Content -LiteralPath $source -Raw
   [xml]$generated=Get-Content -LiteralPath $temp -Raw
   # Input GUID substitutions must not change the upstream action library.
   if($original.SelectSingleNode('/profile/library').OuterXml -cne $generated.SelectSingleNode('/profile/library').OuterXml){throw 'Action library unexpectedly changed.'}
   $hash=(Get-FileHash -LiteralPath $temp).Hash
   if(Test-Path -LiteralPath $dest -PathType Leaf){
     $oldHash=(Get-FileHash -LiteralPath $dest).Hash
     if($oldHash -ne $hash){
       if(!$replace){throw "PROFILE_CONFLICT: $dest"}
       New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
       $backup=Join-Path $backupDir ('gremlin-profile-before-'+[guid]::NewGuid().ToString('N')+'.xml')
       Copy-Item -LiteralPath $dest -Destination $backup
       if((Get-FileHash -LiteralPath $backup).Hash -ne $oldHash){throw 'Existing Gremlin profile backup did not verify.'}
       # Same-volume atomic replacement prevents a partially written profile.
       [IO.File]::Replace($temp,$dest,[NullString]::Value);Write-Host "Previous local Gremlin profile backed up: $backup"
     }
   }else{Move-Item -LiteralPath $temp -Destination $dest}
   Assert-LocalGremlinProfile $dest $left $right
   if((Get-FileHash -LiteralPath $dest).Hash -ne $hash){throw 'Gremlin profile copy failed verification.'}
   return $hash
 }finally{if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -Force}}
}


function Test-GremlinWindowProfile([string]$title,[string]$profile) {
 if(!$title -or !$profile){return $false}
 return ($title.Trim().Replace('/','\') -ieq $profile.Trim().Replace('/','\'))
}

# Star Citizen's exported control profiles share an embedded profileName.
# Do not infer identity from a similar filename alone, and never scan active actionmaps.
function Get-ScMappingInfo([string]$maps) {
 if(!(Test-Path -LiteralPath $maps -PathType Container)){return}
 foreach($f in @(Get-ChildItem -LiteralPath $maps -File -Filter 'layout_*.xml')){
   if($f.Attributes -band [IO.FileAttributes]::ReparsePoint){continue}
   try{
     $settings=New-Object System.Xml.XmlReaderSettings
     $settings.DtdProcessing=[System.Xml.DtdProcessing]::Prohibit
     $settings.XmlResolver=$null
     $reader=[System.Xml.XmlReader]::Create($f.FullName,$settings)
     try{$doc=New-Object System.Xml.XmlDocument;$doc.XmlResolver=$null;$doc.Load($reader)}finally{$reader.Dispose()}
     if($doc.DocumentElement.Name -cne 'ActionMaps'){continue}
     $identity=$doc.DocumentElement.GetAttribute('profileName').Trim()
     if(!$identity){continue}
     [pscustomobject]@{Path=(Join-Path $maps $f.Name);Name=$f.Name;Identity=$identity;Hash=(Get-FileHash -LiteralPath $f.FullName).Hash;Modified=$f.LastWriteTimeUtc}
   }catch{Write-Warning "Skipping unreadable or invalid exported mapping: $($f.Name)"}
 }
}
function Get-ScCanonicalNames {
 @('layout_BlackReach_Gremlin_06_Clear_exported.xml','layout_BlackReach_Gremlin_06_Standard_exported.xml','layout_BlackReach_Gremlin_06_Precision_exported.xml')
}
function Get-ScPresetConflicts([string]$source,[string]$maps) {
 foreach($name in (Get-ScCanonicalNames)){
   $src=Join-Path $source $name;$dst=Join-Path $maps $name
   if(Test-Path -LiteralPath $dst){
     $file=Get-Item -LiteralPath $dst
     if($file.PSIsContainer -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw "Unsafe preset destination: $dst"}
     $hash=(Get-FileHash -LiteralPath $dst).Hash
     if($hash -ne (Get-FileHash -LiteralPath $src).Hash){
       [pscustomobject]@{Path=$dst;Name=$name;Hash=$hash;Reason='Conflicting current BlackReach filename';Keep=$src;Review=$true}
     }
   }
 }
}
function Get-ScCleanupPlan([string]$source,[string]$maps) {
 $protected=@(Get-ScCanonicalNames)
 # Clean only after the intended current profiles are proven present.
 foreach($n in $protected){
   $src=Join-Path $source $n;$dst=Join-Path $maps $n
   if(!(Test-Path -LiteralPath $dst -PathType Leaf) -or (Get-FileHash -LiteralPath $dst).Hash -ne (Get-FileHash -LiteralPath $src).Hash){throw 'Current Star Citizen presets must verify before cleanup.'}
 }
 $files=@(Get-ScMappingInfo $maps)
 $planned=@{}
 # Only the two historical v0.5 Gremlin identities are confirmed obsolete.
 $retired=@{'BlackReach_Gremlin_05_Clear'='layout_BlackReach_Gremlin_06_Clear_exported.xml';'BlackReach_Gremlin_05_Layout'='layout_BlackReach_Gremlin_06_Standard_exported.xml'}
 foreach($file in $files){
   if($file.Name -in $protected){continue}
   if($retired.ContainsKey($file.Identity) -and $file.Name -match '^layout_BlackReach_Gremlin_05_(Clear|Layout)_exported(?:[ _-]*(?:\(\d+\)|copy(?:[ _-]*\(\d+\))?))?\.xml$'){
     # Older files may contain user edits, so require the reviewed cleanup prompt.
     $planned[$file.Path]=[pscustomobject]@{Path=$file.Path;Name=$file.Name;Hash=$file.Hash;Reason='Superseded BlackReach v0.5 Gremlin profile';Keep=(Join-Path $maps $retired[$file.Identity]);Review=$true}
   }
 }
 # Identical byte-for-byte exports are safe duplicates even if the copied filename differs.
 # A matching embedded name with different content is never silently discarded.
 foreach($group in @($files | Where-Object {!$planned.ContainsKey($_.Path)} | Group-Object Identity)){
   if($group.Count -lt 2){continue}
   $members=@($group.Group)
   $keepers=@($members | Where-Object {$_.Name -in $protected})
   if($keepers.Count -gt 1){throw "Multiple protected mappings share the profile identity $($group.Name); no cleanup."}
   if($keepers.Count -eq 1){$keep=$keepers[0]}
   else{
     $canonical=@($members | Where-Object {$_.Name -ieq ('layout_'+$_.Identity+'_exported.xml')})
     if($canonical.Count -eq 1){$keep=$canonical[0]}
     else{$keep=$members | Sort-Object @{Expression='Modified';Descending=$true},Name | Select-Object -First 1}
   }
   foreach($f in $members){
     if($f.Path -ieq $keep.Path -or $f.Name -in $protected){continue}
     $different=$f.Hash -ne $keep.Hash
     $reason=if($different){'Same profile name, different XML content'}else{'Byte-identical duplicate profile'}
     $planned[$f.Path]=[pscustomobject]@{Path=$f.Path;Name=$f.Name;Hash=$f.Hash;Reason=$reason;Keep=$keep.Path;Review=$different}
   }
 }
 @($planned.Values | Sort-Object Review,Name)
}
function Archive-ScMappingFiles([object[]]$entries,[string]$maps,[string]$backupBase) {
 if(!$entries.Count){return}
 $mapsFull=[IO.Path]::GetFullPath($maps).TrimEnd('\')
 $backupFull=[IO.Path]::GetFullPath($backupBase).TrimEnd('\')
 if($backupFull -ieq $mapsFull -or $backupFull.StartsWith($mapsFull+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Mapping backups must be outside the game mapping directory.'}
 # Revalidate the exact selected paths and hashes before taking anything out of the game folder.
 foreach($entry in $entries){
   $p=[IO.Path]::GetFullPath($entry.Path)
   if([IO.Path]::GetDirectoryName($p) -ine $mapsFull -or [IO.Path]::GetFileName($p) -notlike 'layout_*.xml'){throw "Out-of-scope mapping path: $p"}
   $f=Get-Item -LiteralPath $p
   if($f.PSIsContainer -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint) -or (Get-FileHash -LiteralPath $p).Hash -ne $entry.Hash){throw "Mapping changed since review: $p"}
 }
 $batch=Join-Path $backupFull ('cleanup-'+(Get-Date -Format 'yyyyMMdd-HHmmssfff')+'-'+[guid]::NewGuid().ToString('N').Substring(0,8))
 New-Item -ItemType Directory -Path $batch -Force | Out-Null
 $records=@(foreach($entry in $entries){
   $destination=Join-Path $batch ([IO.Path]::GetFileName($entry.Path))
   Copy-Item -LiteralPath $entry.Path -Destination $destination
   if((Get-FileHash -LiteralPath $destination).Hash -ne $entry.Hash){throw "Mapping backup verification failed: $destination"}
   [pscustomobject]@{OriginalPath=$entry.Path;BackupPath=$destination;SHA256=$entry.Hash;Reason=$entry.Reason;Retained=$entry.Keep}
 })
 $manifest=Join-Path $batch 'manifest.json'
 ConvertTo-Json -InputObject $records -Depth 5 | Set-Content -LiteralPath $manifest -Encoding UTF8
 if(!(Test-Path -LiteralPath $manifest -PathType Leaf)){throw 'Mapping archive manifest was not saved. Originals retained.'}
 # All selected files now have verified backups and original paths recorded.
 foreach($record in $records){
   $f=Get-Item -LiteralPath $record.OriginalPath
   if(($f.Attributes -band [IO.FileAttributes]::ReparsePoint) -or (Get-FileHash -LiteralPath $record.OriginalPath).Hash -ne $record.SHA256){throw "Mapping changed before archive: $($record.OriginalPath)"}
   Remove-Item -LiteralPath $record.OriginalPath -ErrorAction Stop
   if(Test-Path -LiteralPath $record.OriginalPath){throw "Could not archive $($record.OriginalPath)"}
   Write-Host "Archived: $([IO.Path]::GetFileName($record.OriginalPath))"
 }
 Write-Host "Verified backups and restore manifest: $batch" -ForegroundColor Green
 return $batch
}
