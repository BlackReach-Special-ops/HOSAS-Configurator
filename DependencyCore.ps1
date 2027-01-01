# Reused BlackReach installer utility functions; no legacy profile or mapping code.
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
function Get-VJoyArgs([int]$id,[int]$buttons) { @("$id",'-f','-a','X','Y','Z','RX','RY','RZ','SL0','SL1','-b',"$buttons",'-p','4') }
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
function Get-HidPaths([string]$programFiles) {
 @('Nefarius Software Solutions\HidHide\HidHideCLI.exe','Nefarius Software Solutions\HidHide\x64\HidHideCLI.exe','HidHide\HidHideCLI.exe','HidHide\x64\HidHideCLI.exe' | ForEach-Object {Join-Path $programFiles $_})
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

# Native profile only needs X/Y/Z and 64/127 buttons. Preserve compatible
# existing configs (including extra axes/hats); no changes to other IDs.
function Test-NativeVJoyReport([string]$report,[int]$id,[int]$buttons){
 $line=@($report -split '\r?\n'|Where-Object {$_ -match "^\s*vJoyConfig\s+$id\s"})
 if($line.Count -ne 1){return $false}
 $s=$line[0].ToUpperInvariant()
 $n=[regex]::Match($s,'\s-B\s+(\d+)(?:\s|$)')
 if(!$n.Success -or [int]$n.Groups[1].Value -lt $buttons){return $false}
 $m=[regex]::Match($s,'\s-A\s+([A-Z0-9 ]+?)(?=\s+-|$)')
 if(!$m.Success){return $false}
 $axes=$m.Groups[1].Value.Trim() -split '\s+'
 return ('X' -in $axes -and 'Y' -in $axes -and 'Z' -in $axes)
}
function Assert-NativeVJoy([string]$cli){
 $status=Run-Tool $cli @('-t')
 $report=Run-Tool $cli @('-t','-c','1','2')
 foreach($id in 1,2){
   $min=if($id -eq 1){64}else{127}
   if((Get-VJoyStatus $status $id) -ne 'FREE' -or !(Test-NativeVJoyReport $report $id $min)){throw "vJoy ID $id unavailable or not configured for this profile."}
 }
}
function Read-HidEntries([string]$cli,[string]$kind){
 $flag=if($kind -eq 'app'){'--app-list'}else{'--dev-list'}
 $verb=if($kind -eq 'app'){'--app-reg'}else{'--dev-hide'}
 @((Run-Tool $cli @($flag)) -split '\r?\n'|ForEach-Object{if($_ -match ('^\s*'+$verb+'\s+"([^"]+)"')){$Matches[1]}})
}
function Get-NativePair([string]$cli,[string]$probe){
 $registered=@(Read-HidEntries $cli 'app')
 $added=$false
 try{
   if((Run-Tool $cli @('--cloak-state')).Trim() -eq '--cloak-on' -and $probe -notin $registered){Run-Tool $cli @('--app-reg',$probe)|Out-Null;$added=$true}
   $raw=Run-Tool $probe @()
   $rows=@(foreach($line in $raw -split '\r?\n'){if($line -match '^([0-9a-fA-F-]{36})\t([^\t]+)\t(.*)$'){[pscustomobject]@{guid=$Matches[1];product=$Matches[2];instance=$Matches[3];role=(Get-Role $Matches[2])}}})
   $pair=@{}
   foreach($role in @('Left','Right')){
     $hits=@($rows|Where-Object{$_.role -eq $role})
     if($hits.Count -ne 1){throw "Expected one $role VKB; found $($hits.Count). Connect both and check hardware names."}
     $pair[$role]=$hits[0]
   }
   return $pair
 }finally{if($added){Run-Tool $cli @('--app-unreg',$probe)|Out-Null}}
}
function Get-NativeEndpoints([string]$cli){
 $groups=(Run-Tool $cli @('--dev-gaming'))|ConvertFrom-Json
 $chosen=@()
 foreach($role in @('Left','Right')){
   $eligible=@(foreach($g in $groups){foreach($d in $g.devices){
     if($d.present -and $d.gamingDevice -and $d.deviceInstancePath -match '^HID\\' -and ((Get-Role $d.product) -eq $role -or (Get-Role $g.friendlyName) -eq $role)){$d.deviceInstancePath}
   }})
   $eligible=@($eligible|Select-Object -Unique)
   if($eligible.Count -ne 1){throw "HidHide cannot uniquely identify the $role VKB gaming endpoint. No cloak change."}
   $chosen+=$eligible[0]
 }
 if($chosen[0] -eq $chosen[1]){throw 'Duplicate HID endpoints.'}
 return $chosen
}
function Save-Json([string]$path,$data){
 $data|ConvertTo-Json -Depth 10|Set-Content -LiteralPath "$path.tmp" -Encoding UTF8
 Move-Item -LiteralPath "$path.tmp" -Destination $path -Force
}

# Read-only classification of exported profiles. Never scan active actionmaps,
# config folders, user.cfg, or Wingman AI application directories.
function Get-MappingInventory([string]$maps,[string]$current=''){
 if(!(Test-Path -LiteralPath $maps -PathType Container)){return @()}
 $rows=@(foreach($f in Get-ChildItem -LiteralPath $maps -Filter 'layout_*.xml' -File){
   if($f.Attributes -band [IO.FileAttributes]::ReparsePoint){continue}
   if($f.Length -gt 20000000){continue}
   try{
     $settings=New-Object System.Xml.XmlReaderSettings
     $settings.DtdProcessing=[System.Xml.DtdProcessing]::Prohibit;$settings.XmlResolver=$null
     $reader=[System.Xml.XmlReader]::Create($f.FullName,$settings)
     try{$xml=New-Object System.Xml.XmlDocument;$xml.XmlResolver=$null;$xml.Load($reader)}finally{$reader.Close()}
     if($xml.DocumentElement.Name -ne 'ActionMaps'){continue}
     $keys=@($xml.SelectNodes('//rebind')|ForEach-Object{$_.GetAttribute('input')})
     $keyboard=@($keys|Where-Object{$_ -match '^(?i:kb\d*_|mouse\d*_)'}).Count -gt 0
     $joystick=@($keys|Where-Object{$_ -match '^(?i:js\d+_)'}).Count -gt 0
     $kind=if($keyboard -and $joystick){'mixed keyboard/mouse + joystick'}elseif($keyboard){'keyboard/mouse'}elseif($joystick){'joystick'}else{'other/empty'}
     $name=$xml.DocumentElement.GetAttribute('profileName')
     $protected=($f.FullName -ieq $current -or ($f.Name+' '+$name) -match '(?i)wingman|native_advanced_v03')
     $legacy=($f.Name+' '+$name) -match '(?i)BlackReach[_ -]?(?:Gremlin[_ -]?06|Native[_ -]Advanced[_ -](?:Standard|Precision))|layout_(?:ENH_NXT|SUB_Clear)_'
     [pscustomobject]@{name=$f.Name;path=$f.FullName;kind=$kind;profile=$name;hash=(Get-FileHash -LiteralPath $f.FullName).Hash;protected=$protected;legacy=$legacy;duplicate=$false}
   }catch{Write-Warning "Skipped unreadable/non-profile XML: $($f.Name)"}
 })
 foreach($g in @($rows|Group-Object hash|Where-Object{$_.Count -gt 1})){foreach($r in $g.Group){$r.duplicate=$true}}
 return @($rows|Sort-Object -Property @{Expression='protected';Descending=$false},@{Expression='legacy';Descending=$true},@{Expression='duplicate';Descending=$true},name)
}
function Archive-MappingSelection([string]$maps,[string]$archive,[object[]]$rows,[string]$current=''){
 if(!$rows.Count){return @()}
 $mapRoot=[IO.Path]::GetFullPath($maps).TrimEnd([IO.Path]::DirectorySeparatorChar)
 $archiveRoot=[IO.Path]::GetFullPath($archive).TrimEnd([IO.Path]::DirectorySeparatorChar)
 if($archiveRoot -ieq $mapRoot -or $archiveRoot.StartsWith($mapRoot+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)){throw 'Archive must be outside active Mappings directory.'}
 # Revalidate every selection against fresh inventory before changing files.
 $fresh=@(Get-MappingInventory $maps $current)
 $selected=@()
 foreach($row in $rows){
   $hits=@($fresh|Where-Object{$_.path -ieq $row.path -and $_.hash -eq $row.hash -and !$_.protected})
   if($hits.Count -ne 1){throw "Export changed, is protected, or could not be verified: $($row.name)"}
   $selected+=$hits[0]
 }
 if(@($selected.path|Select-Object -Unique).Count -ne $selected.Count){throw 'Duplicate selection.'}
 New-Item -ItemType Directory -Path $archive -ErrorAction Stop|Out-Null
 $manifest=@()
 foreach($r in $selected){
   $dest=Join-Path $archive $r.name
   Copy-Item -LiteralPath $r.path -Destination $dest -ErrorAction Stop
   if((Get-FileHash -LiteralPath $dest).Hash -ne $r.hash){throw "Archive verification failed: $($r.name)"}
   $manifest+=[pscustomobject]@{source=$r.path;archive=$dest;sha256=$r.hash;kind=$r.kind}
 }
 # All backups verified and manifest persisted BEFORE deleting any originals.
 Save-Json (Join-Path $archive 'manifest.json') $manifest
 foreach($r in $selected){
   $f=Get-Item -LiteralPath $r.path -ErrorAction Stop
   if(($f.Attributes -band [IO.FileAttributes]::ReparsePoint) -or (Get-FileHash -LiteralPath $r.path).Hash -ne $r.hash){throw "Export changed during archive: $($r.name). Verified backups retained."}
   Remove-Item -LiteralPath $r.path -ErrorAction Stop
 }
 return $manifest
}
function Review-MappingExports([string]$maps,[string]$root,[string]$current=''){
 $rows=@(Get-MappingInventory $maps $current)
 if(!$rows.Count){Write-Host 'No exported layouts found for cleanup.';return}
 Write-Host 'Review Star Citizen exported profiles only. Active actionmaps and Wingman AI settings are untouched.' -ForegroundColor Cyan
 for($i=0;$i -lt $rows.Count;$i++){
   $r=$rows[$i];$flag=if($r.protected){'PROTECTED'}elseif($r.legacy){'OLD PROFILE'}elseif($r.duplicate){'EXACT DUPLICATE'}else{'UNIQUE / REVIEW'}
   Write-Host ("[{0}] {1} | {2} | {3}" -f ($i+1),$r.name,$r.kind,$flag)
 }
 $choice=Read-Host 'Enter comma-separated numbers of exports to archive, or Enter to keep everything'
 if([string]::IsNullOrWhiteSpace($choice)){return}
 if($choice -notmatch '^\s*\d+(?:\s*,\s*\d+)*\s*$'){throw 'Invalid selection. Nothing archived.'}
 $ids=@($choice -split ','|ForEach-Object{[int]$_.Trim()}|Select-Object -Unique)
 if(@($ids|Where-Object{$_ -lt 1 -or $_ -gt $rows.Count}).Count){throw 'Selection out of range. Nothing archived.'}
 $selected=@($ids|ForEach-Object{$rows[$_-1]})
 if(@($selected|Where-Object{$_.protected}).Count){throw 'A protected profile was selected. Nothing archived.'}
 Write-Host ('Selected exports: '+($selected.name -join ', '))
 if((Read-Host 'Type ARCHIVE to back up selected exports outside the game directory, then remove the originals') -cne 'ARCHIVE'){return}
 $archive=Join-Path $root ('export-archive-'+(Get-Date -Format 'yyyyMMdd-HHmmssfff'))
 $restored=@(Archive-MappingSelection $maps $archive $selected $current)
 Write-Host "Archived $($restored.Count) exported profiles to $archive. Restore by copying the desired XML back to Mappings."
}
