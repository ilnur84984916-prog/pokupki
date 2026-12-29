# 🧾 «Помощник кассы» — установка (29.12; Ильнур: «чтоб я мог через сайт… поменять в компьютере бухгалтерии цены на блюда… смотреть
# данные по продажам… предложи другое название… более безопасное»). Для компьютера, за которым работают люди: только программа кассы,
# которую выбрали здесь же, без расширения Chrome, без ключа Мастерской и админки, без прав администратора.
# Папка — %LOCALAPPDATA%\PomoshchnikKassy, запуск вместе с Windows — ярлык в «Автозагрузке». Убрать — «Убрать Помощника кассы.cmd» там же.
param([string]$Base = 'https://ilnur84984916-prog.github.io/pokupki/')
$ErrorActionPreference = 'Stop'
$Проба = [bool]$env:KASSA_PROBA                       # проверка установщика без Windows (test_kassa.js): ответы — из переменных
if ($env:KASSA_BASE) { $Base = $env:KASSA_BASE }
$N = if ($env:KASSA_N) { $env:KASSA_N } else { 'https://n8n.ilnur849.ru/webhook/' }
$G = if ($Проба) { '' } else { 'https://script.google.com/macros/s/AKfycbxhCXn9NroDee32MMdNdzI-vtUGr3SaFsTcKiIx-Kga4lVbruMfjgQM_YAw0NxY-raU/exec' }
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
$Корень = if ($env:LOCALAPPDATA) { $env:LOCALAPPDATA } else { [Environment]::GetFolderPath('LocalApplicationData') }
$Dir = Join-Path $Корень 'PomoshchnikKassy'
$Утф = New-Object Text.UTF8Encoding($false)
function Скажи([string]$т, [string]$цвет = 'Gray') { Write-Host $т -ForegroundColor $цвет }
# параметр зовётся не «проба»: имена не различают регистр, и он закрыл бы собой признак $Проба — так 29.12 вопросов не было ни одного
function Спроси([string]$т, [string]$перем) { if ($Проба) { return [string][Environment]::GetEnvironmentVariable($перем) }; return [string](Read-Host $т) }
function Конец([int]$код) { if (-not $Проба) { Read-Host 'Нажмите Enter, чтобы закрыть окно' | Out-Null }; exit $код }

Скажи '🧾 Помощник кассы — установка' 'Cyan'
Скажи ''
Скажи 'Что он умеет: смотреть отчёты и блюда в программе кассы и, когда руководитель подтвердил, менять цены блюд.'
Скажи 'Чего не умеет: он не видит другие программы, файлы, почту и сайты, не вводит пароли, не трогает смены, чеки, возвраты и деньги.'
Скажи 'Видно, когда работает: надпись внизу экрана. За компьютером человек — сначала спросит разрешения.'
Скажи 'Остановить сразу: мышь в левый верхний угол экрана. Пауза и журнал — зелёный значок «К» у часов.'
Скажи ''

# 1. какая программа — кассовая: выбирают из открытых окон, поэтому откройте её заранее
$НЕЛЬЗЯ = '^(chrome|msedge|yandex|browser|firefox|opera|iexplore|explorer|cmd|powershell|powershell_ise|pwsh|windowsterminal|wt|conhost|regedit|mmc|' +
          'taskmgr|outlook|thunderbird|telegram|whatsapp|winword|excel|notepad|applicationframehost|systemsettings|textinputhost|1cv8|1cv8c|1cestart|' +
          'mstsc|msrdc|anydesk|teamviewer.*|rustdesk|rudesktop.*|aeroadmin|ammyy.*|aa_v3|assistant|assistantui|radmin|rutview|rfusclient|vncviewer|tvnviewer|' +
          'supremo|getscreen|quickassist|dwagent|remoting_.*)$'
