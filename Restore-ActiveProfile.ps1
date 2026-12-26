$ErrorActionPreference='Stop'
try{
 if(Get-Process StarCitizen -ErrorAction SilentlyContinue){throw 'Close Star Citizen first.'}
 $state=Get-Content (Join-Path $env:LOCALAPPDATA 'BlackReach-HOSAS\install.json') -Raw | ConvertFrom-Json
 $a=$state.active
 if(!$a -or !$a.path){throw 'No automatic active-profile installation recorded.'}
 if((Read-Host 'Restore the active profile from before the last BlackReach setup? [y/N]') -ne 'y'){exit 0}
 if(Test-Path -LiteralPath $a.path){
  $copy=Join-Path $state.backup ('actionmaps-before-rollback-'+(Get-Date -Format yyyyMMdd-HHmmssfff)+'.xml')
  Copy-Item -LiteralPath $a.path -Destination $copy
 }
 if($a.hadOriginal){
  if(!(Test-Path -LiteralPath $a.backupFile)){throw 'Original backup unavailable.'}
  Copy-Item -LiteralPath $a.backupFile -Destination $a.path -Force
 }elseif(Test-Path -LiteralPath $a.path){Remove-Item -LiteralPath $a.path -Force}
 Write-Host 'Active profile restored. Switch JoyToKey back to your previous configuration separately.'
}catch{Write-Host $_.Exception.Message -ForegroundColor Red;exit 1}
