# Ruki Masterskoy - self-update (18.12). Runs hourly from Windows Task Scheduler (task "RukiMasterskoy-Obnovlenie"):
# if the version on the page is newer, downloads the zip and replaces the files of the extension folder; manifest.json last -
# the extension notices the new version on disk and reloads itself. ASCII only (Windows PowerShell 5.1 reads it without BOM).
param([string]$Base = 'https://ilnur84984916-prog.github.io/pokupki/')
$ErrorActionPreference = 'Stop'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
$Dir = Split-Path -Parent $MyInvocation.MyCommand.Path
$Ext = Join-Path $Dir 'ruki-masterskoy'
$Log = Join-Path $Dir 'obnovlenie.log'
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
$tmp = $null
try {
  $remote = ([Text.Encoding]::UTF8.GetString((Get-Bytes ($Base + 'ruki-version.txt')))).Trim()
  if ($remote -notmatch '^\d+(\.\d+){0,3}$') { throw "bad version on page: $remote" }
  $local = Get-Version $Ext
  if ($remote -eq $local) { exit 0 }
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
} catch {
  Note ('error: ' + $_.Exception.Message)
  exit 1
} finally {
  if ($tmp -and (Test-Path $tmp)) { Remove-Item -Path $tmp -Recurse -Force -ErrorAction SilentlyContinue }
}