function Окна {
  if ($env:KASSA_OKNA) { return @(Get-Content -LiteralPath $env:KASSA_OKNA -Raw -Encoding UTF8 | ConvertFrom-Json | ForEach-Object { $_ }) }
  return @(Get-Process | Where-Object { $_.MainWindowTitle } | ForEach-Object {
    $п = ''; try { $п = [string]$_.Path } catch { }
    [pscustomobject]@{ процесс = $_.ProcessName; название = $_.MainWindowTitle; путь = $п } })
}
$Выбор = @()
for ($раз = 0; $раз -lt 5 -and -not $Выбор.Count; $раз++) {
  $Можно = @(Окна | Where-Object { $_.процесс -notmatch $НЕЛЬЗЯ })
  if (-not $Можно.Count) {
    Скажи 'Откройте программу, где меняют цены блюд (менеджерская r_keeper), и вернитесь сюда.' 'Yellow'
    if ($Проба) { Конец 1 }
    Read-Host 'Открыли? Нажмите Enter' | Out-Null; continue
  }
  Скажи 'Открытые программы (сайты, почта, 1С и проводник в списке не показываются — в них Помощник не работает):' 'Cyan'
  for ($i = 0; $i -lt $Можно.Count; $i++) { Скажи ('  ' + ($i + 1) + '. ' + $Можно[$i].название + '  (' + $Можно[$i].процесс + ')') }
  $о = Спроси 'Номер программы кассы (две — через запятую; нет в списке — откройте её и нажмите Enter)' 'KASSA_NOMER'
  $Выбор = @($о -split '[,\s]+' | Where-Object { $_ -match '^\d+$' -and [int]$_ -ge 1 -and [int]$_ -le $Можно.Count } | Select-Object -Unique -First 3 | ForEach-Object { $Можно[[int]$_ - 1] })
  if ($Проба -and -not $Выбор.Count) { Конец 1 }
  if (-not $Выбор.Count -and ([string]$о).Trim()) { Скажи 'Такого номера в списке нет — впишите цифру, которая стоит перед программой.' 'Yellow' }
}
if (-not $Выбор.Count) { Скажи '❌ Программа не выбрана — ничего не поставлено.' 'Red'; Конец 1 }
$Программы = @($Выбор | ForEach-Object {
  $назв = ([string]$_.название -split ' [-—–:|\[(] ?')[0].Trim(); if ($назв.Length -lt 3) { $назв = [string]$_.название }
  if ($назв.Length -gt 40) { $назв = $назв.Substring(0, 40) }
  @{ процесс = [string]$_.процесс; название = $назв; путь = [string]$_.путь } })

# 2. программа Помощника — со страницы
New-Item -ItemType Directory -Force -Path $Dir | Out-Null
$б = (New-Object Net.WebClient).DownloadData($Base + 'ruki-pc.ps1?t=' + [DateTime]::UtcNow.Ticks)
$т = [Text.Encoding]::UTF8.GetString($б)
if ($б.Length -lt 60000 -or $б[0] -ne 0xEF -or $т -notmatch 'function Касса-Цикл') { Скажи '❌ Программа не скачалась — проверьте интернет и запустите ещё раз.' 'Red'; Конец 1 }
[IO.File]::WriteAllBytes((Join-Path $Dir 'ruki-pc.ps1'), $б)

# 3. код от руководителя → свой ключ этого компьютера (секрет делаем здесь, дальше этого компьютера и сервера он не уходит)
$байты = New-Object byte[] 30; $сл = [Security.Cryptography.RandomNumberGenerator]::Create(); $сл.GetBytes($байты)
$Токен = [Convert]::ToBase64String($байты).Replace('+', 'a').Replace('/', 'b')
$алф = 'abcdefghijklmnopqrstuvwxyz0123456789'; $id = 'c'; $сл.GetBytes($байты); for ($i = 0; $i -lt 10; $i++) { $id += $алф[$байты[$i] % 36] }
$Имя = 'Касса'
function Послать($ms) {
  $тело = $Утф.GetBytes((ConvertTo-Json -InputObject @{ ms = $ms } -Depth 6 -Compress))
  foreach ($а in @(($N + 'phone-press?v=133&pc=1'), $(if ($G) { $G + '?p=phone-press&v=133&pc=1' }))) {
    if (-not $а) { continue }
    try {
      $w = New-Object Net.WebClient; $w.Headers.Add('Content-Type', $(if ($а -like '*p=phone-press*') { 'text/plain' } else { 'application/json' }))
      $о = [Text.Encoding]::UTF8.GetString($w.UploadData($а, 'POST', $тело)) | ConvertFrom-Json
      if ($о -is [array]) { $о = $о[0] }
      if ($null -ne $о.ок -and $о.связь -ne $false) { return $о }
    } catch { }
  }
  return $null
}
$готово = $false
for ($раз = 0; $раз -lt 4 -and -not $готово; $раз++) {
  $код = (Спроси 'Код из 6 цифр (его даёт руководитель из Мастерской)' 'KASSA_KOD') -replace '\D', ''
  if ($код.Length -ne 6) { Скажи 'Нужно 6 цифр.' 'Yellow'; if ($Проба) { break }; continue }
  $о = Послать @{ действие = 'руки'; оп = 'подключить'; касса = $Токен; код = $код; версия = '2.7'; комп = @{ id = $id; имя = $Имя } }
  if ($null -eq $о) { Скажи 'Сервер не ответил — проверьте интернет.' 'Yellow' } elseif ($о.ок) { $готово = $true } else { Скажи ('⚠️ ' + $о.ошибка) 'Yellow' }
  if ($Проба) { break }
}
if (-not $готово) { Скажи '❌ Не подключился — ничего не запущено.' 'Red'; Remove-Item -LiteralPath $Dir -Recurse -Force -ErrorAction SilentlyContinue; Конец 1 }
[IO.File]::WriteAllText((Join-Path $Dir 'kassa.json'), (ConvertTo-Json -Depth 5 -InputObject @{ имя = $Имя; id = $id; токен = $Токен; n = $N; g = $G; страница = $Base; программы = $Программы }), $Утф)

