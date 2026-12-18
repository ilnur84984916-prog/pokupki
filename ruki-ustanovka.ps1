# 🖐 «Руки Мастерской» — установка на Windows с самообновлением (18.12; Ильнур: «сделай второй вариант чтобы виндовс подменял
# файлы и расширение перезапускалось»). Без прав администратора: папка в %LOCALAPPDATA%\RukiMasterskoy, задача планировщика
# «RukiMasterskoy-Obnovlenie» раз в час (скрыто, через wscript) сверяет версию на странице и подменяет файлы расширения.
# Запуск — одной строкой в Win+R (см. README Мастерской, «🖐 Руки Мастерской»). Повторный запуск ничего не ломает.
param([string]$Base = 'https://ilnur84984916-prog.github.io/pokupki/', [switch]$БезЗадачи, [switch]$БезОкон)
$ErrorActionPreference = 'Stop'
if ($env:RUKI_BASE) { $Base = $env:RUKI_BASE; $БезЗадачи = $true; $БезОкон = $true }      # проверка установщика (test_ruki_windows.js)
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
$Корень = if ($env:LOCALAPPDATA) { $env:LOCALAPPDATA } else { [Environment]::GetFolderPath('LocalApplicationData') }
$Dir = Join-Path $Корень 'RukiMasterskoy'
$Ext = Join-Path $Dir 'ruki-masterskoy'
$Задача = 'RukiMasterskoy-Obnovlenie'
function Скажи([string]$т, [string]$цвет = 'Gray') { Write-Host $т -ForegroundColor $цвет }
function Конец([int]$код) { if (-not $БезОкон) { Read-Host 'Нажмите Enter, чтобы закрыть окно' | Out-Null }; exit $код }

Скажи '🖐 Руки Мастерской — установка' 'Cyan'
New-Item -ItemType Directory -Force -Path $Dir | Out-Null

# 1. программа обновления (с страницы) и скрытый запуск для планировщика
$w = New-Object Net.WebClient
[IO.File]::WriteAllBytes((Join-Path $Dir 'obnovit.ps1'), $w.DownloadData($Base + 'ruki-obnovit.ps1?t=' + [DateTime]::UtcNow.Ticks))
$vbs = 'CreateObject("WScript.Shell").Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & ' +
       'CreateObject("Scripting.FileSystemObject").GetParentFolderName(WScript.ScriptFullName) & "\obnovit.ps1""", 0, False'
[IO.File]::WriteAllText((Join-Path $Dir 'obnovit.vbs'), $vbs, (New-Object Text.UnicodeEncoding($false, $true)))

# 2. расширение — сейчас же
try { & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Dir 'obnovit.ps1') -Base $Base | Out-Null }
catch { & (Join-Path $Dir 'obnovit.ps1') -Base $Base | Out-Null }        # нет отдельного powershell.exe — здесь же
$mf = Join-Path $Ext 'manifest.json'
if (-not (Test-Path $mf)) {
  Скажи ('❌ Не скачалось. Что случилось — в ' + (Join-Path $Dir 'obnovlenie.log')) 'Red'
  Конец 1
}
$версия = ([Text.Encoding]::UTF8.GetString([IO.File]::ReadAllBytes($mf)) | ConvertFrom-Json).version
Скажи ("✅ Расширение $версия — в папке $Ext") 'Green'

# 3. задача: раз в час, скрыто
if (-not $БезЗадачи) {
  $готово = $false
  try {
    $д = New-ScheduledTaskAction -Execute 'wscript.exe' -Argument ('"' + (Join-Path $Dir 'obnovit.vbs') + '"')
    $т = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(5) -RepetitionInterval (New-TimeSpan -Hours 1)
    $н = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 10)
    Register-ScheduledTask -TaskName $Задача -Action $д -Trigger $т -Settings $н -Description 'Руки Мастерской: новая версия расширения со страницы' -Force | Out-Null
    $готово = $true
  } catch { }
  if (-not $готово) {
    & schtasks.exe /Create /F /SC HOURLY /TN $Задача /TR ('wscript.exe "' + (Join-Path $Dir 'obnovit.vbs') + '"') | Out-Null
    $готово = ($LASTEXITCODE -eq 0)
  }
  if ($готово) { Скажи '✅ Обновление само: раз в час проверяет страницу, новое расширение подхватывает без вас' 'Green' }
  else { Скажи '⚠️ Задачу обновления завести не вышло — обновлять придётся этим же установщиком' 'Yellow' }
}

# 4. что сделать в Chrome (один раз)
try { Set-Clipboard -Value $Ext } catch { }
Скажи ''
Скажи 'Осталось один раз в Chrome (путь к папке уже скопирован):' 'Cyan'
Скажи '  1. Откроется chrome://extensions — справа вверху включите «Режим разработчика».'
Скажи '  2. «Загрузить распакованное расширение» → вставьте путь (Ctrl+V) → «Выбор папки».'
Скажи '  3. Откройте Мастерскую на этом компьютере по ссылке из бота — значок «Руки Мастерской» покажет «на связи».'
Скажи 'Дальше обновления приходят сами; папку не удаляйте и не переносите.' 'Gray'
if (-not $БезОкон) {
  try { Start-Process 'chrome.exe' 'chrome://extensions' } catch { Скажи '  (Chrome не открылся сам — откройте chrome://extensions руками)' 'Yellow' }
}
Конец 0
