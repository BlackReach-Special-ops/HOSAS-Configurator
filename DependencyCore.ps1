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
