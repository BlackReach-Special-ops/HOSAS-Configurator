# Offline fixture test; does not access the real game's files.
$ErrorActionPreference='Stop'
$tmp=Join-Path $env:TEMP ('blackreach-fixture-'+[guid]::NewGuid().ToString())
try{
 $live=Join-Path $tmp 'LIVE';$dir=Join-Path $live 'USER\Client\0\Profiles\default';$b=Join-Path $tmp 'backup'
 New-Item -ItemType Directory $dir -Force|Out-Null
 $path=Join-Path $dir 'actionmaps.xml'
 @'
<ActionMaps><ActionProfiles version="1" optionsVersion="2" rebindVersion="2" profileName="default">
 <options type="joystick" instance="1" Product="VKBsim Gladiator EVO OT L {3201231D-0000-0000-0000-504944564944}"/>
 <options type="joystick" instance="2" Product="VKBsim Gladiator EVO R {0200231D-0000-0000-0000-504944564944}"/>
 <actionmap name="spaceship_movement"><action name="v_afterburner"><rebind input="kb1_shift"/><rebind input="js2_button6"/><rebind input="js3_button1"/></action></actionmap>
 <actionmap name="unrelated"><action name="keep_me"><rebind input="js1_button8"/></action></actionmap>
 </ActionProfiles></ActionMaps>
'@ | Set-Content $path -Encoding UTF8
 $old=(Get-FileHash $path).Hash
 $profile=Join-Path $PSScriptRoot 'profiles\layout_BlackReach_HOSAS_50v2_TEST_exported.xml'
 $res=& (Join-Path $PSScriptRoot 'Apply-ActiveProfile.ps1') -Live $live -Profile $profile -Backup $b
 [xml]$new=Get-Content $path -Raw
 $inputs=@($new.SelectNodes("//action[@name='v_afterburner']/rebind")|ForEach-Object{$_.GetAttribute('input')})
 if($inputs -notcontains 'kb1_shift' -or $inputs -notcontains 'js3_button1' -or $inputs -notcontains 'js1_button1' -or $inputs -contains 'js2_button6'){throw 'Merge, preservation or swapped-order test failed.'}
 if((Get-FileHash $res.backupFile).Hash -ne $old){throw 'Backup test failed.'}
 if(!$new.SelectSingleNode("//action[@name='keep_me']/rebind[@input='js1_button8']")){throw 'Unrelated bind not preserved.'}
 # Fresh setup tests: game profile not yet created.
 $fresh=Join-Path $tmp 'fresh'
 $r2=& (Join-Path $PSScriptRoot 'Apply-ActiveProfile.ps1') -Live $fresh -Profile $profile -Backup (Join-Path $tmp 'backup-new')
 if($r2.hadOriginal -or !(Test-Path $r2.path)){throw 'Fresh profile creation failed.'}
 Write-Host 'PASS: merge, backup, reverse device order, keyboard/other device retention, new profile'
}finally{Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue}