# 4. запуск вместе с Windows и сейчас; рядом — «убрать»
$Юни = New-Object Text.UnicodeEncoding($false, $true)
[IO.File]::WriteAllText((Join-Path $Dir 'pomoshchnik.vbs'), 'CreateObject("WScript.Shell").Run "powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & ' +
  'CreateObject("Scripting.FileSystemObject").GetParentFolderName(WScript.ScriptFullName) & "\ruki-pc.ps1"" kassa", 0, False', $Юни)
$убрать = "# Помощник кассы: убрать с компьютера`r`nGet-CimInstance Win32_Process -Filter `"Name='powershell.exe'`" | Where-Object { `$_.CommandLine -like '*PomoshchnikKassy*kassa*' -and `$_.ProcessId -ne `$PID } | ForEach-Object { Stop-Process -Id `$_.ProcessId -Force }`r`n" +
  "Remove-Item -LiteralPath (Join-Path ([Environment]::GetFolderPath('Startup')) 'Помощник кассы.lnk') -Force -ErrorAction SilentlyContinue`r`n" +
  "Set-Location `$env:TEMP; Start-Sleep 1; Remove-Item -LiteralPath (Join-Path `$env:LOCALAPPDATA 'PomoshchnikKassy') -Recurse -Force`r`nWrite-Host 'Помощник кассы убран.'; Start-Sleep 3`r`n"
[IO.File]::WriteAllText((Join-Path $Dir 'ubrat.ps1'), $убрать, (New-Object Text.UTF8Encoding($true)))
[IO.File]::WriteAllText((Join-Path $Dir 'Убрать Помощника кассы.cmd'), "@echo off`r`npowershell.exe -NoProfile -ExecutionPolicy Bypass -File `"%~dp0ubrat.ps1`"`r`n", [Text.Encoding]::ASCII)
if (-not $Проба) {
  $ш = New-Object -ComObject WScript.Shell
  $я = $ш.CreateShortcut((Join-Path ([Environment]::GetFolderPath('Startup')) 'Помощник кассы.lnk'))
  $я.TargetPath = 'wscript.exe'; $я.Arguments = '"' + (Join-Path $Dir 'pomoshchnik.vbs') + '"'; $я.Description = 'Помощник кассы: отчёты и цены блюд в программе кассы'; $я.Save()
  Start-Process wscript.exe -ArgumentList ('"' + (Join-Path $Dir 'pomoshchnik.vbs') + '"')
}
Скажи ''
Скажи ('✅ Готово. Помощник кассы работает только в программе «' + (($Программы | ForEach-Object { $_.название }) -join '», «') + '».') 'Green'
Скажи '   Зелёный значок «К» у часов: пауза, журнал «что делал», выход. Убрать совсем — «Убрать Помощника кассы.cmd» в папке:'
Скажи ('   ' + $Dir)
Конец 0
