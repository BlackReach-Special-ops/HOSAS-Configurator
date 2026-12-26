# Apply only the two VKB joystick instances to the game's active profile.
param([Parameter(Mandatory=$true)][string]$Live,
      [Parameter(Mandatory=$true)][string]$Profile,
      [Parameter(Mandatory=$true)][string]$Backup,
      [ValidateSet('RightFirst','LeftFirst')][string]$UnidentifiedOrder='RightFirst')
$ErrorActionPreference='Stop'
if (Get-Process StarCitizen -ErrorAction SilentlyContinue) {throw 'Game must be closed.'}
$path=Join-Path $Live 'USER\Client\0\Profiles\default\actionmaps.xml'
$exists=Test-Path -LiteralPath $path
$source=New-Object System.Xml.XmlDocument
$source.Load($Profile)
$src=$source.SelectSingleNode('/ActionMaps')
if (!$src -or $src.GetAttribute('version') -ne '1') {throw 'Unsupported source export.'}
$doc=New-Object System.Xml.XmlDocument
$doc.PreserveWhitespace=$false
if ($exists) {$doc.Load($path)} else {$doc.LoadXml('<ActionMaps><ActionProfiles version="1" optionsVersion="2" rebindVersion="2" profileName="default"><modifiers /></ActionProfiles></ActionMaps>')}
$active=$doc.SelectSingleNode('/ActionMaps/ActionProfiles')
if (!$active -or $active.GetAttribute('version') -ne '1' -or $active.GetAttribute('rebindVersion') -ne '2') {throw 'Unrecognised active profile schema. Use the native game import instead; original unchanged.'}
if ($doc.SelectNodes('/ActionMaps/ActionProfiles').Count -ne 1) {throw 'Multiple active profile nodes; manual import required.'}
$rightId='0200231D-0000-0000-0000-504944564944'
$leftId='3201231D-0000-0000-0000-504944564944'
$one=$active.SelectSingleNode("options[@type='joystick' and @instance='1']")
$two=$active.SelectSingleNode("options[@type='joystick' and @instance='2']")
$p1=if($one){$one.GetAttribute('Product')}else{''}
$p2=if($two){$two.GetAttribute('Product')}else{''}
# Other hardware in either slot: never replace it automatically.
foreach($prod in @($p1,$p2)) {
 if ($prod -and $prod -notmatch [regex]::Escape($rightId) -and $prod -notmatch [regex]::Escape($leftId)) {throw 'Nonmatching joystick product in slots 1/2. Manual import required to protect other controllers.'}
}
$swap=$UnidentifiedOrder -eq 'LeftFirst'
if ($p1 -match [regex]::Escape($leftId) -or $p2 -match [regex]::Escape($rightId)) {$swap=$true}
if ($p1 -match [regex]::Escape($rightId) -or $p2 -match [regex]::Escape($leftId)) {
 if ($p1 -match [regex]::Escape($leftId) -or $p2 -match [regex]::Escape($rightId)) {throw 'Ambiguous VKB device IDs. Manual import required.'}
 $swap=$false
}
$instance=@{'1'='1';'2'='2'}
if ($swap){$instance=@{'1'='2';'2'='1'}}
foreach($opt in $src.SelectNodes("options[@type='joystick']")) {
 $n=$instance[$opt.GetAttribute('instance')]
 $target=$active.SelectSingleNode("options[@type='joystick' and @instance='$n']")
 if (!$target){
   $target=$doc.CreateElement('options');$target.SetAttribute('type','joystick');$target.SetAttribute('instance',$n)
   $anchor=$active.SelectSingleNode('modifiers|actionmap')
   if ($anchor){[void]$active.InsertBefore($target,$anchor)}else{[void]$active.AppendChild($target)}
 }
 if (!$target.GetAttribute('Product')) {$target.SetAttribute('Product',$opt.GetAttribute('Product'))}
 foreach ($child in $opt.ChildNodes) {
   if ($child.NodeType -eq 'Element' -and !$target.SelectSingleNode($child.Name)){[void]$target.AppendChild($doc.ImportNode($child,$true))}
 }
}
$changed=0
$applied=@{}
foreach ($sm in $src.SelectNodes('actionmap')) {
 $name=$sm.GetAttribute('name')
 $am=$active.SelectSingleNode("actionmap[@name='$name']")
 foreach ($sa in $sm.SelectNodes('action')) {
  $rebinds=@($sa.SelectNodes('rebind') | Where-Object {$_.GetAttribute('input') -match '^js[12]_'})
  if ($rebinds.Count -eq 0){continue}
  if (!$am){$am=$doc.CreateElement('actionmap');$am.SetAttribute('name',$name);[void]$active.AppendChild($am)}
  $aname=$sa.GetAttribute('name')
  $a=$am.SelectSingleNode("action[@name='$aname']")
  if (!$a){$a=$doc.CreateElement('action');$a.SetAttribute('name',$aname);[void]$am.AppendChild($a)}
  foreach ($old in @($a.SelectNodes('rebind') | Where-Object {$_.GetAttribute('input') -match '^js[12]_'})){[void]$a.RemoveChild($old)}
  foreach ($rb in $rebinds) {
   $copy=$doc.ImportNode($rb,$true)
   $inp=$rb.GetAttribute('input')
   $idx=$inp.Substring(2,1)
   $copy.SetAttribute('input',('js'+$instance[$idx]+$inp.Substring(3)))
   [void]$a.AppendChild($copy)
  }
  $applied[$name+'/'+$aname]=$true
  $changed++
 }
}
# Report existing unrelated binds for these devices, and exact same-map collisions with new binds.
$unrelated=@()
$collisions=@()
foreach($am in $active.SelectNodes('actionmap')){
 $mn=$am.GetAttribute('name');$seen=@{}
 foreach($a in $am.SelectNodes('action')){
  $an=$a.GetAttribute('name');$key=$mn+'/'+$an
  foreach($rb in $a.SelectNodes('rebind')){
   $inp=$rb.GetAttribute('input')
   if($inp -notmatch '^js[12]_.+\S$'){continue}
   if(!$applied.ContainsKey($key)){$unrelated+="$key : $inp"}
   if(!$seen.ContainsKey($inp)){$seen[$inp]=@()}
   $seen[$inp]+=$key
  }
 }
 foreach($inp in $seen.Keys){
  $keys=@($seen[$inp] | Select-Object -Unique)
  if ($keys.Count -gt 1 -and @($keys | Where-Object {!$applied.ContainsKey($_)}).Count -gt 0 -and @($keys | Where-Object {$applied.ContainsKey($_)}).Count -gt 0){$collisions+="$inp : $($keys -join ', ')"}
 }
}
New-Item -ItemType Directory -Path (Split-Path $path),$Backup -Force | Out-Null
$original=Join-Path $Backup 'actionmaps-before.xml'
if ($exists){Copy-Item -LiteralPath $path -Destination $original; if ((Get-FileHash $original).Hash -ne (Get-FileHash $path).Hash){throw 'Active profile backup mismatch.'}}
$report=Join-Path $Backup 'active-merge-report.txt'
@("Applied action entries: $changed","Device order (SC): $(if($swap){'left/right'}else{'right/left'})","Retained unrelated joystick bindings: $($unrelated.Count)","Potential collisions with retained bindings: $($collisions.Count)",'--- Potential same-context collisions ---') + $collisions + @('--- Retained unrelated binds ---') + $unrelated | Set-Content -LiteralPath $report -Encoding UTF8
$tmp=Join-Path (Split-Path $path) ('blackreach-'+[guid]::NewGuid().ToString()+'.tmp')
try {
  $settings=New-Object System.Xml.XmlWriterSettings
  $settings.Indent=$true;$settings.Encoding=New-Object System.Text.UTF8Encoding($false)
  $writer=[System.Xml.XmlWriter]::Create($tmp,$settings)
  try{$doc.Save($writer)}finally{$writer.Dispose()}
  $check=New-Object System.Xml.XmlDocument;$check.Load($tmp)
  if(!$check.SelectSingleNode('/ActionMaps/ActionProfiles')){throw 'Active output validation failed.'}
  if ($exists){[System.IO.File]::Replace($tmp,$path,$null)}else{[System.IO.File]::Move($tmp,$path)}
}finally{if(Test-Path -LiteralPath $tmp){Remove-Item -LiteralPath $tmp -Force}}
[pscustomobject]@{path=$path;hadOriginal=$exists;backupFile=$original;report=$report;actions=$changed;collisions=$collisions.Count;swapped=$swap;hash=(Get-FileHash $path).Hash}
