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
# 19.12 весь компьютер: программу для Windows (ruki-pc.ps1) обновлялка кладёт рядом и прописывает для Chrome — он сам её запускает
if (Test-Path (Join-Path $Dir 'ruki-pc.ps1')) {
  Скажи '✅ Весь компьютер: программа для Windows поставлена — Chrome запускает её сам, когда агенту нужны экран, мышь, окна, «Пуск» или PowerShell.' 'Green'
  Скажи '   Остановить Руки в любой момент: мышь в левый верхний угол экрана. Пароли, банки и оплату Руки не трогают.' 'Gray'
} else { Скажи ('⚠️ Программа для всего компьютера не скачалась — пока Руки работают только в Chrome. Что случилось — в ' + (Join-Path $Dir 'obnovlenie.log')) 'Yellow' }
$ВChrome = [bool]((Get-Content -LiteralPath (Join-Path $Dir 'chrome-ids.txt') -Raw -ErrorAction SilentlyContinue) -match '[a-p]{32}')

# 2а. имя компьютера (19.12; Ильнур: «Делай компьютеры») — «Ноутбук», «Кафе»: в теме Мастерской потом «через кафе: …». Один раз:
# komp.json рядом с расширением (обновление его не трогает); расширение берёт имя оттуда. Поменять — в окошке «Рук».
$Имя = Join-Path $Ext 'komp.json'
if (-not (Test-Path $Имя)) {
  $комп = if ($env:COMPUTERNAME) { $env:COMPUTERNAME } else { 'Компьютер' }
  $ответ = if ($env:RUKI_IMYA) { $env:RUKI_IMYA } elseif ($БезОкон) { '' } else { Read-Host "Как назвать этот компьютер? Например: Ноутбук, Кафе, Дом (Enter — «$комп»)" }
  $ответ = ([string]$ответ -replace '[\x00-\x1f<>"]', ' ').Trim()
  if ($ответ.Length -gt 30) { $ответ = $ответ.Substring(0, 30) }
  if (-not $ответ) { $ответ = $комп }
  [IO.File]::WriteAllText($Имя, (@{ 'имя' = $ответ } | ConvertTo-Json -Compress), (New-Object Text.UTF8Encoding($false)))
  Скажи ("✅ Этот компьютер в Мастерской — «$ответ» (поменять — значок «Руки» → «Этот компьютер»)") 'Green'
}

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

