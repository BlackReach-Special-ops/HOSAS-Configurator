$ErrorActionPreference = 'Stop'
function Require-Closed {
 if (Get-Process StarCitizen,JoyToKey,joystick_gremlin -ErrorAction SilentlyContinue) { throw 'Close Star Citizen, JoyToKey and Joystick Gremlin first. No application will be forcibly stopped.' }
}
function Run-Tool([string]$exe,[string[]]$arguments) {
 $output = @(& $exe @arguments 2>&1 | ForEach-Object { "$_" })
 if ($LASTEXITCODE -ne 0) { throw "$([IO.Path]::GetFileName($exe)) failed ($LASTEXITCODE): $($output -join ' ')" }
 return ($output -join "`n")
}
function Normalize-Name([string]$name) { return ((($name+'').Trim() -replace '\s+',' ').ToUpperInvariant()) }
function Get-Role([string]$name) {
 $n=Normalize-Name $name
 if ($n -in @('VKBSIM GLADIATOR EVO OT L','VKBSIM GLADIATOR EVO L')) { return 'Left' }
 if ($n -eq 'VKBSIM GLADIATOR EVO R') { return 'Right' }
 return ''
}
function Get-ReleaseAsset([string]$repo,[string]$tag,[string]$pattern,[string]$cache,[bool]$signed) {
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
 if ($a.digest -match '^sha256:([a-fA-F0-9]{64})$') { if ($hash -ne $Matches[1]) { throw "Official asset checksum mismatch: $file" } }
 elseif (!$signed) { if ((Read-Host "Release API has no SHA256 for $($a.name); official HTTPS asset hash is $hash. Type TRUST to proceed") -cne 'TRUST') { throw 'Unsigned asset not accepted.' } }
 if ($signed) {
   $sig=Get-AuthenticodeSignature -LiteralPath $file
   if ($sig.Status -ne 'Valid') { throw "Driver installer signature is not valid: $($sig.Status). Do not bypass Windows signing." }
   Write-Host "Verified vendor signature: $($sig.SignerCertificate.Subject)"
 }
 return $file
}
function Install-Vendor([string]$file) {
 if ($file.EndsWith('.msi',[StringComparison]::OrdinalIgnoreCase)) {
   $p=Start-Process -FilePath msiexec.exe -ArgumentList ('/i "'+$file+'" /norestart') -Wait -PassThru
 } else { $p=Start-Process -FilePath $file -Wait -PassThru }
 if ($p.ExitCode -notin @(0,1641,3010)) { throw "Installer exited $($p.ExitCode)." }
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
