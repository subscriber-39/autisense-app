param([int]$QaUser = 0, [int]$Attempts = 10, [switch]$FreshData, [switch]$Maps)
$ErrorActionPreference = 'Stop'
$adb = 'C:/Users/muhammadhammad/AppData/Local/Android/sdk/platform-tools/adb.exe'
$package = 'com.example.autism_care_app'
if ($FreshData -and $QaUser -ne 10) { throw 'Fresh-data cleanup is restricted to the dedicated QA user 10.' }
if ($FreshData -and !((& $adb shell pm list users) -match 'UserInfo\{10:AutiSenseReliabilityQA:')) {
  throw 'Dedicated QA user identity is not present; refusing data cleanup.'
}
& $adb shell am switch-user $QaUser | Out-Null
for ($attempt = 1; $attempt -le $Attempts; $attempt++) {
  if ($FreshData) { & $adb shell pm clear --user 10 $package | Out-Null }
  & $adb shell am force-stop --user $QaUser $package | Out-Null
  $watch = [Diagnostics.Stopwatch]::StartNew()
  & $adb shell am start --user $QaUser -n "$package/.MainActivity" | Out-Null
  $appPid = ''
  $lines = @()
  for ($poll = 0; $poll -lt 15; $poll++) {
    Start-Sleep -Seconds 3
    $appPid = ([string](& $adb shell pidof $package)).Trim()
    if (!$appPid) { continue }
    $lines = @(& $adb logcat -d --pid=$appPid -s flutter | Where-Object { $_ -match '\[startup\]' })
    if (($QaUser -eq 0 -and ($lines -match 'Child snapshot received')) -or
        ($QaUser -eq 10 -and ($lines -match 'Auth event: signed out'))) { break }
  }
  $safe = @($lines | Where-Object { $_ -match 'Firebase init:|Auth restore:|Parent load:|Child load:|Dart entry to first frame:|initialization failed|bounded grace' } | ForEach-Object { $_ -replace '^.*\[startup\]', '[startup]' })
  $mapLines = @()
  if ($Maps -and $QaUser -eq 0 -and ($lines -match 'Child snapshot received')) {
    Start-Sleep -Seconds 2
    & $adb shell input tap 738 2200
    for ($poll = 0; $poll -lt 16; $poll++) {
      Start-Sleep -Seconds 3
      $mapLines = @(& $adb logcat -d --pid=$appPid -s flutter | Where-Object { $_ -match '\[referral-map\]' } | ForEach-Object { $_ -replace '^.*\[referral-map\]', '[referral-map]' })
      if ($mapLines -match '\] Ready:|\] Failed') { break }
    }
  }
  [pscustomobject]@{attempt=$attempt;user=$QaUser;freshData=[bool]$FreshData;observedMs=$watch.ElapsedMilliseconds;stages=$safe;authSignedOut=[bool]($lines -match 'Auth event: signed out');childRestored=[bool]($lines -match 'Child snapshot received');hardError=[bool]($lines -match 'Account service initialization failed');map=$mapLines} | ConvertTo-Json -Compress
}