# 3а. сертификаты Минцифры (18.12; Ильнур: «добавить сертификат») — только по «да». Корень «Russian Trusted Root CA» — в доверенные
# корневые текущего пользователя, два промежуточных «Russian Trusted Sub CA» — в промежуточные (прав администратора не нужно).
# Chrome на Windows доверяет корням, поставленным в саму Windows, — сайты госорганов на сертификатах Минцифры (Росреестр, НСПД,
# часть Госуслуг) откроются, как в Яндекс.Браузере. Сертификаты вшиты сюда, сверены 17.12 по шести источникам, промежуточные
# подписаны корнем. Убрать: certutil -user -delstore Root 8FF915CCAB7BC16F8C5C8099D53E0E115B3AEC2F
$Минцифры = @(
  @{ Куда = 'Root'; Имя = 'Russian Trusted Root CA (до 2032)'; Отпечаток = '8FF915CCAB7BC16F8C5C8099D53E0E115B3AEC2F'
     Der = 'MIIFwjCCA6qgAwIBAgICEAAwDQYJKoZIhvcNAQELBQAwcDELMAkGA1UEBhMCUlUxPzA9BgNVBAoMNlRoZSBNaW5pc3RyeSBvZiBEaWdpdGFsIERldmVsb3BtZW50IGFuZCBDb21tdW5pY2F0aW9uczEgMB4GA1UEAwwXUnVzc2lhbiBUcnVzdGVkIFJvb3QgQ0EwHhcNMjIwMzAxMjEwNDE1WhcNMzIwMjI3MjEwNDE1WjBwMQswCQYDVQQGEwJSVTE/MD0GA1UECgw2VGhlIE1pbmlzdHJ5IG9mIERpZ2l0YWwgRGV2ZWxvcG1lbnQgYW5kIENvbW11bmljYXRpb25zMSAwHgYDVQQDDBdSdXNzaWFuIFRydXN0ZWQgUm9vdCBDQTCCAiIwDQYJKoZIhvcNAQEBBQADggIPADCCAgoCggIBAMfFOZ8pUAL3+r2nqqE0Zp52selXsKGFYoG0GM5bwz1bSFtCt+AZQMhkWQheI3poZAToYJu69pHLKS6QXBiwBC1cvzYmUYKMYZC7jE5YhEU2bSL0mX7NaMxMDmH2/NwuOVRj8OImVa5s1F4Uzn4Kv3PFlDBjjSjXKVY9kmjUBsXQrIHeaqmUIsPIlNWUnimXS0I0abExqkbdrXbXYwCOXhOO2pDUx3ckmJlCMUGacUTnylyQW2VsJIyIGA8V0xzdaeUXg0VZ6ZmNUr5YBer/EAOLPb8NYpsAhJe2mXjMB/J9HNsoFMBFJ0lLOT/+dQvjbdRZoOT8eqJpWnVDU+QL/qEZnz57N88OWM3rabJkRNdU/Z7x5SFIM9FrqtN8xewsiBWBI0K6XFuOBOTD4V08o4TzJ8+Ccq5XlCUW2L48pZNCYuBDfBh7FxkB7qDgGDiaftEkZZfApRg2E+M9G8wkNKTPLDc4wH0FDTijhgxR3Y4PiS1HL2Zhw7bD3CbslmEGgfnnZojNkJtcLeBHBLa52/dSwNU4WWLubaYSiAmA9IUMX1/RpfpxOxd4Ykmhz97oFbUaDJFipIggx5sXePAlkTdWnv+RWBxlJwMQ25oEHmRguNYf4Zr/Rxr9cS93Y+mdXIZaBEE0KS2iLRqaOiWBki9IMQU4phqPOBAaG7A+eP8PAgMBAAGjZjBkMB0GA1UdDgQWBBTh0YHlzlpfBKrS6badZrHF+qwshzAfBgNVHSMEGDAWgBTh0YHlzlpfBKrS6badZrHF+qwshzASBgNVHRMBAf8ECDAGAQH/AgEEMA4GA1UdDwEB/wQEAwIBhjANBgkqhkiG9w0BAQsFAAOCAgEAALIY1wkilt/urfEVM5vKzr6utOeDWCUczmWX/RX4ljpRdgF+5fAIS4vHtmXkqpSCOVeWUrJV9QvZn6L227ZwuE15cWi8DCDal3Ue90WgAJJZMfTshN4OI8cqW9E4EG9wglbEtMnObHlms8F3CHmrw3k6KmUkWGoa+/ENmcVl68u/cMRl1JbW2bM+/3A+SAg2c6iPDlehczKx2oa95QW0SkPPWGuNA/CE8CpyANIhu9XFrj3RQ3EqeRcSAQQod1RNuHpfETLU/A2gMmvn/w/sx7TB3W5BPs6rprOA37tutPq9u6FTZOcG1OqjC/B7yTqgI7rbyvox7DEXoX7rIiEqyNNUguTk/u3SZ4VXE2kmxdmSh3TQvybfbnXV4JbCZVaqiZraqc7oZMnRoWrXRG3ztbnbes/9qhRGI7PqXqeKJBztxRTEVj8ONs1dWN5szTwaPIvhkhO3CO5ErU2rVdUr89wKpNXbBODFKRtgxUT70YpmJ46VVaqdAhOZD9EUUn4YaeLaS8AjSF/h7UkjOibNc4qVDiPP+rkehFWM66PVnP1Msh93tc+taIfCEYVMxjh8zNbFuoc7fzvvrFILLe7ifvEIUqSVIC/AzplM/Jxw7buXFeGP1qVCBEHq391d/9RAfaZ12zkwFsl+IKwE/OZxW8AHa9i1p4GO0YSNuczzEm4=' },
  @{ Куда = 'CA'; Имя = 'Russian Trusted Sub CA (до 2029)'; Отпечаток = '6741AB02CF6598C09652DC34D2DC095904E32B52'
     Der = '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' },
  @{ Куда = 'CA'; Имя = 'Russian Trusted Sub CA (до 2027)'; Отпечаток = '335D43F53451B781535FF3882DF713D3C14F8A01'
     Der = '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' }
)
$Проба = $env:RUKI_SERT_PROBA                     # проверка установщика: «да» без вопроса, вместо хранилища — файл
if (-not $БезОкон -or $Проба) {
  $Нет = @()
  foreach ($с in $Минцифры) {
    try { $с.X = New-Object Security.Cryptography.X509Certificates.X509Certificate2(,[Convert]::FromBase64String($с.Der)) } catch { continue }
    if ($с.X.Thumbprint -ne $с.Отпечаток) { Скажи ('⚠️ «' + $с.Имя + '» не сошёлся с отпечатком — не ставлю') 'Yellow'; continue }
    $есть = $false
    try {
      $хр = New-Object Security.Cryptography.X509Certificates.X509Store($с.Куда, 'CurrentUser'); $хр.Open('ReadOnly')
      $есть = [bool]($хр.Certificates | Where-Object { $_.Thumbprint -eq $с.Отпечаток }); $хр.Close()
    } catch { }
    if (-not $есть -or $Проба) { $Нет += $с }
  }
  if ($Нет.Count -eq 0) { Скажи '✅ Сертификаты Минцифры уже стоят — сайты госорганов Chrome откроет' 'Green' }
  else {
    Скажи ''
    Скажи 'Сертификаты Минцифры (Russian Trusted Root CA) — нужны сайтам госорганов: Росреестр, НСПД, часть Госуслуг.' 'Cyan'
    Скажи '  Ставятся только для вас, без прав администратора. Windows спросит ещё раз — там нажмите «Да».'
    $ответ = if ($Проба) { 'да' } else { Read-Host 'Поставить сертификаты? да / нет' }
    if ("$ответ".Trim().ToLower() -match '^(д|да|y|yes|lf|1)$') {
      $поставил = 0
      foreach ($с in $Нет) {
        try {
          if ($Проба) { Add-Content -Path $Проба -Value ($с.Куда + ' ' + $с.X.Thumbprint) }
          else {
            $хр = New-Object Security.Cryptography.X509Certificates.X509Store($с.Куда, 'CurrentUser'); $хр.Open('ReadWrite')
            $хр.Add($с.X); $хр.Close()
          }
          $поставил++; Скажи ('✅ ' + $с.Имя) 'Green'
        } catch { Скажи ('⚠️ ' + $с.Имя + ' — не поставился: ' + $_.Exception.Message) 'Yellow' }
      }
      if ($поставил) { Скажи 'Закройте Chrome целиком и откройте снова — тогда он увидит сертификаты.' 'Gray' }
    } else { Скажи 'Сертификаты не ставлю. Передумаете — запустите установщик ещё раз.' 'Gray' }
  }
}

# 4. что сделать в Chrome (один раз)
if ($ВChrome) {
  Скажи ''
  Скажи '✅ Расширение в Chrome уже стоит — больше ничего делать не нужно: новая версия подхватится сама в течение минуты.' 'Green'
  Конец 0
}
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
