# Ruki Masterskoy - self-update (18.12). Runs hourly from Windows Task Scheduler (task "RukiMasterskoy-Obnovlenie"):
# if the version on the page is newer, downloads the zip and replaces the files of the extension folder; manifest.json last -
# the extension notices the new version on disk and reloads itself. ASCII only (Windows PowerShell 5.1 reads it without BOM).
# 19.12 (whole computer): also keeps ruki-pc.ps1 (the Windows program Chrome starts for "system" commands - native messaging)
# next to it, registers it for Chrome (HKCU, no admin) for the extension id(s) of this folder, and updates itself.
param([string]$Base = 'https://ilnur84984916-prog.github.io/pokupki/')
$ErrorActionPreference = 'Stop'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
$Dir = Split-Path -Parent $MyInvocation.MyCommand.Path
$Ext = Join-Path $Dir 'ruki-masterskoy'
$Log = Join-Path $Dir 'obnovlenie.log'
$HostName = 'ru.ilnur849.ruki'
function Note([string]$t) {
  Add-Content -Path $Log -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm') + ' ' + $t)
  if ((Get-Item $Log).Length -gt 200KB) { $tail = Get-Content $Log -Tail 200; Set-Content -Path $Log -Value $tail }
}
function Get-Bytes([string]$url) {
  $w = New-Object Net.WebClient
  $w.Headers.Add('Cache-Control', 'no-cache')
  return $w.DownloadData($url + '?t=' + [DateTime]::UtcNow.Ticks)
}
function Get-Version([string]$folder) {
  $mf = Join-Path $folder 'manifest.json'
  if (-not (Test-Path $mf)) { return '' }
  return [string](([Text.Encoding]::UTF8.GetString([IO.File]::ReadAllBytes($mf))) | ConvertFrom-Json).version
}
function Same-Bytes([string]$file, [byte[]]$b) {
  if (-not (Test-Path -LiteralPath $file)) { return $false }
  $a = [IO.File]::ReadAllBytes($file)
  if ($a.Length -ne $b.Length) { return $false }
  for ($i = 0; $i -lt $a.Length; $i++) { if ($a[$i] -ne $b[$i]) { return $false } }
  return $true
}
# Chrome id of an unpacked extension = first 16 bytes of SHA-256 of its folder path (UTF-16 on Windows, drive letter upper), 0-f -> a-p
function Ext-Id([string]$p) {
  $p = $p.TrimEnd('\')
  if ($p.Length -ge 2 -and $p[1] -eq ':' -and $p.Substring(0, 1) -cmatch '[a-z]') { $p = $p.Substring(0, 1).ToUpper() + $p.Substring(1) }
  $h = [Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::Unicode.GetBytes($p))
  $s = ''
  for ($i = 0; $i -lt 16; $i++) { $s += [string][char](97 + ($h[$i] -shr 4)) + [string][char](97 + ($h[$i] -band 15)) }
  return $s
}
# ids Chrome actually gave this folder (all profiles) - from its Preferences files
function Find-Ids([string]$folder) {
  $root = if ($env:RUKI_CHROME_DATA) { $env:RUKI_CHROME_DATA } else { Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data' }
  $want = $folder.TrimEnd('\', '/').ToLower()
  $found = @()
  if (-not (Test-Path -LiteralPath $root)) { return $found }
  foreach ($prof in @(Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue)) {
    foreach ($name in @('Secure Preferences', 'Preferences')) {
      $f = Join-Path $prof.FullName $name
      if (-not (Test-Path -LiteralPath $f)) { continue }
      try {
        $o = [Text.Encoding]::UTF8.GetString([IO.File]::ReadAllBytes($f)) | ConvertFrom-Json
        if ($null -eq $o.extensions -or $null -eq $o.extensions.settings) { continue }
        foreach ($p in $o.extensions.settings.PSObject.Properties) {
          $path = [string]$p.Value.path
          if ($p.Name -match '^[a-p]{32}$' -and $path -and $path.TrimEnd('\', '/').ToLower() -eq $want) { $found += $p.Name }
        }
      } catch { }
    }
  }
  return $found
}
function Register-Pc {
  $pc = Join-Path $Dir 'ruki-pc.ps1'
  if (-not (Test-Path -LiteralPath $pc)) { return }
  $bat = Join-Path $Dir 'ruki-pc.bat'
  $b = [Text.Encoding]::ASCII.GetBytes("@echo off`r`npowershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"%~dp0ruki-pc.ps1`" %*`r`n")
  if (-not (Same-Bytes $bat $b)) { [IO.File]::WriteAllBytes($bat, $b) }
  $chrome = @(Find-Ids $Ext)
  $ids = @(@(Ext-Id $Ext) + $chrome | Select-Object -Unique)
  [IO.File]::WriteAllText((Join-Path $Dir 'chrome-ids.txt'), (($chrome | Select-Object -Unique) -join "`r`n"))
  $man = [ordered]@{ name = $HostName; description = 'Ruki Masterskoy - whole computer (screen, mouse, windows, Start, PowerShell)'; path = $bat
                     type = 'stdio'; allowed_origins = @($ids | ForEach-Object { 'chrome-extension://' + $_ + '/' }) }
  $mfPath = Join-Path $Dir 'ruki-pc.json'
  $mb = (New-Object Text.UTF8Encoding($false)).GetBytes(($man | ConvertTo-Json -Depth 4))
  $changed = $false
  if (-not (Same-Bytes $mfPath $mb)) { [IO.File]::WriteAllBytes($mfPath, $mb); $changed = $true }
  if ($env:RUKI_REESTR) {
    if (-not (Test-Path -LiteralPath $env:RUKI_REESTR) -or (Get-Content -LiteralPath $env:RUKI_REESTR -Raw).Trim() -ne $mfPath) { Set-Content -LiteralPath $env:RUKI_REESTR -Value $mfPath; $changed = $true }
  } else {
    $key = 'HKCU:\Software\Google\Chrome\NativeMessagingHosts\' + $HostName
    $now = ''
    try { $now = [string](Get-Item -LiteralPath $key -ErrorAction Stop).GetValue('') } catch { }
    if ($now -ne $mfPath) { New-Item -Path $key -Value $mfPath -Force | Out-Null; $changed = $true }
  }
  if ($changed) { Note ('pc host registered for ' + ($ids -join ', ')) }
}
$tmp = $null
$code = 0
try {
  $remote = ([Text.Encoding]::UTF8.GetString((Get-Bytes ($Base + 'ruki-version.txt')))).Trim()
  if ($remote -notmatch '^\d+(\.\d+){0,3}$') { throw "bad version on page: $remote" }
  $local = Get-Version $Ext
  $updated = $false
  if ($remote -ne $local) {
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('ruki-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tmp | Out-Null
    $zip = Join-Path $tmp 'ruki.zip'
    [IO.File]::WriteAllBytes($zip, (Get-Bytes ($Base + 'ruki-masterskoy.zip')))
    Expand-Archive -Path $zip -DestinationPath $tmp -Force
    $src = Join-Path $tmp 'ruki-masterskoy'
    $new = Get-Version $src
    if ($new -ne $remote) { throw "zip has $new, page says $remote (page cache) - next hour" }
    New-Item -ItemType Directory -Force -Path $Ext | Out-Null
    Get-ChildItem -Path $src -File | Where-Object { $_.Name -ne 'manifest.json' } | ForEach-Object { Copy-Item -Path $_.FullName -Destination $Ext -Force }
    Copy-Item -Path (Join-Path $src 'manifest.json') -Destination $Ext -Force
    Note ("updated " + $(if ($local) { $local } else { '(none)' }) + " -> $remote")
    $updated = $true
  }
  # the Windows program and this updater - every hour, by content (29.12: ruki-pc 1.3 was on the page, but waited for a new extension version)
  $pc = Join-Path $Dir 'ruki-pc.ps1'
  if ($true) {
    $b = Get-Bytes ($Base + 'ruki-pc.ps1')
    $t = [Text.Encoding]::UTF8.GetString($b)
    if ($b.Length -lt 3 -or $b[0] -ne 0xEF -or $b[1] -ne 0xBB -or $t -notmatch 'native messaging') { throw 'ruki-pc.ps1 on page looks wrong' }
    if (-not (Same-Bytes $pc $b)) { [IO.File]::WriteAllBytes($pc, $b); Note 'ruki-pc.ps1 updated' }
    $b = Get-Bytes ($Base + 'ruki-obnovit.ps1')
    $t = [Text.Encoding]::ASCII.GetString($b)
    $me = $MyInvocation.MyCommand.Path
    if ($t -match 'Ruki Masterskoy - self-update' -and $t -match 'Register-Pc' -and -not (Same-Bytes $me $b)) { [IO.File]::WriteAllBytes($me, $b); Note 'updater updated' }
  }
} catch {
  Note ('error: ' + $_.Exception.Message)
  $code = 1
} finally {
  if ($tmp -and (Test-Path $tmp)) { Remove-Item -Path $tmp -Recurse -Force -ErrorAction SilentlyContinue }
}
try { Register-Pc } catch { Note ('pc host error: ' + $_.Exception.Message); $code = 1 }
exit $code
