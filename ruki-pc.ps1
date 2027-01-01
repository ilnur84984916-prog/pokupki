# 🖐 «Руки Мастерской» — весь компьютер (19.12; Ильнур: «надо чтоб руки могли по моему запросу лазить везде сайты меню пуск
# настройки и прочее, повершелл. полноценная замена пользователя. без оплат и паролей»; на вопросы: «1. ноутбук этот 2. Можно
# 3. повершел которые без вопроса сразу. И пока оставим да на каждую через мастерскую»).
#
# Программа для расширения «Руки» (native messaging Chrome): Chrome запускает её сам, когда агенту нужен экран, мышь, клавиатура,
# окна, «Пуск» или PowerShell, и закрывает, когда расширение отключилось. Своего порта нет, ничего не слушает, без прав
# администратора, ничего не ставит — Windows PowerShell 5.1 и .NET. Ставит и обновляет её ruki-obnovit.ps1 (раз в час).
# Правила: оплату и банки — никогда; пароли не вписывает; решающие кнопки («Сохранить», «Удалить», «Провести»…), ввод в консоль
# и «Выполнить», PowerShell, который что-то меняет, — только с «да» Ильнура (флаг «да» ставит n8n по его ответу в теме).
# Мышь в левый верхний угол экрана — Руки стоят 3 минуты. RUKI_PC_TEST=1 — проверка без Windows (test_ruki_pc.js).
#
# 🧾 «Помощник кассы» (29.12; Ильнур: «поменять в компьютере бухгалтерии цены на блюда… смотреть данные по продажам… предложи другое
# название… более безопасное. А то завпроизводства или бухгалтер испугается что они залезть смогут везде»). Тот же файл, но рядом лежит
# kassa.json (его пишет kassa-ustanovka.ps1): работает только в программах из этого списка, без Chrome и без ключа Мастерской —
# `ruki-pc.ps1 kassa` сам спрашивает задания своим урезанным ключом. Границы — ниже, раздел «Помощник кассы».
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$WarningPreference = 'SilentlyContinue'
$ВЕРСИЯ = '2.2'
$Тест = [bool]$env:RUKI_PC_TEST
$Аргументы = @($args)
$Папка = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$ЖурналФ = if ($env:RUKI_PC_LOG) { $env:RUKI_PC_LOG } else { Join-Path $Папка 'ruki-pc.log' }
$КАДР_Ш = 1600; $КАДР_В = 1000

# Оплату не трогаем никогда, даже с «да»; банки — окна с такими заголовками; решающие — только с «да».
$БАНК = 'сбербанк|sberbank|сбер ?бизнес|т-банк|tbank|тинькофф|tinkoff|альфа.?банк|alfa.?bank|альфа-клик|alfa-click|\bвтб\b|\bvtb\b|' +
        'газпромбанк|райффайзен|raiffeisen|совкомбанк|почта банк|росбанк|мтс банк|озон банк|ozon bank|уралсиб|ак барс|akbars|' +
        'банк-клиент|клиент-банк|интернет-банк|ibank|юmoney|yoomoney|qiwi|webmoney'
$ОПЛАТА = '^(оплатить|оплата|оплачу|перевести|перевод денег|pay|pay now|оформить и оплатить)(?![а-яёa-z])'
$РЕШАЮЩИЕ = '^(оформить|подтвердить|отправить|записаться|забронировать|заказать|купить|сделать заказ|подать|подписать|удалить|' +
            'стереть|очистить|отменить заказ|сохранить|записать|провести|применить|установить|переустановить|сбросить|' +
            'восстановить|форматировать|завершить|перезагрузить|выключить компьютер|send|submit|place order|checkout|book|buy|' +
            'order|confirm|delete|remove|erase|save|apply|install|uninstall|reset|format|restart|shut ?down|end task)(?![а-яёa-z])'
$ПАРОЛЬ_ОКНО = 'парол|password|учетн\S* данн|учётн\S* данн|credential|безопасность windows|windows security|пин-код|pin-код|\bpin\b'
$КОНСОЛЬ = '^(cmd|powershell|powershell_ise|pwsh|windowsterminal|wt|conhost|openconsole|bash|wsl|ubuntu\S*|regedit|mmc|gpedit)$'
$ОПАСНЫЕ_ПРОГ = '^(cmd|powershell|powershell_ise|pwsh|wt|windowsterminal|regedit|regedt32|gpedit|diskpart|format|mmc|bcdedit|reg|' +
                'sc|net|net1|schtasks|taskkill|shutdown|cipher|wmic|msiexec|rundll32|mshta|wscript|cscript|certutil|bitsadmin|' +
                'vssadmin|wbadmin|takeown|icacls|attrib|del|erase|rd|rmdir)(\.exe)?$'
# в PowerShell — никогда, даже с «да»: пароли, ключи, секреты
$СЕКРЕТЫ = 'credential|securestring|password|парол|secret|секрет|bitlocker|recoverypassword|clipboard|\btoken|токен|\.ssh|id_rsa|' +
           '\.kdbx|wallet|cookies|login data|\.n8nkey|writer_secret|dpapi|protectdata|wlan|wi-?fi.*key|netsh'

# Имена переменных PowerShell не различают регистр: $сост в функции затёр бы это состояние — локальные называть иначе.
$Сост = @{ x0 = 0; y0 = 0; w = 0; h = 0; масштаб = 1.0; окна = @(); элементы = @(); стопДо = [datetime]::MinValue; последнее = [datetime]::Now; сеансДо = $null; позжеДо = $null; позжеОтказ = $false }
$Script:Действия = New-Object System.Collections.Generic.List[string]

# ───────────────────────────── 🧾 «Помощник кассы»: только программы из kassa.json ─────────────────────────────
# Файл рядом есть — границы действуют всегда, как бы программу ни запустили; файл испорчен — не разрешено ничего.
$КассаФ = if ($env:RUKI_KASSA) { $env:RUKI_KASSA } else { Join-Path $Папка 'kassa.json' }
$Касса = $null
if (Test-Path -LiteralPath $КассаФ) {
  try { $Касса = Get-Content -LiteralPath $КассаФ -Raw -Encoding UTF8 | ConvertFrom-Json } catch { $Касса = $null }
  if ($null -eq $Касса) { $Касса = [pscustomobject]@{ имя = 'Касса'; программы = @() } }
  $ЖурналФ = if ($env:RUKI_PC_LOG) { $env:RUKI_PC_LOG } else { Join-Path $Папка 'chto-delal.log' }
}
$КАССА_МОЖНО = @('экран', 'снимок', 'окна', 'окно', 'элементы', 'текст', 'нажми', 'впиши', 'клик', 'двойной', 'правый', 'мышь', 'тащи',
  'колесо', 'печатай', 'клавиши', 'запусти', 'жди', 'пинг', 'отчёт')
# окна выбора файлов у самой программы («Открыть», «Сохранить как») показывают чужие файлы — в них не смотрим, только Esc
$КАССА_ФАЙЛЫ = '^(открыть|открытие|сохранить как|сохранение|обзор|выбор папки|выбор файла|open|save|save as|browse|select folder)(?![а-яa-z])'
# это в кассе не делаем никогда, даже с «да»: деньги, смены, чеки, удаление
$КАССА_НИКОГДА = '(?<![а-яa-z])(закры\S* (смен|день|кассов)|общ\S* закрыт|z.?отч|зет.?отч|возврат|сторн|инкасс|внесени\S* денег|изъят|выплат\S* из кассы|' +
  'удалить|удаление|стереть|очистить|отменить чек|аннулир|delete|remove|erase|refund|void)'
# посмотреть отчёт о возвратах можно, снять z-отчёт — нельзя
$КАССА_СМОТРЕТЬ = 'отчет|журнал|список|статистик|report'
# решающие для кассы — сверх общих: только с «да»
$КАССА_РЕШАЮЩИЕ = '^(ок|ok|да|yes|применить|записать|изменить|создать|добавить|редактировать|вставить|копировать|печать|экспорт|импорт|обновить кассы|' +
  'отправить|активировать|вернуть|apply|edit|new|insert|add|print|export|import)(?![а-яa-z])'
# клавиши, которыми только ходят и смотрят; остальное — с «да»
$КАССА_КЛАВИШИ = '^(esc|escape|tab|таб|shift\+tab|up|down|left|right|вверх|вниз|влево|вправо|pageup|pagedown|pgup|pgdn|home|end|f5|ctrl\+f|ctrl\+home|ctrl\+end)$'
$КАССА_СИСТЕМНЫЕ = '(^|\+)(win|вин|пуск|printscreen|apps|menu)(\+|$)|^alt\+(tab|esc|escape|space|пробел)$|^ctrl\+(esc|escape|shift\+esc|shift\+escape|alt\+.*)$|^alt\+ctrl'
function Касса-Имена { return ((@($Касса.программы) | ForEach-Object { [string]$_.название } | Where-Object { $_ }) -join ', ') }
# это кассой не бывает, даже если попало в kassa.json: через браузер, проводник или удалённый доступ открылось бы всё остальное
$КАССА_НЕ_КАССА = '^(chrome|msedge|yandex|browser|firefox|opera|iexplore|explorer|cmd|powershell|powershell_ise|pwsh|windowsterminal|wt|conhost|regedit|mmc|taskmgr|' +
  'mstsc|msrdc|anydesk|teamviewer.*|rustdesk|rudesktop.*|aeroadmin|ammyy.*|aa_v3|assistant|assistantui|radmin|rutview|rfusclient|vncviewer|tvnviewer|supremo|getscreen|quickassist|dwagent|remoting_.*)$'
function Касса-Свой($о) { # окно программы из списка (в том числе её окно выбора файлов)
  if ($null -eq $о) { return $false }
  $п = Чисто $о.процесс
  if ($п -match $КАССА_НЕ_КАССА) { return $false }
  return [bool]($п -and @(@($Касса.программы) | ForEach-Object { Чисто $_.процесс }) -contains $п)
}
function Касса-Файлы($о) { return [bool]($null -ne $о -and $о.класс -eq '#32770' -and (Чисто $о.заголовок) -match $КАССА_ФАЙЛЫ) }
function Касса-Наше($о) { return ((Касса-Свой $о) -and -not (Касса-Файлы $о)) }
function Касса-Проверить([string]$что, [string[]]$р, $акт, [bool]$да) {
  if ($КАССА_МОЖНО -notcontains $что) { throw ("🛑 «$что» на этом компьютере нельзя: Помощник кассы работает только в программе «" + (Касса-Имена) + '».') }
  # 1.8 (Ильнур, 29.12: «✅ По пункту 1: да» — снимать отчёты без «Да» каждый раз): «отчёт» — только просмотр, путь по меню и «Ok» фильтра зашиты в нём
  # самом. Цены и всё, что пишет, — по-прежнему с «да»: проверки ниже и в `Касса-Надпись`.
  if ($что -in @('жди', 'пинг', 'окна', 'окно', 'запусти', 'отчёт')) { return }
  if ($что -in @('экран', 'снимок')) {
    if (-not @(W-Окна | Where-Object { -not $_.свёрнуто }).Count) { throw ('🧾 «' + (Касса-Имена) + '» не открыта или свёрнута — `система окна`, потом `система окно …` или `система запусти …`. Остального экрана Помощник кассы не видит.') }
    return
  }
  if (Касса-Файлы $акт) {
    if ((Касса-Свой $акт) -and $что -eq 'клавиши' -and $р.Count -eq 1 -and $р[0] -match '^(?i)(esc|escape)$') { return }
    throw '🛑 Открыто окно выбора файлов — в файлы этого компьютера Помощник кассы не смотрит. Закрыть его: `система клавиши esc`.'
  }
  if (-not (Касса-Наше $акт)) { throw ('🧾 Сейчас на экране не касса — в другие программы Помощник кассы не смотрит и не нажимает. Вернуться: `система окно ' + (@((Касса-Имена) -split ',')[0]).Trim() + '`.') }
  if ($что -in @('впиши', 'печатай', 'тащи') -and -not $да) {
    throw ('🛑 Без «да» Ильнура Помощник кассы только смотрит. Что именно изменить — списком «было → стало» и строкой `✅ ДА, ЖМИ: …`; нажмёт «да» — та же команда с `--да`.')
  }
  if ($что -eq 'клавиши') {
    foreach ($с in $р) {
      $ст = ([string]$с).ToLower().Trim()
      if ($ст -match $КАССА_СИСТЕМНЫЕ) { throw "🛑 «$ст» уводит из кассы — на этом компьютере нельзя." }
      if ($ст -match '(^|\+)(delete|del)$') { throw '🛑 Удалять в кассе Помощник не умеет — это делает человек.' }
      if (-not $да -and $ст -notmatch $КАССА_КЛАВИШИ) { throw "🛑 «$ст» может изменить данные в кассе — только с «да» Ильнура (``--да``). Без него — стрелки, Tab, Esc, PageUp/PageDown, F5." }
    }
  }
}
function Касса-Надпись([string]$н, [bool]$да, [string]$надпись, [string]$как) {
  if ($н -match $КАССА_НИКОГДА -and ($н -match 'z.?отч|зет.?отч' -or $н -notmatch $КАССА_СМОТРЕТЬ)) { throw ('🛑 «' + $надпись + '» — смены, чеки, возвраты, деньги и удаление Помощник кассы не трогает никогда. Это делает человек.') }
  if (-not $да -and $н -match $КАССА_РЕШАЮЩИЕ) { throw ('🛑 «' + $надпись + '» может изменить данные в кассе — только после «✅ Да, жми» Ильнура. Нажмёт — повтори: ' + $как) }
}
# ───────────── 📄 «отчёт» (1.7, 29.12; Ильнур: «чтобы ты работал вообще просто быстро, не тормозил») ─────────────
# По одному PageDown на команду выходило 5–6 с на кадр: работа — 1,5 с, остальное — дорога до сервера и обратно. Здесь листает сама программа, а кадры
# уходят одним ответом; в целые страницы без повторов их складывает сервер (masterskaya.py, `отчёт_сшить`).
$ОТЧЁТ_СЕК = 50; $ОТЧЁТ_ЖДАТЬ = 40; $ОТЧЁТ_БАЙТ = 4200000
$ОТЧЁТ_ОКНО = '^(preview|предварительный просмотр|просмотр)'
# «Отчеты → Выручка → Отчеты по расходу → Кубы → Расход блюд по категориям»: точки от видимого угла главного окна (сняты 29.12), поэтому окно
# можно двигать. Названий пунктов Windows не видит — каждый шаг проверяем тем, что под точкой раскрылось меню кассы, а в конце — «Фильтр отчета».
$ОТЧЁТ_МЕНЮ = @(@(429, 43), @(458, 241), @(665, 241), @(818, 241), @(956, 285))
$ОТЧЁТ_ДАТЫ = @(@(314, 65), @(451, 65))                       # «с» и «по» — от угла окна «Фильтр отчета»
$ОТЧЁТ_СТРОКА = 19                                             # высота строки фильтра: у отчётов-«кубов» первая — «Наименование Ресторана», даты — во второй
$ОТЧЁТ_ВОПРОС = '^(подтверждение|предупреждение|внимание|ошибка|информация|confirm|warning|error|information)'
# 2.1 (заявка «Агента» t6mca358, 29.12): отчёты по имени. Точки сняты с его нажатий 29.12, названия — как в меню кассы. Только этот список: всё это
# просмотр; остальное меню — как раньше, по шагам до «Фильтра отчета».
$ОТЧЁТЫ = @(
  @{ имя = 'Расход блюд по категориям'; ещё = @('расход блюд', 'по категориям'); путь = $ОТЧЁТ_МЕНЮ }
  @{ имя = 'Почасовой расход блюд'; ещё = @('почасовой расход', 'расход блюд по часам'); путь = @(@(429, 43), @(458, 241), @(665, 241), @(818, 241), @(945, 445)) }
  @{ имя = 'Почасовая выручка'; ещё = @('выручка по часам', 'по часам'); путь = @(@(429, 43), @(458, 352), @(630, 352), @(747, 352)) }
  @{ имя = 'Выручка по дням недели'; ещё = @('по дням недели', 'дни недели'); путь = @(@(429, 43), @(458, 352), @(630, 352), @(760, 373)) }
  @{ имя = 'Выручка по дням'; ещё = @('по дням'); путь = @(@(429, 43), @(458, 352), @(630, 352), @(741, 400)) }
  # 2.2 (01.01, отчёт «Наличные / Рубли»): «Отчёты → Оплаты → Выручка → Кубы» — точки сняты 01.01 утром, обе проверены руками
  @{ имя = 'Выручка по станциям'; ещё = @('по станциям', 'станции'); путь = @(@(429, 43), @(458, 198), @(639, 198), @(796, 198), @(893, 374)) }
  @{ имя = 'Общая выручка'; ещё = @('вся выручка'); путь = @(@(429, 43), @(458, 198), @(639, 198), @(796, 198), @(901, 307)) }
  @{ имя = 'Отчет по отказам'; ещё = @('отказы', 'по отказам'); путь = @(@(429, 43), @(477, 66), @(630, 66), @(743, 109)) }
  @{ имя = 'Персональные отказы'; ещё = @('кто отказал'); путь = @(@(429, 43), @(477, 66), @(630, 66), @(743, 136)) }
  @{ имя = 'Персональные удаления'; ещё = @('удаления', 'кто удалил'); путь = @(@(429, 43), @(477, 66), @(630, 66), @(743, 158)) }
)
function Отчёт-Найти([string]$имя) { # строка из $ОТЧЁТЫ; такого нет — $null
  $и = Отчёт-Имя $имя
  return ($ОТЧЁТЫ | Where-Object { (Отчёт-Имя $_.имя) -eq $и -or $_.ещё -contains $и } | Select-Object -First 1)
}
function Отчёт-Имя([string]$т) { return (($т.ToLower() -replace 'ё', 'е' -replace '[«»"“”'']', '' -replace '\s+', ' ').Trim()) }
# 2.0 (заявка «Агента» twsb7knf, 29.12): в сетке «блюдо × час» редкие строки «1.00» одинаковы на разных листах, и восьми совпавших рядов хватало, чтобы
# поверить в ложный сдвиг: пропали листы, а в ответе стояло «до конца». Теперь сдвиг верен, только если сошлась ВСЯ общая часть двух кадров: на настоящих
# отчётах верный даёт 100 % непустых рядов, ложный — не больше половины. Панель сверху и строка состояния снизу не едут — их не сравниваем.
function Сошлось([int[]]$до, [int[]]$после, [int]$д, [bool]$знаем) {
  $в = $до.Length; $верх = [Math]::Max(64, [int][Math]::Floor($в * 0.08)); $край = $в - [Math]::Max(28, [int][Math]::Floor($в * 0.05)) - $д
  $полных = 0; $равных = 0
  for ($y = $верх; $y -lt $край; $y++) { $о = $до[$y + $д]; $н = $после[$y]; if ($о -or $н) { $полных++; if ($о -eq $н) { $равных++ } } }
  if ($край -le $верх) { return $false }
  if ($полных -lt 8) { return ($знаем -and $равных -eq $полных) }                # пустой низ листа: подходит много сдвигов — верим голосам или шагу PageDown
  return ($равных -ge 0.9 * $полных)
}
function Сдвиг([int[]]$до, [int[]]$после, [int]$шаг) { # на сколько рядов уехала страница: 0 — стоит, -1 — кадры не сошлись; $шаг — прошлый сдвиг
  if (Равны $до $после) { return 0 }
  $где = @{}; $голоса = @{}
  for ($y = 0; $y -lt $до.Length; $y++) { $о = $до[$y]; if ($о) { if ($где.ContainsKey($о)) { $где[$о] = -1 } else { $где[$о] = $y } } }     # ряд встретился дважды — по нему не судим
  for ($y = 0; $y -lt $после.Length; $y++) {
    $о = $после[$y]; if (-not $о -or -not $где.ContainsKey($о)) { continue }
    $д = $где[$о] - $y; if ($где[$о] -ge 0 -and $д -gt 0) { $голоса[$д] = 1 + [int]$голоса[$д] }
  }
  foreach ($д in @($голоса.Keys | Where-Object { $голоса[$_] -ge 8 -and $_ -le 0.75 * $до.Length } | Sort-Object { -$голоса[$_] } | Select-Object -First 4)) { if (Сошлось $до $после $д $true) { return [int]$д } }
  if ($шаг -gt 0 -and (Сошлось $до $после $шаг $true)) { return $шаг }
  if (Сошлось $до $после 0 $false) { return 0 }                                 # мигнул курсор или часы — это не страница
  return -1
}
function Равны([int[]]$а, [int[]]$б) { return ($а.Length -eq $б.Length -and [Linq.Enumerable]::SequenceEqual([int[]]$а, [int[]]$б)) }
function Лист-Дождаться([long]$h, [int[]]$было) { # страница сдвинулась и замерла; за 0,7 с не сдвинулась — $null
  $ч = [Diagnostics.Stopwatch]::StartNew(); $нов = $null
  while ($ч.ElapsedMilliseconds -lt $(if ($Тест) { 60 } else { 700 })) {
    W-Насос; Start-Sleep -Milliseconds $(if ($Тест) { 5 } else { 40 })
    $к = W-Часть $h
    if ($null -eq $к) { return $нов }
    if ($null -ne $нов) { $т = Равны $к.ряды $нов.ряды; W-Забыть $нов; $нов = $к; if ($т) { return $нов } }
    elseif (Равны $к.ряды $было) { W-Забыть $к }
    else { $нов = $к }
  }
  return $нов
}
# PageDown до конца; в $листы — PNG только тех кадров, без которых страница не сложится, в $сдвиги — на сколько рядов каждый ниже прошлого отправленного
# (-1 — не сошлись). Складываем сдвиги соседних экранов: у них общего почти весь экран. Ответ: @{ почему = '' — до конца, иначе — почему нет; дыр }.
function Листать([long]$h, $листы, $сдвиги) {
  $ч = [Diagnostics.Stopwatch]::StartNew(); $пред = W-Часть $h
  if ($null -eq $пред) { throw 'окно отчёта слишком маленькое или свёрнуто — `система экран`' }
  $листы.Add((W-Png $пред)); $сдвиги.Add(0); $предушло = $true; $стоит = 0; $почему = ''; $дыр = 0
  $уехал = 0; $шаг = 200; $далеко = 0.7 * $пред.ряды.Length                      # шаг PageDown в обоих просмотрах кассы — 200 точек (29.12); дальше — как вышло
  while ($true) {
    if ($ч.Elapsed.TotalSeconds -gt $ОТЧЁТ_СЕК) { $почему = "листал $ОТЧЁТ_СЕК с, отчёт длиннее"; break }
    if (($листы | Measure-Object -Property Length -Sum).Sum -gt $ОТЧЁТ_БАЙТ) { $почему = 'кадров набралось на предел одного ответа'; break }
    Стоп-Проверить
    $а = W-Активное
    if ($null -eq $а -or [long]$а.h -ne $h) { $почему = 'поверх отчёта открылось другое окно'; break }
    W-Клавиши @(0x22)
    $тек = Лист-Дождаться $h $пред.ряды
    $д = if ($null -ne $тек) { Сдвиг $пред.ряды $тек.ряды $шаг } else { 0 }
    if ($д -eq 0) { W-Забыть $тек; $стоит++; if ($стоит -ge 2) { break }; continue }
    $стоит = 0; $тушло = $false
    if (-not $предушло -and ($д -lt 0 -or $уехал + $д -gt $далеко)) { $листы.Add((W-Png $пред)); $сдвиги.Add([int]$уехал); $уехал = 0 }
    if ($д -lt 0) { $листы.Add((W-Png $тек)); $сдвиги.Add(-1); $дыр++; $уехал = 0; $тушло = $true } else { $уехал += $д; $шаг = [int]$д }
    W-Забыть $пред; $пред = $тек; $предушло = $тушло
  }
  if (-not $предушло) { $листы.Add((W-Png $пред)); $сдвиги.Add([int]$уехал) }
  W-Забыть $пред
  return @{ почему = $почему; дыр = $дыр }
}
function Касса-Окно([string]$маска) { return (W-Окна | Where-Object { -not $_.свёрнуто -and (Чисто $_.заголовок) -match $маска } | Select-Object -First 1) }
function Касса-Жду([string]$маска, [int]$сек) {
  $ч = [Diagnostics.Stopwatch]::StartNew()
  do { $о = Касса-Окно $маска; if ($о) { return $о }; Стоп-Проверить; W-Насос; Start-Sleep -Milliseconds $(if ($Тест) { 10 } else { 150 }) } while ($ч.Elapsed.TotalSeconds -lt $(if ($Тест) { 0.2 } else { $сек }))
  return $null
}
function Касса-Вперёд($о) { # вывести окно вперёд и убедиться, что впереди именно оно
  $а = W-Активное; if ($а -and [long]$а.h -eq [long]$о.h) { return }
  $null = W-Вперёд ([long]$о.h); $а = W-Активное
  if (-not $а -or [long]$а.h -ne [long]$о.h) { # Windows бережёт чужой ввод и не всегда даёт — нажимаем на заголовок самого окна, если он виден
    $р0 = W-Рамка $о; $x = [int]($р0[0] + $р0[2] / 2); $y = $р0[1] + 10; $там = W-ОкноТочки $x $y
    if ($там -and [long]$там.h -eq [long]$о.h) { Касса-Жать $x $y; Start-Sleep -Milliseconds $(if ($Тест) { 1 } else { 200 }); $а = W-Активное }
  }
  if (-not $а -or [long]$а.h -ne [long]$о.h) { throw ('⚠️ Windows не дала вывести вперёд «' + $о.заголовок + '» — `система экран`, нажми на него мышью и повтори.') }
}
function Касса-Жать([int]$x, [int]$y) { Стоп-Проверить; Касса-Точка $x $y; W-Мышь $x $y; W-Клик 'left' 1 }
function Касса-Кнопка($о, [string]$подпись, [int[]]$точка) { # кнопка окна по подписи; нет — $false
  $к = W-Кнопки ([long]$о.h) | Where-Object { (Чисто $_.имя) -eq $подпись } | Select-Object -First 1
  if ($к) { Касса-Жать ([int]($к.x + $к.w / 2)) ([int]($к.y + $к.h / 2)); return $true }
  # подписи окно не отдало — место кнопки 29.12 (от угла окна), но только если Windows и под ним называет её же
  $р0 = W-Рамка $о; $x = $р0[0] + $точка[0]; $y = $р0[1] + $точка[1]
  if ((Чисто (W-Под $x $y).имя) -ne $подпись) { return $false }
  Касса-Жать $x $y; return $true
}
function Отчёт-Ушло($о, [int]$мс) { # дождаться, что окна отчёта больше нет
  $ч = [Diagnostics.Stopwatch]::StartNew()
  do { W-Насос; Start-Sleep -Milliseconds $(if ($Тест) { 5 } else { 120 }); $ещё = W-Окна | Where-Object { [long]$_.h -eq [long]$о.h } } while ($ещё -and $ч.ElapsedMilliseconds -lt $(if ($Тест) { 60 } else { $мс }))
  return (-not $ещё)
}
function Отчёт-Закрыть($о) { # закрыть «Preview», который открыл сам; $true — окна больше нет
  if (Касса-Кнопка $о 'close' @(612, 39)) { return (Отчёт-Ушло $о 4000) }
  # у отчётов-«кубов» кнопки «Close» нет, только крестик на панели, а рядом с ним «Печать». Поэтому не мышью: закрываем окно, как крестиком в его заголовке
  W-Закрыть ([long]$о.h); if (Отчёт-Ушло $о 2500) { return $true }
  W-Клавиши @(0x1B); return (Отчёт-Ушло $о 1500)
}
function Отчёт-Фильтр($путь) { # открыть «Фильтр отчета» через меню
  $свои = @(W-Окна | Where-Object { -not $_.свёрнуто })
  if (-not $свои.Count) { throw ('🧾 «' + (Касса-Имена) + '» не открыта или свёрнута — `система окна`.') }
  if ($свои.Count -gt 1) { throw ('🙋 В кассе открыто ещё одно окно: ' + ((@($свои) | ForEach-Object { '«' + $_.заголовок + '»' }) -join ', ') + ' — вдруг с ним работают, не трогаю. Посмотри: `система экран`.') }
  $гл = $свои[0]; Касса-Вперёд $гл; $р0 = W-Рамка $гл
  for ($i = 0; $i -lt $путь.Count; $i++) {
    $x = $р0[0] + $путь[$i][0]; $y = $р0[1] + $путь[$i][1]
    if ($i) { # второй и дальше — в раскрывшемся меню, а не в самом окне кассы
      $ч = [Diagnostics.Stopwatch]::StartNew(); $там = $null
      do { W-Насос; Start-Sleep -Milliseconds $(if ($Тест) { 5 } else { 120 }); $там = W-ОкноТочки $x $y; $есть = ((Касса-Наше $там) -and [long]$там.h -ne [long]$гл.h) } while (-not $есть -and $ч.ElapsedMilliseconds -lt $(if ($Тест) { 60 } else { 1500 }))
      if (-not $есть) {
        1..$i | ForEach-Object { W-Клавиши @(0x1B) }
        throw ('⚠️ Меню отчётов раскрылось не так, как 29.12 (шаг ' + ($i + 1) + ' из ' + $путь.Count + ') — закрыл его. Открой нужный отчёт сам: `система экран`, `система клик X Y` по меню до окна «Фильтр отчета», потом та же команда — она возьмёт открытый фильтр.')
      }
    }
    Касса-Жать $x $y
  }
  $ф = Касса-Жду '^фильтр отчет' 10
  if (-not $ф) { throw '⚠️ Пункт меню нажал, а окно «Фильтр отчета» не открылось — посмотри: `система экран`.' }
  return $ф
}
function Отчёт-Поле($ф, [int]$i, [int]$строка) { # встать в поле даты (0 — «с», 1 — «по») и сказать, что в нём
  $р0 = W-Рамка $ф; $а = W-Активное
  if (-not $а -or [long]$а.h -ne [long]$ф.h) { throw 'окно «Фильтр отчета» ушло с переднего плана — остановился, «Ok» не нажимал. `система экран`' }
  Касса-Жать ($р0[0] + $ОТЧЁТ_ДАТЫ[$i][0]) ($р0[1] + $ОТЧЁТ_ДАТЫ[$i][1] + $строка * $ОТЧЁТ_СТРОКА); Start-Sleep -Milliseconds $(if ($Тест) { 1 } else { 180 })
  return [string](W-ВПоле)
}
function Отчёт-Вписать([string]$дата) {
  W-Печать $дата; Start-Sleep -Milliseconds $(if ($Тест) { 1 } else { 120 })
  $стало = W-ВПоле
  if ($стало -and ($стало -replace '\D', '') -ne ($дата -replace '\D', '')) { throw ('⚠️ Вписал ' + $дата + ', а в поле «' + $стало + '» — остановился, «Ok» не нажимал.') }
  W-Клавиши @(0x09); Start-Sleep -Milliseconds $(if ($Тест) { 1 } else { 120 })
}
function Отчёт-Даты($ф, [string]$с, [string]$по) { # вписать даты: в первую строку фильтра, а если там не дата — во вторую
  $дата = '^\s*\d{1,2}[./-]\d{1,2}[./-]\d{4}'; $строка = 0
  $было = Отчёт-Поле $ф 0 0
  if ($было -and $было -notmatch '^[\s._/-]*$' -and $было -notmatch $дата) {
    $первое = $было; $строка = 1; $было = Отчёт-Поле $ф 0 1
    # во второй строке верим только настоящей дате: строки может и не быть, тогда печатали бы неизвестно куда
    if ($было -notmatch $дата) { throw ('⚠️ В фильтре на месте даты — «' + $первое + '», строкой ниже — «' + $было + '»: это другой отчёт или фильтр сдвинут. Ничего не вписал, «Ok» не нажимал.') }
  }
  Отчёт-Вписать $с
  $было = Отчёт-Поле $ф 1 $строка
  if ($было -notmatch $дата -and ($строка -or ($было -and $было -notmatch '^[\s._/-]*$'))) { throw ('⚠️ Вписал ' + $с + ', а на месте второй даты — «' + $было + '»: остановился, «Ok» не нажимал.') }
  Отчёт-Вписать $по
}
function Касса-Отчёт([string[]]$р) {
  $листы = New-Object 'System.Collections.Generic.List[byte[]]'; $ч = [Diagnostics.Stopwatch]::StartNew(); $фильтр = $false; $сам = $false
  $о = Касса-Окно $ОТЧЁТ_ОКНО; $какой = $null
  $слова = @($р | Where-Object { $_ -notmatch '\d' }) -join ' '; $р = @($р | Where-Object { $_ -match '\d' })     # название — словами, даты — цифрами
  if ($слова) {
    $какой = Отчёт-Найти $слова
    if (-not $какой) { throw ('📄 Отчёта «' + $слова + '» по имени не знаю. Знаю: ' + (($ОТЧЁТЫ | ForEach-Object { '«' + $_.имя + '»' }) -join ', ') + '. Другой — дойди по меню до окна «Фильтр отчета» и дай команду с датами без названия.') }
    if (-not $р.Count) { throw ('📄 «' + $какой.имя + '» — за какие дни? `система отчёт "' + $какой.имя.ToLower() + '" 01.06.2026 30.06.2026` (один день — одна дата).') }
  }
  if ($р.Count) {
    $ки = [Globalization.CultureInfo]::InvariantCulture; $дни = @()
    foreach ($д in $р) { $в = [datetime]::MinValue; if (-not [datetime]::TryParseExact($д, 'dd.MM.yyyy', $ки, 'None', [ref]$в)) { throw 'как: `система отчёт 01.06.2026 30.06.2026` (один день — одна дата), без дат — прочитать открытый отчёт' }; $дни += $в }
    if ($дни.Count -gt 2 -or $дни[-1] -lt $дни[0]) { throw 'дат нужно одна или две: с какого и по какое число, первая не позже второй' }
    if ($о) { throw '📄 Уже открыт отчёт («Preview») — может быть, чужой. Прочитать его — `система отчёт` без дат; не нужен — закрой (`система нажми Close`, нет такой кнопки — крестик на панели отчёта), потом снова эта команда.' }
    $ф = Касса-Окно '^фильтр отчет'
    if ($ф -and $какой) { throw ('📄 «Фильтр отчета» уже открыт, а от какого он отчёта — не видно. Открыл ты — `система нажми Отмена` и повтори; не ты — не трогай, спроси Ильнура.') }
    if (-not $ф) { $ф = Отчёт-Фильтр $(if ($какой) { $какой.путь } else { $ОТЧЁТ_МЕНЮ }) }
    Касса-Вперёд $ф
    Отчёт-Даты $ф $дни[0].ToString('dd.MM.yyyy', $ки) $дни[-1].ToString('dd.MM.yyyy', $ки)
    $к = W-Часть ([long]$ф.h); if ($к) { $листы.Add((W-Png $к)); W-Забыть $к; $фильтр = $true }          # чтобы было видно, какие даты стояли при «Ok»
    if (-not (Касса-Кнопка $ф 'ok' @(447, 348))) { throw '⚠️ Не нашёл в «Фильтре отчета» кнопку «Ok» — даты вписал, дальше сам: `система экран`.' }
    $о = Касса-Жду ($ОТЧЁТ_ОКНО + '|' + $ОТЧЁТ_ВОПРОС) $ОТЧЁТ_ЖДАТЬ; $сам = $true
    if ($о -and (Чисто $о.заголовок) -match $ОТЧЁТ_ВОПРОС) { # 29.12: «Данные куба … устарели, все равно продолжить?» — за Ильнура не отвечаем
      throw ('🙋 Вместо отчёта касса спрашивает: окно «' + $о.заголовок + '». Прочитай его — `система экран`. «Данные куба устарели, все равно продолжить?» — жми «Нет» (`система нажми Нет`): цифры были бы старые; скажи Ильнуру и попробуй позже.')
    }
    if (-not $о) { throw ("⏳ «Ok» нажал, но за $ОТЧЁТ_ЖДАТЬ с отчёт не открылся (окна: " + ((@(W-Окна) | ForEach-Object { '«' + $_.заголовок + '»' }) -join ', ') + '). Построится — прочитай его: `система отчёт`.') }
  }
  if (-not $о) { $о = W-Активное; if (-not (Касса-Наше $о)) { throw ('📄 Открытого отчёта («Preview») нет. Снять за период — `система отчёт 01.06.2026 30.06.2026`.') } }
  Касса-Вперёд $о
  Start-Sleep -Milliseconds $(if ($Тест) { 1 } else { 400 })
  $сдвиги = New-Object 'System.Collections.Generic.List[int]'
  $л = Листать ([long]$о.h) $листы $сдвиги; $почему = $л.почему; $дыр = [int]$л.дыр
  $закрыт = ($сам -and -not $почему -and -not $дыр -and (Отчёт-Закрыть $о))      # возможен пропуск — окно оставляем: его ещё читать
  Запись ('отчёт ' + ($р -join '–') + ': кадров ' + $листы.Count + $(if ($дыр) { ", не сошлись: $дыр" } else { '' }))
  $длины = @($листы | ForEach-Object { $_.Length }); $всё = New-Object 'byte[]' ([int]($длины | Measure-Object -Sum).Sum); $место = 0
  foreach ($кадрБ in $листы) { [Array]::Copy($кадрБ, 0, $всё, $место, $кадрБ.Length); $место += $кадрБ.Length }
  $т = '📄 Снял «' + $о.заголовок + '»' + $(if ($какой) { ' (пункт меню «' + $какой.имя + '» — сверь с названием на первом листе)' } else { '' }) + $(if ($р.Count) { ' за ' + ($р -join ' – ') } else { '' }) + ' за ' + [int]$ч.Elapsed.TotalSeconds + ' с' +
    $(if ($почему) { ' — ⚠️ НЕ до конца: ' + $почему + '. Продолжение с этого места — `система отчёт` без дат.' } elseif ($дыр) { ", долистал донизу, но ⚠️ ВОЗМОЖЕН ПРОПУСК: соседние экраны не сошлись, мест — $дыр. Сверь с «Итого» и дочитай там руками: ``система клавиши pageup``, ``система экран``." } else { ', до конца.' + $(if ($закрыт) { ' Окно отчёта закрыл.' } elseif ($сам) { ' Окно отчёта осталось открытым — закрой: `система нажми Close`, нет такой кнопки — крестик на панели отчёта.' } else { '' }) })
  return @{ текст = $т; снимок = ('data:image/png;base64,' + [Convert]::ToBase64String($всё)); отчёт = @{ длины = $длины; фильтр = $фильтр; конец = (-not $почему -and -not $дыр); сдвиги = @($сдвиги); дыр = $дыр } }
}
function Касса-Точка([int]$x, [int]$y) { # нажатие и мышь — только по окну кассы, даже если поверх неё что-то всплыло
  if ($Касса -and -not (Касса-Наше (W-ОкноТочки $x $y))) { throw '🛑 В этом месте экрана не касса (поверх неё другое окно) — не нажимаю. Посмотри заново: `система экран`.' }
}

function Запись([string]$т) {
  try {
    Add-Content -LiteralPath $ЖурналФ -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + ' ' + $т) -Encoding UTF8
    if ((Get-Item -LiteralPath $ЖурналФ).Length -gt 300KB) {
      $х = Get-Content -LiteralPath $ЖурналФ -Tail 300 -Encoding UTF8; Set-Content -LiteralPath $ЖурналФ -Value $х -Encoding UTF8
    }
  } catch { }
}
function Чисто([string]$т) { return ([string]$т -replace '\s+', ' ').Trim().ToLower().Replace('ё', 'е') }

# ───────────────────────────── Windows: экран, мышь, клавиатура, окна (в проверке — подделка) ─────────────────────────────
if (-not $Тест) {
  Add-Type -AssemblyName System.Windows.Forms, System.Drawing, UIAutomationClient, UIAutomationTypes, WindowsBase
  $КодCs = @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Forms;

namespace RukiPc {
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X; public int Y; }
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }
  [StructLayout(LayoutKind.Sequential)] public struct MOUSEINPUT { public int dx; public int dy; public uint mouseData; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }
  [StructLayout(LayoutKind.Sequential)] public struct KEYBDINPUT { public ushort wVk; public ushort wScan; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }
  [StructLayout(LayoutKind.Explicit)] public struct IU { [FieldOffset(0)] public MOUSEINPUT mi; [FieldOffset(0)] public KEYBDINPUT ki; }
  [StructLayout(LayoutKind.Sequential)] public struct INPUT { public uint type; public IU u; }

  public class Okno { public long H; public string Title; public string Proc; public string Cls; public int X; public int Y; public int W; public int Ht; public bool Min; }

  // 🙋 1.9 (29.12): свои нажатия — не человек. Windows помнит только время последнего ввода, а чей он — не говорит (наши SendInput тоже
  // в счёт). Поэтому перед каждым своим нажатием смотрим, не было ли ввода позже нашего прошлого: был — это человек.
  public static class Kto {
    static uint own, man; static bool ownSet, manSet;
    public static void See(uint last) { if (ownSet && unchecked((int)(last - own)) <= 50) return; man = last; manSet = true; }
    public static void Own(uint now) { own = now; ownSet = true; }
    public static int Idle(uint last, uint now) { See(last); return manSet ? (int)(unchecked(now - man) / 1000) : 0; }
    public static string Save() { return ownSet && manSet ? own + ";" + man : ""; }
    public static void Load(string s) {
      string[] p = (s ?? "").Split(';'); uint a, b;
      if (p.Length == 2 && uint.TryParse(p[0], out a) && uint.TryParse(p[1], out b)) { own = a; man = b; ownSet = manSet = true; }
    }
  }

  public class Over : Form {
    public Over() { FormBorderStyle = FormBorderStyle.None; ShowInTaskbar = false; TopMost = true; StartPosition = FormStartPosition.Manual; }
    protected override bool ShowWithoutActivation { get { return true; } }
    protected override CreateParams CreateParams { get { CreateParams cp = base.CreateParams; cp.ExStyle |= 0x08000000 | 0x80 | 0x20 | 0x8 | 0x80000; return cp; } }
  }

  public static class W {
    public delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] static extern bool SetProcessDpiAwarenessContext(IntPtr v);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern bool GetCursorPos(out POINT p);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool BringWindowToTop(IntPtr h);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern int GetWindowTextLength(IntPtr h);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr l);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern IntPtr GetWindow(IntPtr h, uint cmd);
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int i);
    [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h, int a, out int v, int s);
    [DllImport("dwmapi.dll", EntryPoint = "DwmGetWindowAttribute")] static extern int DwmGetWindowRect(IntPtr h, int a, out RECT v, int s);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr SendMessageTimeout(IntPtr h, uint m, IntPtr w, StringBuilder l, uint f, uint ms, out IntPtr res);
    [StructLayout(LayoutKind.Sequential)] struct GUITHREAD { public int cbSize; public int flags; public IntPtr active; public IntPtr focus; public IntPtr capture; public IntPtr menu; public IntPtr move; public IntPtr caret; public RECT rc; }
    [DllImport("user32.dll")] static extern bool GetGUIThreadInfo(uint t, ref GUITHREAD g);
    [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] static extern uint SendInput(uint n, INPUT[] i, int size);
    [DllImport("user32.dll")] static extern uint MapVirtualKey(uint code, uint type);
    [DllImport("user32.dll")] static extern bool SetWindowDisplayAffinity(IntPtr h, uint a);
    [DllImport("user32.dll")] static extern bool AttachThreadInput(uint a, uint b, bool f);
    [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
    [DllImport("kernel32.dll")] static extern uint GetCurrentThreadId();
    [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr h, EnumProc f, IntPtr l);
    [DllImport("user32.dll")] static extern IntPtr WindowFromPoint(POINT p);
    [DllImport("user32.dll")] static extern IntPtr GetAncestor(IntPtr h, uint f);
    [StructLayout(LayoutKind.Sequential)] struct LASTINPUT { public uint cbSize; public uint dwTime; }
    [DllImport("user32.dll")] static extern bool GetLastInputInfo(ref LASTINPUT p);

    public static void Dpi() {
      try { if (SetProcessDpiAwarenessContext(new IntPtr(-4))) return; } catch (Exception) { }
      try { SetProcessDPIAware(); } catch (Exception) { }
    }

    public static int[] Cursor() { POINT p; GetCursorPos(out p); return new int[] { p.X, p.Y }; }
    public static int[] Screen() { Rectangle r = SystemInformation.VirtualScreen; return new int[] { r.X, r.Y, r.Width, r.Height }; }

    static string Jpeg(Bitmap b, long q) {
      ImageCodecInfo codec = null;
      foreach (ImageCodecInfo c in ImageCodecInfo.GetImageEncoders()) if (c.MimeType == "image/jpeg") codec = c;
      EncoderParameters ep = new EncoderParameters(1);
      ep.Param[0] = new EncoderParameter(System.Drawing.Imaging.Encoder.Quality, q);
      using (MemoryStream ms = new MemoryStream()) { b.Save(ms, codec, ep); return Convert.ToBase64String(ms.ToArray()); }
    }

    static void DrawCursor(Graphics g, int x, int y, float k) {
      PointF[] p = new PointF[] { new PointF(0, 0), new PointF(0, 17), new PointF(4.5f, 13), new PointF(7.5f, 20), new PointF(10.5f, 18.5f), new PointF(7.5f, 12), new PointF(13, 12) };
      for (int i = 0; i < p.Length; i++) p[i] = new PointF(x + p[i].X * k, y + p[i].Y * k);
      g.SmoothingMode = SmoothingMode.AntiAlias;
      using (Brush w = new SolidBrush(Color.White)) g.FillPolygon(w, p);
      using (Pen b = new Pen(Color.Black, 1.5f * k)) g.DrawPolygon(b, p);
    }

    // Снимок всего экрана (все мониторы) с мышью, ужатый до maxW×maxH, JPEG в base64
    public static string Shot(int maxW, int maxH, long q) {
      Rectangle r = SystemInformation.VirtualScreen;
      double s = Math.Min(1.0, Math.Min((double)maxW / r.Width, (double)maxH / r.Height));
      int ow = Math.Max(1, (int)Math.Round(r.Width * s)), oh = Math.Max(1, (int)Math.Round(r.Height * s));
      using (Bitmap full = new Bitmap(r.Width, r.Height, PixelFormat.Format24bppRgb)) {
        using (Graphics g = Graphics.FromImage(full)) {
          // 1.3 (29.12, заявка «Агента» 20.12): вместе с CaptureBlt .NET Windows отвечал «invalid for Enum type CopyPixelOperation» —
          // снимка не было ни на одном компьютере. SourceCopy и так берёт готовую картинку рабочего стола.
          g.CopyFromScreen(r.X, r.Y, 0, 0, r.Size, CopyPixelOperation.SourceCopy);
          POINT p; GetCursorPos(out p);
          DrawCursor(g, p.X - r.X, p.Y - r.Y, (float)Math.Max(1.0, 1.0 / Math.Max(s, 0.3)));
        }
        if (s >= 0.999) return Jpeg(full, q);
        using (Bitmap small = new Bitmap(ow, oh, PixelFormat.Format24bppRgb)) {
          using (Graphics g2 = Graphics.FromImage(small)) { g2.InterpolationMode = InterpolationMode.HighQualityBicubic; g2.DrawImage(full, 0, 0, ow, oh); }
          return Jpeg(small, q);
        }
      }
    }

    // 🧾 Помощник кассы: на снимке — только окна этих программ; всё остальное на экране закрашено серым ещё до сжатия и отправки
    public static string ShotOnly(int maxW, int maxH, long q, string[] procs, string filesRe) {
      Rectangle r = SystemInformation.VirtualScreen;
      double s = Math.Min(1.0, Math.Min((double)maxW / r.Width, (double)maxH / r.Height));
      int ow = Math.Max(1, (int)Math.Round(r.Width * s)), oh = Math.Max(1, (int)Math.Round(r.Height * s));
      using (Region show = Own(r, procs, filesRe)) {
        using (Bitmap full = new Bitmap(r.Width, r.Height, PixelFormat.Format24bppRgb)) using (Bitmap clean = new Bitmap(r.Width, r.Height, PixelFormat.Format24bppRgb)) {
          using (Graphics g = Graphics.FromImage(full)) g.CopyFromScreen(r.X, r.Y, 0, 0, r.Size, CopyPixelOperation.SourceCopy);
          using (Graphics g = Graphics.FromImage(clean)) {
            g.Clear(Color.FromArgb(120, 120, 124));
            g.Clip = show; g.DrawImageUnscaled(full, 0, 0); g.ResetClip();
            POINT p; GetCursorPos(out p); DrawCursor(g, p.X - r.X, p.Y - r.Y, (float)Math.Max(1.0, 1.0 / Math.Max(s, 0.3)));
          }
          using (Bitmap small = new Bitmap(ow, oh, PixelFormat.Format24bppRgb)) {
            using (Graphics g2 = Graphics.FromImage(small)) { g2.InterpolationMode = InterpolationMode.HighQualityBicubic; g2.DrawImage(clean, 0, 0, ow, oh); }
            return Jpeg(small, q);
          }
        }
      }
    }
    // 1.7 (заявка «Агента» 29.12): Windows 10 считает окном и невидимые 7–8 точек по краям — в них на снимке кассы просвечивали соседние программы.
    // Берём рамку, которую видно глазом.
    static Rectangle Vis(IntPtr h) {
      RECT r;
      try { if (DwmGetWindowRect(h, 9, out r, 16) == 0 && r.Right > r.Left && r.Bottom > r.Top) return Rectangle.FromLTRB(r.Left, r.Top, r.Right, r.Bottom); } catch (Exception) { }
      GetWindowRect(h, out r); return Rectangle.FromLTRB(r.Left, r.Top, r.Right, r.Bottom);
    }
    public static int[] Frame(long hl) { Rectangle r = Vis(new IntPtr(hl)); return new int[] { r.X, r.Y, r.Width, r.Height }; }
    // где на экране видны окна этих программ (координаты — от угла r); окна выбора файлов — не они
    static Region Own(Rectangle r, string[] procs, string filesRe) {
      List<Okno> all = new List<Okno>(); List<Rectangle> at = new List<Rectangle>();
      EnumWindows(delegate (IntPtr h, IntPtr l) {                     // сверху вниз: верхнее окно закрывает нижние
        if (!IsWindowVisible(h) || IsIconic(h)) return true;
        int cloaked = 0; try { DwmGetWindowAttribute(h, 14, out cloaked, 4); } catch (Exception) { }
        if (cloaked != 0 || (GetWindowLong(h, -20) & 0x20) != 0) return true;
        Okno o = Info(h);
        if (o.W <= 0 || o.Ht <= 0 || o.Cls == "RukiOver" || o.Cls == "Progman" || o.Cls == "WorkerW") return true;
        all.Add(o); at.Add(Vis(h)); return true;
      }, IntPtr.Zero);
      Region show = new Region(); show.MakeEmpty();
      using (Region covered = new Region()) {
        covered.MakeEmpty();
        for (int i = 0; i < all.Count; i++) {
          Okno o = all[i]; Rectangle w = at[i]; w.Offset(-r.X, -r.Y);
          bool ours = false; foreach (string n in procs) if (String.Equals(n, o.Proc, StringComparison.OrdinalIgnoreCase)) ours = true;
          if (ours && o.Cls == "#32770" && System.Text.RegularExpressions.Regex.IsMatch((o.Title ?? "").Trim().ToLower(), filesRe)) ours = false;
          Rectangle c = w;                                             // раскрытое меню рисует тень само: справа и снизу под ней видно чужое
          if (ours && String.IsNullOrEmpty(o.Title) && w.Width > 30 && w.Height > 20) { c.Width -= 5; c.Height -= 5; }
          if (ours) using (Region v = new Region(c)) { v.Exclude(covered); show.Union(v); }
          covered.Union(w);
        }
      }
      return show;
    }
    // Одно окно без сжатия и без мыши; чужое поверх него — серым. R — отпечатки строк картинки (0 — строка одного цвета): по ним видно,
    // сдвинулась ли страница и на сколько. Берём 30–70 % ширины: край листа у текущей страницы меняет цвет.
    public class Kadr { public Bitmap B; public int[] R; }
    public static Kadr Part(long hl, string[] procs, string filesRe) {
      Rectangle v = Rectangle.Intersect(Vis(new IntPtr(hl)), SystemInformation.VirtualScreen);
      if (v.Width < 40 || v.Height < 40) return null;
      Kadr k = new Kadr(); k.B = new Bitmap(v.Width, v.Height, PixelFormat.Format24bppRgb);
      using (Graphics g = Graphics.FromImage(k.B)) {
        g.CopyFromScreen(v.X, v.Y, 0, 0, v.Size, CopyPixelOperation.SourceCopy);
        using (Region hide = new Region(new Rectangle(0, 0, v.Width, v.Height))) using (Region own = Own(v, procs, filesRe)) using (Brush b = new SolidBrush(Color.FromArgb(120, 120, 124))) {
          hide.Exclude(own); g.FillRegion(b, hide);
        }
      }
      BitmapData d = k.B.LockBits(new Rectangle(0, 0, v.Width, v.Height), ImageLockMode.ReadOnly, PixelFormat.Format24bppRgb);
      try {
        int x1 = v.Width / 10 * 3 * 3, len = v.Width / 10 * 4 * 3; byte[] s = new byte[len]; k.R = new int[v.Height];
        for (int y = 0; y < v.Height; y++) {
          Marshal.Copy(new IntPtr(d.Scan0.ToInt64() + (long)y * d.Stride + x1), s, 0, len);
          uint f = 2166136261; bool flat = true;
          for (int i = 0; i < len; i++) { f = unchecked((f ^ s[i]) * 16777619); if (i > 2 && s[i] != s[i - 3]) flat = false; }
          k.R[y] = flat ? 0 : (f == 0 ? 1 : unchecked((int)f));
        }
      } finally { k.B.UnlockBits(d); }
      return k;
    }
    public static byte[] Png(Kadr k) { using (MemoryStream ms = new MemoryStream()) { k.B.Save(ms, ImageFormat.Png); return ms.ToArray(); } }
    static string Said(IntPtr h) { StringBuilder s = new StringBuilder(260); IntPtr res; SendMessageTimeout(h, 0x0D, new IntPtr(256), s, 2, 300, out res); return s.ToString(); }
    // кнопки окна по подписям: программы на Delphi не отдают их через UI Automation. Только кнопки — поля не читаем.
    public static List<Okno> Buttons(long hl) {
      List<Okno> list = new List<Okno>();
      EnumChildWindows(new IntPtr(hl), delegate (IntPtr c, IntPtr l) {
        if (!IsWindowVisible(c)) return true;
        StringBuilder cl = new StringBuilder(256); GetClassName(c, cl, 256); string n = cl.ToString().ToLower();
        if (n.IndexOf("button") < 0 && n.IndexOf("btn") < 0) return true;
        RECT r; GetWindowRect(c, out r); Okno o = new Okno(); o.H = c.ToInt64(); o.Cls = n; o.Title = Said(c).Replace("&", "").Trim();
        o.X = r.Left; o.Y = r.Top; o.W = r.Right - r.Left; o.Ht = r.Bottom - r.Top;
        if (o.Title.Length > 0 && o.W > 4 && o.Ht > 4) list.Add(o);
        return true;
      }, IntPtr.Zero);
      return list;
    }
    // что сейчас в поле, где курсор (нужно одному «отчёту»: та ли это дата)
    public static string FocusText() {
      uint pid; uint t = GetWindowThreadProcessId(GetForegroundWindow(), out pid);
      GUITHREAD g = new GUITHREAD(); g.cbSize = Marshal.SizeOf(typeof(GUITHREAD));
      if (!GetGUIThreadInfo(t, ref g) || g.focus == IntPtr.Zero) return "";
      return Said(g.focus);
    }
    public static void Shut(long h) { PostMessage(new IntPtr(h), 0x0010, IntPtr.Zero, IntPtr.Zero); } // WM_CLOSE — то же, что крестик в заголовке окна
    public static Okno At(int x, int y) {
      POINT p; p.X = x; p.Y = y; IntPtr h = WindowFromPoint(p); if (h == IntPtr.Zero) return null;
      IntPtr k = GetAncestor(h, 2); return Info(k == IntPtr.Zero ? h : k);
    }
    [DllImport("user32.dll", SetLastError = true)] static extern IntPtr OpenInputDesktop(uint f, bool inherit, uint access);
    [DllImport("user32.dll")] static extern bool CloseDesktop(IntPtr h);
    [DllImport("wtsapi32.dll", SetLastError = true)] static extern bool WTSQuerySessionInformation(IntPtr srv, int sess, int cls, out IntPtr buf, out uint bytes);
    [DllImport("wtsapi32.dll")] static extern void WTSFreeMemory(IntPtr p);
    // 0 — экран виден, 1 — заблокирован (или окно разрешения Windows), 2 — сеанс отключён, 3 — виден, но сюда подключены по удалённому рабочему столу
    public static int Session() {
      try {
        IntPtr b; uint n;
        if (WTSQuerySessionInformation(IntPtr.Zero, -1, 8, out b, out n)) { int s = n >= 4 ? Marshal.ReadInt32(b) : 0; WTSFreeMemory(b); if (s == 4) return 2; }
      } catch (Exception) { }
      try { IntPtr d = OpenInputDesktop(0, false, 1); if (d == IntPtr.Zero) return 1; CloseDesktop(d); } catch (Exception) { }
      try { if (SystemInformation.TerminalServerSession) return 3; } catch (Exception) { }
      return 0;
    }
    static uint Now() { return unchecked((uint)Environment.TickCount); }
    static uint LastIn() { // когда был последний ввод — чей угодно; Windows не ответила — считаем, что сейчас
      LASTINPUT i = new LASTINPUT(); i.cbSize = (uint)Marshal.SizeOf(typeof(LASTINPUT)); return GetLastInputInfo(ref i) ? i.dwTime : Now();
    }
    static void Send(INPUT[] i) { Kto.See(LastIn()); SendInput((uint)i.Length, i, Marshal.SizeOf(typeof(INPUT))); Kto.Own(Now()); }
    public static int Idle() { uint l = LastIn(); return Kto.Idle(l, Now()); } // сколько секунд ЧЕЛОВЕК не трогал мышь и клавиатуру
    // вопрос человеку за компьютером: 1 — можно, 0 — не сейчас, -1 — не ответил
    public static int Ask(string title, string text, string yes, string no, int sec) {
      int ans = -1;
      using (Form f = new Form()) using (Font big = new Font("Segoe UI", 11f)) {
        f.Text = title; f.TopMost = true; f.FormBorderStyle = FormBorderStyle.FixedDialog; f.MaximizeBox = false; f.MinimizeBox = false;
        f.StartPosition = FormStartPosition.CenterScreen; f.ClientSize = new Size(470, 190); f.Font = big; f.ShowInTaskbar = true;
        Label l = new Label(); l.Text = text; l.Bounds = new Rectangle(18, 16, 434, 110); f.Controls.Add(l);
        Button a = new Button(); a.Text = yes; a.Bounds = new Rectangle(18, 136, 200, 38); a.Click += delegate { ans = 1; f.Close(); }; f.Controls.Add(a);
        Button b = new Button(); b.Text = no; b.Bounds = new Rectangle(252, 136, 200, 38); b.Click += delegate { ans = 0; f.Close(); }; f.Controls.Add(b);
        f.Show(); DateTime t = DateTime.Now;
        while (f.Visible && (DateTime.Now - t).TotalSeconds < sec) { Application.DoEvents(); Thread.Sleep(30); }
      }
      Application.DoEvents(); return ans;
    }
    // значок у часов: видно, что программа есть; меню — пауза, журнал, выход
    static NotifyIcon tray; public static int TrayClick;
    public static void Tray(string tip, bool paused) {
      if (tray == null) {
        tray = new NotifyIcon(); ContextMenuStrip m = new ContextMenuStrip();
        m.Items.Add("Пауза", null, delegate { TrayClick = 1; });
        m.Items.Add("Что делал (журнал)", null, delegate { TrayClick = 2; });
        m.Items.Add("Выйти до следующего включения", null, delegate { TrayClick = 3; });
        tray.ContextMenuStrip = m;
        using (Bitmap b = new Bitmap(32, 32)) using (Graphics g = Graphics.FromImage(b)) using (Font f = new Font("Segoe UI", 17f, FontStyle.Bold)) {
          g.SmoothingMode = SmoothingMode.AntiAlias; using (Brush br = new SolidBrush(Color.FromArgb(46, 125, 80))) g.FillEllipse(br, 1, 1, 30, 30);
          g.DrawString("К", f, Brushes.White, 4, 0); tray.Icon = Icon.FromHandle(b.GetHicon());
        }
      }
      tray.ContextMenuStrip.Items[0].Text = paused ? "Снять с паузы" : "Пауза на час";
      tray.Text = tip.Length > 62 ? tip.Substring(0, 62) : tip; tray.Visible = true; Application.DoEvents();
    }
    public static void TrayHide() { if (tray != null) { tray.Visible = false; tray.Dispose(); tray = null; Application.DoEvents(); } }

    // Мышь — видно глазом: плавно, ~250 мс
    public static void Move(int x, int y, int ms) {
      POINT p; GetCursorPos(out p); Kto.See(LastIn());
      int steps = Math.Max(1, ms / 15);
      for (int i = 1; i <= steps; i++) {
        double t = (double)i / steps; t = t < 0.5 ? 2 * t * t : 1 - Math.Pow(-2 * t + 2, 2) / 2;
        SetCursorPos((int)Math.Round(p.X + (x - p.X) * t), (int)Math.Round(p.Y + (y - p.Y) * t));
        Thread.Sleep(15);
      }
      SetCursorPos(x, y); Kto.Own(Now());
    }
    static void Mouse(uint flags, int data) {
      INPUT[] i = new INPUT[1]; i[0].type = 0; i[0].u.mi.dwFlags = flags; i[0].u.mi.mouseData = unchecked((uint)data);
      Send(i);
    }
    public static void MouseButton(string b, bool down) {
      uint f = b == "right" ? (down ? 0x8u : 0x10u) : b == "middle" ? (down ? 0x20u : 0x40u) : (down ? 0x2u : 0x4u);
      Mouse(f, 0);
    }
    public static void Click(string b, int count) {
      for (int i = 0; i < count; i++) { MouseButton(b, true); Thread.Sleep(35); MouseButton(b, false); Thread.Sleep(count > 1 ? 70 : 40); }
    }
    public static void Wheel(int clicks) { Mouse(0x0800, clicks * 120); }

    static bool Ext(ushort vk) { return (vk >= 0x21 && vk <= 0x28) || vk == 0x2D || vk == 0x2E || vk == 0x5B || vk == 0x5C || vk == 0x6F || vk == 0x90 || vk == 0xA3 || vk == 0xA5; }
    public static void Key(ushort vk, bool up) {
      INPUT[] i = new INPUT[1]; i[0].type = 1; i[0].u.ki.wVk = vk; i[0].u.ki.wScan = (ushort)MapVirtualKey(vk, 0);
      i[0].u.ki.dwFlags = (up ? 2u : 0u) | (Ext(vk) ? 1u : 0u);
      Send(i);
    }
    public static void Combo(ushort[] vks) {
      for (int i = 0; i < vks.Length; i++) { Key(vks[i], false); Thread.Sleep(25); }
      for (int i = vks.Length - 1; i >= 0; i--) { Key(vks[i], true); Thread.Sleep(15); }
    }
    public static void TypeText(string s) {
      foreach (char ch in s) {
        if (ch == '\r') continue;
        if (ch == '\n') { Combo(new ushort[] { 0x0D }); continue; }
        INPUT[] i = new INPUT[2];
        i[0].type = 1; i[0].u.ki.wScan = ch; i[0].u.ki.dwFlags = 0x4;
        i[1] = i[0]; i[1].u.ki.dwFlags = 0x4 | 0x2;
        Send(i);
        Thread.Sleep(6);
      }
    }

    static Okno Info(IntPtr h) {
      Okno o = new Okno(); o.H = h.ToInt64();
      int n = GetWindowTextLength(h); StringBuilder sb = new StringBuilder(n + 2); GetWindowText(h, sb, n + 2); o.Title = sb.ToString();
      StringBuilder cl = new StringBuilder(256); GetClassName(h, cl, 256); o.Cls = cl.ToString();
      uint pid; GetWindowThreadProcessId(h, out pid);
      try { o.Proc = Process.GetProcessById((int)pid).ProcessName; } catch (Exception) { o.Proc = ""; }
      RECT r; GetWindowRect(h, out r); o.X = r.Left; o.Y = r.Top; o.W = r.Right - r.Left; o.Ht = r.Bottom - r.Top; o.Min = IsIconic(h);
      return o;
    }
    public static Okno Fore() { IntPtr h = GetForegroundWindow(); return h == IntPtr.Zero ? null : Info(h); }
    // 🖱 19.12: где в окне Chrome сама страница (без вкладок и адресной строки) — чтобы настоящая мышь шла точно к месту нажатия
    public static int[] View(long hl) {
      int[] best = null; long area = 0;
      EnumChildWindows(new IntPtr(hl), delegate (IntPtr c, IntPtr l) {
        StringBuilder cl = new StringBuilder(256); GetClassName(c, cl, 256);
        if (cl.ToString() != "Chrome_RenderWidgetHostHWND" || !IsWindowVisible(c)) return true;
        RECT r; GetWindowRect(c, out r); long a = (long)(r.Right - r.Left) * (r.Bottom - r.Top);
        if (a > area) { area = a; best = new int[] { r.Left, r.Top, r.Right - r.Left, r.Bottom - r.Top }; }
        return true;
      }, IntPtr.Zero);
      return best;
    }
    public static List<Okno> Windows(bool owned) { // owned — и окна поверх главного: «Фильтр отчета», «Preview»
      List<Okno> list = new List<Okno>();
      EnumWindows(delegate (IntPtr h, IntPtr l) {
        if (!IsWindowVisible(h) || (!owned && GetWindow(h, 4) != IntPtr.Zero)) return true;
        if ((GetWindowLong(h, -20) & 0x80) != 0) return true;
        int cloaked = 0; try { DwmGetWindowAttribute(h, 14, out cloaked, 4); } catch (Exception) { }
        if (cloaked != 0 || GetWindowTextLength(h) == 0) return true;
        Okno o = Info(h);
        if (o.Cls == "Progman" || o.Cls == "Shell_TrayWnd" || o.Cls == "RukiOver") return true;
        list.Add(o);
        return true;
      }, IntPtr.Zero);
      return list;
    }
    public static bool Activate(long hl) {
      IntPtr h = new IntPtr(hl);
      if (IsIconic(h)) ShowWindow(h, 9);
      IntPtr fg = GetForegroundWindow(); uint pid; uint t = GetWindowThreadProcessId(fg, out pid); uint me = GetCurrentThreadId();
      bool att = t != me && AttachThreadInput(me, t, true);
      BringWindowToTop(h); bool ok = SetForegroundWindow(h);
      if (att) AttachThreadInput(me, t, false);
      if (!ok || GetForegroundWindow() != h) { Kto.See(LastIn()); keybd_event(0x12, 0, 0, UIntPtr.Zero); keybd_event(0x12, 0, 2, UIntPtr.Zero); Kto.Own(Now()); SetForegroundWindow(h); }
      Thread.Sleep(120);
      return GetForegroundWindow() == h;
    }

    // Видно, что работают Руки: плашка внизу экрана и кружок на месте нажатия (в снимки не попадают)
    static Over banner;
    static string bannerText = "";
    public static void Banner(string text) {
      if (banner == null || banner.IsDisposed) {
        banner = new Over(); banner.BackColor = Color.FromArgb(28, 28, 32); banner.Opacity = 0.9;
        banner.Paint += delegate (object s, PaintEventArgs e) {
          e.Graphics.TextRenderingHint = System.Drawing.Text.TextRenderingHint.ClearTypeGridFit;
          using (Font f = new Font("Segoe UI", 10f)) using (Brush br = new SolidBrush(Color.White)) e.Graphics.DrawString(bannerText, f, br, 14, 7);
        };
      }
      bannerText = text;
      Size sz; using (Font f = new Font("Segoe UI", 10f)) sz = TextRenderer.MeasureText(text, f);
      Rectangle wa = System.Windows.Forms.Screen.PrimaryScreen.WorkingArea;
      banner.Bounds = new Rectangle(wa.Left + (wa.Width - sz.Width - 28) / 2, wa.Bottom - sz.Height - 14 - 16, sz.Width + 28, sz.Height + 14);
      if (!banner.Visible) { banner.Show(); try { SetWindowDisplayAffinity(banner.Handle, 0x11); } catch (Exception) { } }
      banner.Invalidate(); Application.DoEvents();
    }
    public static void BannerHide() { if (banner != null && !banner.IsDisposed && banner.Visible) { banner.Hide(); Application.DoEvents(); } }
    public static void Pump() { Application.DoEvents(); }
    public static void Ripple(int x, int y) {
      Over f = new Over(); f.BackColor = Color.Magenta; f.TransparencyKey = Color.Magenta; f.Bounds = new Rectangle(x - 22, y - 22, 44, 44);
      f.Paint += delegate (object s, PaintEventArgs e) { using (Pen p = new Pen(Color.FromArgb(255, 140, 0), 4)) e.Graphics.DrawEllipse(p, 4, 4, 35, 35); };
      f.Show(); try { SetWindowDisplayAffinity(f.Handle, 0x11); } catch (Exception) { }
      DateTime t = DateTime.Now; while ((DateTime.Now - t).TotalMilliseconds < 320) { Application.DoEvents(); Thread.Sleep(15); }
      f.Close(); f.Dispose(); Application.DoEvents();
    }
  }
}
'@
  # ⚡ 19.12 «Ускорение»: собранный код — в файле рядом (ruki-pc-<отпечаток>.dll): следующий запуск не ждёт сборки 1–3 с.
  # Не вышло (антивирус, нет места) — собираем в памяти, как раньше.
  $Собрано = $false
  try {
    $отп = [BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($КодCs + $PSVersionTable.PSVersion))).Replace('-', '').Substring(0, 12)
    $Dll = Join-Path $Папка ('ruki-pc-' + $отп + '.dll')
    if (-not (Test-Path -LiteralPath $Dll)) {
      Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition $КодCs -OutputAssembly $Dll -OutputType Library -ErrorAction Stop
    }
    if (-not ('RukiPc.W' -as [type])) { Add-Type -LiteralPath $Dll -ErrorAction Stop }
    $Собрано = [bool]('RukiPc.W' -as [type])
    Get-ChildItem -LiteralPath $Папка -Filter 'ruki-pc-*.dll' -ErrorAction SilentlyContinue | Where-Object { $_.FullName -ne $Dll } |
      Remove-Item -Force -ErrorAction SilentlyContinue
  } catch { $Собрано = $false }
  if (-not $Собрано) { Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition $КодCs }
  [RukiPc.W]::Dpi()
}

# Подделка для проверки на Linux: состояние экрана — из файла RUKI_PC_FAKE (перечитывается на каждую команду), действия — в журнал ответа
$Script:ФейкМышь = $null; $Script:ФейкКликов = 0; $Script:ФейкСдвиг = 0; $Script:ФейкАктив = 0; $Script:ФейкБыл = 0; $Script:ФейкПоле = $null; $Script:ФейкЗакрыто = @()
function Фейк-Окна($ф) { return @($ф.окна | Where-Object { $_ -and (-not $_.после -or $Script:ФейкКликов -ge [int]$_.после) -and (-not $_.до -or $Script:ФейкКликов -lt [int]$_.до) -and ($_.держится -or $Script:ФейкЗакрыто -notcontains [long]$_.h) }) }
function Фейк { if ($env:RUKI_PC_FAKE -and (Test-Path -LiteralPath $env:RUKI_PC_FAKE)) { return (Get-Content -LiteralPath $env:RUKI_PC_FAKE -Raw -Encoding UTF8 | ConvertFrom-Json) }; return $null }
function Действие([string]$т) { $Script:Действия.Add($т) }
$ФЕЙК_JPEG = '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRofHh0aHBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/wAALCAABAAEBAREA/8QAFAABAAAAAAAAAAAAAAAAAAAACf/EABQQAQAAAAAAAAAAAAAAAAAAAAD/2gAIAQEAAD8AKp//2Q=='

function W-Экран { # @(x0, y0, w, h)
  if (-not $Тест) { return [RukiPc.W]::Screen() }
  $ф = Фейк; if ($ф -and $ф.экран) { return @([int]$ф.экран.x, [int]$ф.экран.y, [int]$ф.экран.w, [int]$ф.экран.h) }
  return @(0, 0, 1920, 1080)
}
function W-Курсор {
  if (-not $Тест) { return [RukiPc.W]::Cursor() }
  if ($null -eq $Script:ФейкМышь) { $ф = Фейк; $Script:ФейкМышь = if ($ф -and $ф.курсор) { @([int]$ф.курсор[0], [int]$ф.курсор[1]) } else { @(500, 400) } }
  return $Script:ФейкМышь
}
function W-Снимок([long]$качество) {
  if ($Касса) {
    if ($Тест) { Действие ('снимок только: ' + ((@($Касса.программы) | ForEach-Object { $_.процесс }) -join ',')); return $ФЕЙК_JPEG }
    return [RukiPc.W]::ShotOnly($КАДР_Ш, $КАДР_В, $качество, [string[]]@(@($Касса.программы) | ForEach-Object { [string]$_.процесс }), $КАССА_ФАЙЛЫ)
  }
  if ($Тест) { Действие 'снимок'; return $ФЕЙК_JPEG }
  return [RukiPc.W]::Shot($КАДР_Ш, $КАДР_В, $качество)
}
function W-Мышь([int]$x, [int]$y) { if ($Тест) { $Script:ФейкМышь = @($x, $y); Действие "мышь $x,$y"; return }; [RukiPc.W]::Move($x, $y, 260) }
function W-Кнопка([string]$к, [bool]$вниз) { if ($Тест) { Действие ("кнопка $к " + $(if ($вниз) { 'вниз' } else { 'вверх' })); return }; [RukiPc.W]::MouseButton($к, $вниз) }
function W-Клик([string]$к, [int]$раз) { if ($Тест) { $Script:ФейкКликов++; $Script:ФейкПоле = $null; Действие "клик $к x$раз"; return }; [RukiPc.W]::Click($к, $раз) }
function W-Колесо([int]$щелчков) { if ($Тест) { Действие "колесо $щелчков"; return }; [RukiPc.W]::Wheel($щелчков) }
function W-Клавиши([int[]]$коды) { if ($Тест) { $ф = Фейк; if ($коды[0] -eq 0x22 -and $ф.лист) { $Script:ФейкСдвиг = [Math]::Min($Script:ФейкСдвиг + [int]$ф.лист.шаг, [Math]::Max(0, [int]$ф.лист.всего - [int]$ф.лист.высота + 70)) }; Действие ('клавиши ' + (($коды | ForEach-Object { '{0:X2}' -f $_ }) -join '+')); return }; [RukiPc.W]::Combo([uint16[]]$коды) }
function W-Печать([string]$т) { if ($Тест) { if (-not (Фейк).поле_не_берёт) { $Script:ФейкПоле = $т }; Действие ('печать ' + $т.Length + ' зн.'); return }; [RukiPc.W]::TypeText($т) }
function W-Волна([int]$x, [int]$y) { if ($Тест) { Действие "волна $x,$y"; return }; try { [RukiPc.W]::Ripple($x, $y) } catch { } }
function W-Плашка([bool]$вкл) {
  if ($Тест) { return }
  try { if ($вкл -and $Касса) { [RukiPc.W]::Banner('Помощник кассы работает в программе «' + (Касса-Имена) + '»  ·  остановить: мышь в левый верхний угол экрана') }
    elseif ($вкл) { [RukiPc.W]::Banner('Руки Мастерской работают на этом компьютере  ·  остановить: мышь в левый верхний угол экрана') } else { [RukiPc.W]::BannerHide() } } catch { }
}
function W-Насос { if (-not $Тест) { try { [RukiPc.W]::Pump() } catch { } } }
function Окно-Из($о) {
  if ($null -eq $о) { return $null }
  if ($Тест) { return @{ h = [long]$о.h; заголовок = [string]$о.заголовок; процесс = [string]$о.процесс; класс = [string]$о.класс; свёрнуто = [bool]$о.свёрнуто
                          x = [int]$о.x; y = [int]$о.y; w = [int]$о.w; ht = [int]$о.ht; вид = $о.вид } }
  return @{ h = [long]$о.H; заголовок = [string]$о.Title; процесс = [string]$о.Proc; класс = [string]$о.Cls; свёрнуто = [bool]$о.Min
            x = [int]$о.X; y = [int]$о.Y; w = [int]$о.W; ht = [int]$о.Ht }
}
function W-Окна {
  $спис = if ($Тест) { $ф = Фейк; @(Фейк-Окна $ф | ForEach-Object { Окно-Из $_ }) } else { @([RukiPc.W]::Windows([bool]$Касса) | ForEach-Object { Окно-Из $_ }) }
  # чужих окон Помощник кассы не видит даже по названию; у программ на Delphi есть ещё окно-хозяин 0×0 с тем же именем — это не окно
  if ($Касса) { return @($спис | Where-Object { (Касса-Наше $_) -and ($_.свёрнуто -or ([int]$_.w -ge 60 -and [int]$_.ht -ge 40)) }) }
  return @($спис)
}
function W-ОкноТочки([int]$x, [int]$y) { # чьё окно под точкой экрана
  if (-not $Тест) { return (Окно-Из ([RukiPc.W]::At($x, $y))) }
  $ф = Фейк
  return (Окно-Из (@(Фейк-Окна $ф) | Where-Object { [int]$_.w -and $x -ge [int]$_.x -and $x -lt [int]$_.x + [int]$_.w -and $y -ge [int]$_.y -and $y -lt [int]$_.y + [int]$_.ht } | Select-Object -First 1))
}
function W-Простой { if ($Тест) { $ф = Фейк; if ($null -ne $ф.простой) { return [int]$ф.простой }; return 9999 }; return [RukiPc.W]::Idle() }
function W-Сеанс { if ($Тест) { $ф = Фейк; if ($null -ne $ф.сеанс) { return [int]$ф.сеанс }; return 0 }; return [RukiPc.W]::Session() }
# 29.12: экран заблокирован или удалённый рабочий стол закрыли — окна Windows не рисует, снимок был бы чёрным, а нажатия уходили бы в никуда
function Сеанс-Проверить([string]$что) {
  if ($что -in @('жди', 'пинг', 'повершелл')) { return }
  $с = W-Сеанс
  if ($с -eq 1) { throw '🔒 Экран компьютера заблокирован (или Windows ждёт разрешения) — ничего не видно и не нажать. Пусть за ним войдут в Windows; пароль здесь не вводим.' }
  if ($с -eq 2) { throw '🔌 К этому компьютеру подключались удалённо и отключились — рабочий стол закрыт, ничего не видно. Пусть за ним войдут в Windows или подключатся снова.' }
}
function W-Спросить([string]$т) { # 1 — можно, 0 — не сейчас, -1 — не ответил
  if ($Тест) { Действие 'вопрос человеку'; $ф = Фейк; if ($null -ne $ф.человек) { return [int]$ф.человек }; return -1 }
  return [RukiPc.W]::Ask('Помощник кассы', $т, 'Можно', 'Не сейчас', 40)
}
function W-Активное {
  if ($Тест) { $ф = Фейк; if (-not $ф) { return $null }; if ($Script:ФейкБыл -ne [long]$ф.активное) { $Script:ФейкАктив = 0 }; $кто = if ($Script:ФейкАктив) { $Script:ФейкАктив } else { [long]$ф.активное }; return (Окно-Из (@(Фейк-Окна $ф) | Where-Object { [long]$_.h -eq $кто } | Select-Object -First 1)) }
  return (Окно-Из ([RukiPc.W]::Fore()))
}
function W-Вперёд([long]$h) { if ($Тест) { $Script:ФейкАктив = $h; $Script:ФейкБыл = [long](Фейк).активное; Действие "окно $h"; return $true }; return [RukiPc.W]::Activate($h) }
function W-Рамка($о) { # @(x, y, w, h) — окно, как его видно глазом
  if ($Тест) { return @([int]$о.x, [int]$о.y, [int]$о.w, [int]$о.ht) }
  return [RukiPc.W]::Frame([long]$о.h)
}
function W-Часть([long]$h) { # одно окно кассы без сжатия: @{ ряды — отпечатки строк; вид — картинка }
  if (-not $Тест) {
    $к = [RukiPc.W]::Part($h, [string[]]@(@($Касса.программы) | ForEach-Object { [string]$_.процесс }), $КАССА_ФАЙЛЫ)
    if ($null -eq $к) { return $null }
    return @{ ряды = $к.R; вид = $к }
  }
  $л = (Фейк).лист; $в = [int]$л.высота; $ряды = New-Object 'int[]' $в     # 50 строк панели сверху, 20 — строка состояния, между ними страница
  $полоса = $л.ряды                                                         # ряды страницы может дать сам тест
  for ($y = 0; $y -lt $в; $y++) {
    if ($y -lt 50) { $ряды[$y] = 900000 + $y } elseif ($y -ge $в - 20) { $ряды[$y] = 800000 + $y }
    elseif ($null -ne $полоса) { $п = $Script:ФейкСдвиг + $y - 50; $ряды[$y] = if ($п -lt $полоса.Count) { [int]$полоса[$п] } else { 0 } }
    else { $п = $Script:ФейкСдвиг + $y - 50; $ряды[$y] = if ($п -ge [int]$л.всего -or $п % 18 -gt 12) { 0 } elseif ($п % 18 -eq 0) { 7 } else { 100000 + $п } }
  }
  return @{ ряды = $ряды; вид = $Script:ФейкСдвиг }
}
function W-Png($к) { if ($Тест) { return ,([Text.Encoding]::UTF8.GetBytes('кадр ' + $к.вид + ';')) }; return ,([RukiPc.W]::Png($к.вид)) }
function W-Забыть($к) { if (-not $Тест -and $null -ne $к -and $к.вид) { try { $к.вид.B.Dispose() } catch { } } }
function W-Кнопки([long]$h) { # кнопки окна по подписям: @{ имя; x; y; w; h }
  if ($Тест) { $ф = Фейк; if (-not $ф.кнопки -or -not $ф.кнопки.("$h")) { return @() }; return @($ф.кнопки.("$h") | ForEach-Object { @{ имя = [string]$_.имя; x = [int]$_.x; y = [int]$_.y; w = [int]$_.w; h = [int]$_.h } }) }
  return @([RukiPc.W]::Buttons($h) | ForEach-Object { @{ имя = [string]$_.Title; x = [int]$_.X; y = [int]$_.Y; w = [int]$_.W; h = [int]$_.Ht } })
}
function W-Закрыть([long]$h) { if ($Тест) { $Script:ФейкЗакрыто += $h; Действие "закрыть окно $h"; return }; [RukiPc.W]::Shut($h) }    # только «Preview», который сами и открыли
function W-ВПоле { if ($Тест) { $ф = Фейк; if ($null -eq $ф.вполе) { return '' }; if ($null -ne $Script:ФейкПоле) { return $Script:ФейкПоле }; if ($ф.вполе -isnot [string]) { return [string]$ф.вполе.("$($Script:ФейкМышь[1])") }; return [string]$ф.вполе }; return [RukiPc.W]::FocusText() }
function W-Страница($о) { # @(x, y, w, h) самой страницы в окне Chrome; нет — $null
  if ($Тест) { if ($о.вид) { return @([int]$о.вид[0], [int]$о.вид[1], [int]$о.вид[2], [int]$о.вид[3]) }; return $null }
  return [RukiPc.W]::View([long]$о.h)
}

# UI Automation: что есть в окне — кнопки, поля, пункты; на Linux — из подделки
$ТИПЫ = @{ Button = 'кнопка'; SplitButton = 'кнопка'; Edit = 'поле'; ComboBox = 'список'; ListItem = 'пункт'; MenuItem = 'меню';
           TabItem = 'вкладка'; CheckBox = 'галочка'; RadioButton = 'выбор'; Hyperlink = 'ссылка'; TreeItem = 'ветка'; DataItem = 'ячейка';
           Text = 'текст'; Document = 'документ'; Spinner = 'число'; Slider = 'ползунок'; HeaderItem = 'заголовок'; Custom = 'элемент' }
function Описать-Эл($эл) {
  try {
    $c = $эл.Cached
    $тип = ([string]$c.ControlType.ProgrammaticName) -replace '^ControlType\.', ''
    if (-not $ТИПЫ.ContainsKey($тип)) { return $null }
    $р = $c.BoundingRectangle
    if ($c.IsOffscreen -or $р.IsEmpty -or [double]::IsInfinity($р.Width) -or $р.Width -lt 2 -or $р.Height -lt 2) { return $null }
    $имя = ([string]$c.Name -replace '\s+', ' ').Trim()
    $знач = ''
    if (-not $c.IsPassword) {
      try { $в = $эл.GetCachedPropertyValue([System.Windows.Automation.ValuePattern]::ValueProperty); if ($в -is [string]) { $знач = ($в -replace '\s+', ' ').Trim() } } catch { }
    }
    if (-not $имя -and -not $знач -and $тип -notin @('Edit', 'ComboBox', 'Document')) { return $null }
    if ($тип -eq 'Custom' -and -not $имя) { return $null }
    return @{ имя = $имя; тип = $тип; x = [int]$р.X; y = [int]$р.Y; w = [int]$р.Width; h = [int]$р.Height; пароль = [bool]$c.IsPassword;
              вкл = [bool]$c.IsEnabled; знач = $знач; эл = $эл }
  } catch { return $null }
}
function W-Элементы([long]$h) {
  if ($Тест) {
    $ф = Фейк; $все = @()
    if ($ф -and $ф.элементы -and $ф.элементы.("$h")) {
      $все = @($ф.элементы.("$h") | ForEach-Object { @{ имя = [string]$_.имя; тип = [string]$_.тип; x = [int]$_.x; y = [int]$_.y; w = [int]$_.w; h = [int]$_.h;
        пароль = [bool]$_.пароль; вкл = $true; знач = [string]$_.знач; эл = $null } })
    }
    return @{ список = $все; обрезано = $false }
  }
  $A = [System.Windows.Automation.AutomationElement]
  $cr = New-Object System.Windows.Automation.CacheRequest
  foreach ($п in @($A::NameProperty, $A::ControlTypeProperty, $A::BoundingRectangleProperty, $A::IsOffscreenProperty, $A::IsPasswordProperty,
                   $A::IsEnabledProperty, $A::ClassNameProperty, [System.Windows.Automation.ValuePattern]::ValueProperty)) { $cr.Add($п) }
  $cr.TreeFilter = [System.Windows.Automation.Automation]::ControlViewCondition
  $обход = [System.Windows.Automation.TreeWalker]::ControlViewWalker
  $корни = New-Object System.Collections.Generic.List[object]
  # открытые меню и всплывающие списки — отдельные окна поверх остальных: их первыми
  try {
    $cr.Push()
    try {
      $меню = $A::RootElement.FindAll([System.Windows.Automation.TreeScope]::Children,
        (New-Object System.Windows.Automation.PropertyCondition($A::ControlTypeProperty, [System.Windows.Automation.ControlType]::Menu)))
    } finally { $cr.Pop() }
    foreach ($м in $меню) { $корни.Add($м) }
  } catch { }
  try { $корни.Add(($A::FromHandle([IntPtr]$h)).GetUpdatedCache($cr)) } catch { }
  $итог = New-Object System.Collections.Generic.List[object]
  $часы = [Diagnostics.Stopwatch]::StartNew(); $узлов = 0; $обрезано = $false
  $стек = New-Object System.Collections.Generic.Stack[object]
  for ($i = $корни.Count - 1; $i -ge 0; $i--) { $стек.Push(@($корни[$i], 0)) }
  while ($стек.Count) {
    if ($часы.ElapsedMilliseconds -gt 6000 -or $узлов -gt 3000 -or $итог.Count -ge 400) { $обрезано = $true; break }
    $пара = $стек.Pop(); $эл = $пара[0]; $глуб = $пара[1]; $узлов++
    $о = Описать-Эл $эл
    if ($о) { $итог.Add($о) }
    if ($глуб -ge 30) { continue }
    $дети = New-Object System.Collections.Generic.List[object]
    try { $д = $обход.GetFirstChild($эл, $cr) } catch { $д = $null }
    while ($null -ne $д -and $дети.Count -lt 500) { $дети.Add($д); try { $д = $обход.GetNextSibling($д, $cr) } catch { $д = $null } }
    for ($i = $дети.Count - 1; $i -ge 0; $i--) { $стек.Push(@($дети[$i], $глуб + 1)) }
  }
  return @{ список = $итог.ToArray(); обрезано = $обрезано }
}
function W-Под([int]$x, [int]$y) { # что под точкой экрана: @{имя; тип}
  if ($Тест) { $ф = Фейк; if ($ф -and $ф.под) { return @{ имя = [string]$ф.под.имя; тип = [string]$ф.под.тип } }; return @{ имя = ''; тип = '' } }
  try {
    $э = [System.Windows.Automation.AutomationElement]::FromPoint((New-Object System.Windows.Point($x, $y)))
    return @{ имя = ([string]$э.Current.Name).Trim(); тип = ([string]$э.Current.ControlType.ProgrammaticName) -replace '^ControlType\.', '' }
  } catch { return @{ имя = ''; тип = '' } }
}
function W-Фокус {
  if ($Тест) { $ф = Фейк; if ($ф -and $ф.фокус) { return @{ имя = [string]$ф.фокус.имя; тип = [string]$ф.фокус.тип; пароль = [bool]$ф.фокус.пароль } }; return @{ имя = ''; тип = ''; пароль = $false } }
  try {
    $э = [System.Windows.Automation.AutomationElement]::FocusedElement
    return @{ имя = ([string]$э.Current.Name).Trim(); тип = ([string]$э.Current.ControlType.ProgrammaticName) -replace '^ControlType\.', ''; пароль = [bool]$э.Current.IsPassword }
  } catch { return @{ имя = ''; тип = ''; пароль = $false } }
}
function W-Шаблоном($эл) { # нажать без мыши (элемент за краем экрана): Invoke / Toggle / Select / Expand
  if ($Тест -or $null -eq $эл) { Действие 'шаблон'; return $true }
  foreach ($ш in @([System.Windows.Automation.InvokePattern]::Pattern, [System.Windows.Automation.TogglePattern]::Pattern,
                   [System.Windows.Automation.SelectionItemPattern]::Pattern, [System.Windows.Automation.ExpandCollapsePattern]::Pattern)) {
    $о = $null
    if ($эл.TryGetCurrentPattern($ш, [ref]$о)) {
      if ($о -is [System.Windows.Automation.InvokePattern]) { $о.Invoke() }
      elseif ($о -is [System.Windows.Automation.TogglePattern]) { $о.Toggle() }
      elseif ($о -is [System.Windows.Automation.SelectionItemPattern]) { $о.Select() }
      else { $о.Expand() }
      return $true
    }
  }
  return $false
}
function W-Значение($эл, [string]$т) { # вписать значением (ValuePattern), если поле так умеет и после печати осталось не то
  if ($Тест -or $null -eq $эл) { return $false }
  try {
    $о = $null
    if (-not $эл.TryGetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern, [ref]$о)) { return $false }
    if ($о.Current.IsReadOnly) { return $false }
    if ([string]$о.Current.Value -eq $т) { return $true }
    $о.SetValue($т); return $true
  } catch { return $false }
}
function W-Запустить([string]$что, [string]$арг) {
  if ($Тест) { Действие ("запуск $что" + $(if ($арг) { " $арг" } else { '' })); return }
  # 1.3: запуск — в соседнем потоке, а мы тем временем обрабатываем сообщения Windows и не ждём дольше 10 с: `запусти mspaint`
  # дважды подвешивал программу (заявка «Агента» 20.12), а тот же запуск через `повершелл` проходил сразу
  $место = [RunspaceFactory]::CreateRunspace(); $место.ApartmentState = 'STA'; $место.ThreadOptions = 'ReuseThread'; $место.Open()
  $ps = [PowerShell]::Create(); $ps.Runspace = $место
  $null = $ps.AddCommand('Start-Process').AddParameter('FilePath', $что).AddParameter('ErrorAction', 'Stop')
  if ($арг) { $null = $ps.AddParameter('ArgumentList', $арг) }
  $ar = $ps.BeginInvoke(); $часы = [Diagnostics.Stopwatch]::StartNew()
  while (-not $ar.AsyncWaitHandle.WaitOne(50)) {
    W-Насос
    if ($часы.Elapsed.TotalSeconds -gt 10) { Запись "запуск ${что}: Windows не ответила за 10 с, не жду"; return }   # поток доделает сам
  }
  try { $null = $ps.EndInvoke($ar) } finally { $ps.Dispose(); $место.Dispose() }
}

# ───────────────────────────── общее: координаты кадра, проверки ─────────────────────────────
function Размер {
  $э = W-Экран
  $Сост.x0 = [int]$э[0]; $Сост.y0 = [int]$э[1]; $Сост.w = [int]$э[2]; $Сост.h = [int]$э[3]
  $Сост.масштаб = [Math]::Min(1.0, [Math]::Min($КАДР_Ш / [double]$Сост.w, $КАДР_В / [double]$Сост.h))
}
# Параметры — не X и Y: имена не различают регистр, $x осталась бы строкой, и «200» было бы меньше 2 — щелчок уходил в угол (до 1.6, 29.12)
function ВЭкран([string]$кадрX, [string]$кадрY) { # пиксели кадра → точка экрана
  if ($кадрX -notmatch '^\d+$' -or $кадрY -notmatch '^\d+$') { throw 'нужны X и Y — пиксели последнего кадра `система экран`: `система клик 640 300`' }
  $кш = [int][Math]::Round($Сост.w * $Сост.масштаб); $кв = [int][Math]::Round($Сост.h * $Сост.масштаб)
  if ([int]$кадрX -ge $кш -or [int]$кадрY -ge $кв) { throw "точка $кадрX,$кадрY за краем кадра ${кш}×${кв}" }
  $x = [int][Math]::Round($Сост.x0 + [int]$кадрX / $Сост.масштаб); $y = [int][Math]::Round($Сост.y0 + [int]$кадрY / $Сост.масштаб)
  if ($x -le 2 -and $y -le 2) { $x = 3; $y = 3 }          # угол экрана — это «стоп» Ильнура
  return @($x, $y)
}
function ВКадр([int]$x, [int]$y) { return ('' + [int][Math]::Round(($x - $Сост.x0) * $Сост.масштаб) + ',' + [int][Math]::Round(($y - $Сост.y0) * $Сост.масштаб)) }
function Стоп-Проверить {
  if ([datetime]::Now -lt $Сост.стопДо) { throw ('⛔ Ильнур остановил Руки (мышь в углу экрана) — до ' + $Сост.стопДо.ToString('HH:mm') + '. Жди или спроси его в теме.') }
  $м = W-Курсор
  if ([int]$м[0] -le 1 -and [int]$м[1] -le 1) {
    $Сост.стопДо = [datetime]::Now.AddMinutes(3)
    Запись 'стоп: мышь в углу'
    throw '⛔ Ильнур увёл мышь в левый верхний угол — Руки стоят 3 минуты. Не повторяй: спроси его в теме, продолжать ли.'
  }
}
function Окно-Проверить($о, [string]$что) { # банк — никогда
  if ($null -eq $о) { return }
  if ((Чисто ($о.заголовок + ' ' + $о.процесс)) -match $БАНК) {
    throw ('🛑 Активно окно банка («' + $о.заголовок + '») — Руки здесь ничего не делают: банк и оплата — только Ильнур. Переключись: `система окна`.')
  }
}
function Надпись-Проверить([string]$надпись, [bool]$да, [string]$как) {
  $н = (Чисто $надпись) -replace '^[^а-яa-z0-9]+', ''
  if (-not $н) { return }
  if ($Касса) { Касса-Надпись $н $да $надпись $как }
  if ($н -match $ОПЛАТА) { throw ('🛑 «' + $надпись + '» — это оплата: её Руки не нажимают никогда, даже с «да». Скажи Ильнуру — он оплатит сам.') }
  if (-not $да -and $н -match $РЕШАЮЩИЕ) {
    throw ('🛑 «' + $надпись + '» — решающая кнопка: жму только после «✅ Да, жми» Ильнура. Дойди до неё, сними `система экран` и закончи ' +
           'ответ строкой `✅ ДА, ЖМИ: <что именно сделаю, где>` — под ответом будут кнопки «✅ Да, жми / ✖️ Нет». Нажмёт «да» — повтори: ' + $как)
  }
}
function Консоль-Проверить($о, [bool]$да, [string]$что) { # консоль, «Выполнить», реестр — только с «да» (или повершелл)
  if ($null -eq $о -or $да) { return }
  $п = Чисто $о.процесс
  $run = ($о.класс -eq '#32770' -and $п -eq 'explorer' -and (Чисто $о.заголовок) -match '^(выполнить|run)$')
  if ($п -match $КОНСОЛЬ -or $run) {
    throw ('🛑 Активно «' + $о.заголовок + '» (' + $о.процесс + ') — ' + $что + ' сюда меняет компьютер: только с «да» Ильнура. ' +
           'Посмотреть — `система повершелл <команда>` (смотрящие идут сразу); поменять — `✅ ДА, ЖМИ: <команда>`, потом `--да`.')
  }
}
function Пароль-Проверить($о, $фокус) {
  if ($фокус -and $фокус.пароль) { throw '🛑 Курсор в поле пароля — пароли Руки не вписывают никогда. Пусть Ильнур введёт сам.' }
  if ($о -and (Чисто $о.заголовок) -match $ПАРОЛЬ_ОКНО) { throw ('🛑 Окно «' + $о.заголовок + '» просит пароль или PIN — их Руки не вписывают. Пусть Ильнур введёт сам.') }
}

# ───────────────────────────── PowerShell: смотрящее — сразу, меняющее — только с «да» ─────────────────────────────
$ПШ_МОЖНО = @('select-object', 'where-object', 'sort-object', 'measure-object', 'group-object', 'format-table', 'format-list', 'format-wide',
  'format-custom', 'out-string', 'out-null', 'convertto-json', 'convertto-csv', 'convertto-html', 'convertfrom-json', 'convertfrom-csv',
  'select-string', 'test-path', 'test-connection', 'test-netconnection', 'resolve-path', 'split-path', 'join-path', 'compare-object',
  'foreach-object', 'write-output', 'measure-command', 'start-sleep', 'resolve-dnsname')
$ПШ_ПРОГ = @{ 'ipconfig' = '^(/all|/displaydns)?$'; 'systeminfo' = '.*'; 'tasklist' = '^[/\w\s:=".*-]*$'; 'hostname' = '^$'; 'whoami' = '^(/\w+\s*)*$';
  'ping' = '.*'; 'nslookup' = '.*'; 'tracert' = '.*'; 'pathping' = '.*'; 'netstat' = '^(-\w+\s*)*$'; 'getmac' = '^(/\w+\s*)*$'; 'driverquery' = '^(/\w+\s*)*$';
  'where' = '.*'; 'findstr' = '.*'; 'nvidia-smi' = '^$' }
function ПШ-Секреты([string]$код) {
  if ((Чисто $код) -match $СЕКРЕТЫ) { return ('похоже на пароли или ключи («' + $Matches[0] + '») — это Руки не читают и не меняют никогда') }
  return ''
}
function ПШ-Разобрать([string]$код) { # '' — только смотрит, можно сразу; иначе — почему нужно «да»
  $т = $null; $о = $null
  $ast = [System.Management.Automation.Language.Parser]::ParseInput($код, [ref]$т, [ref]$о)
  if ($о -and $о.Count) { return ('не разобрал: ' + $о[0].Message) }
  foreach ($у in $ast.FindAll({ $true }, $true)) {
    if ($у -is [System.Management.Automation.Language.InvokeMemberExpressionAst]) { return ('вызывает метод .' + $у.Member.Extent.Text + '()') }
    if ($у -is [System.Management.Automation.Language.FileRedirectionAst]) { return 'пишет в файл (>)' }
    if ($у -is [System.Management.Automation.Language.AssignmentStatementAst] -and
        $у.Left -isnot [System.Management.Automation.Language.VariableExpressionAst]) { return ('меняет «' + $у.Left.Extent.Text + '»') }
    if ($у -is [System.Management.Automation.Language.VariableExpressionAst] -and $у.VariablePath.DriveName -and
        $у.VariablePath.DriveName -notin @('env', 'variable', 'global', 'script', 'local', 'private', 'using')) { return ('обращается к ' + $у.Extent.Text) }
    if ($у -is [System.Management.Automation.Language.CommandAst]) {
      if ($у.InvocationOperator -ne [System.Management.Automation.Language.TokenKind]::Unknown) { return 'запускает через & или .' }
      $имя = $у.GetCommandName()
      if (-not $имя) { return 'команда собирается на лету' }
      $имя = $имя.ToLower()
      $ал = Get-Alias -Name ([WildcardPattern]::Escape($имя)) -ErrorAction SilentlyContinue
      if ($ал) { $имя = ([string]$ал.ResolvedCommandName).ToLower() }
      $прог = ($имя -replace '\.exe$', '')
      if ($ПШ_ПРОГ.ContainsKey($прог)) {
        $хвост = (@($у.CommandElements | Select-Object -Skip 1 | ForEach-Object { $_.Extent.Text }) -join ' ').Trim()
        if ($хвост -notmatch $ПШ_ПРОГ[$прог]) { return ("$прог с «$хвост»") }
        continue
      }
      if ($имя -eq 'foreach-object') {
        foreach ($э in @($у.CommandElements | Select-Object -Skip 1)) {
          if ($э -isnot [System.Management.Automation.Language.ScriptBlockExpressionAst]) { return 'ForEach-Object не со скриптом { … }' }
        }
        continue
      }
      if ($имя -like 'get-*' -or $ПШ_МОЖНО -contains $имя) { continue }
      return ("«$имя» что-то меняет или запускает")
    }
  }
  return ''
}
function ПШ([string]$код, [bool]$да) {
  $код = $код.Trim()
  if (-not $код) { throw 'какую команду? `система повершелл Get-Process | Sort-Object CPU -Desc | Select-Object -First 10`' }
  if ($код -match '(?i)-verb\s+["'']?runas') {
    throw ('🛑 PowerShell: права администратора из Рук не получить — окно согласия Windows остаётся за другими окнами и гаснет. ' +
           'Положи готовый .cmd на рабочий стол и попроси Ильнура запустить его самому (правой кнопкой → «Запуск от имени администратора»).')
  }
  $секр = ПШ-Секреты $код
  if ($секр) { throw ('🛑 PowerShell: ' + $секр + '.') }
  $почему = ПШ-Разобрать $код
  if ($почему -and -not $да) {
    throw ('🛑 PowerShell: ' + $почему + ' — такое только после «✅ Да, жми» Ильнура. Закончи ответ строкой `✅ ДА, ЖМИ: <команда> — ' +
           'что она сделает` (под ответом будут кнопки), нажмёт «да» — повтори с `--да`. Посмотреть можно сразу: Get-…, Select, Where…')
  }
  Запись ('пш' + $(if ($почему) { ' (да)' } else { '' }) + ': ' + $код.Substring(0, [Math]::Min(300, $код.Length)))
  $ps = [PowerShell]::Create()
  try {
    $null = $ps.AddScript($код).AddCommand('Out-String').AddParameter('Width', 160)
    $ar = $ps.BeginInvoke()
    $часы = [Diagnostics.Stopwatch]::StartNew()
    while (-not $ar.AsyncWaitHandle.WaitOne(100)) {
      W-Насос
      if ($часы.Elapsed.TotalSeconds -gt 60) { $null = $ps.BeginStop($null, $null); return @{ текст = '⏳ PowerShell: команда шла дольше 60 с — остановил. Сузь её (-First, Where).' } }
    }
    $вывод = ''
    try { $вывод = (@($ps.EndInvoke($ar)) | ForEach-Object { [string]$_ }) -join '' } catch { $вывод = '⚠️ ' + $_.Exception.InnerException.Message + $_.Exception.Message }
    $ош = @($ps.Streams.Error | Select-Object -First 5 | ForEach-Object { '⚠️ ' + $_.ToString() })
  } finally { $ps.Dispose() }
  $вывод = ($вывод -replace "(\r?\n){3,}", "`n`n").Trim()
  if ($ош.Count) { $вывод = ($вывод + "`n" + ($ош -join "`n")).Trim() }
  if (-not $вывод) { $вывод = '(пусто)' }
  $заг = '💻 PowerShell' + $(if ($почему) { ' (с «да»)' } else { '' }) + ":`n"
  if ($вывод.Length -gt 6000) { return @{ текст = $заг + $вывод.Substring(0, 6000) + "`n…"; полный = $вывод.Substring(0, [Math]::Min(200000, $вывод.Length)) } }
  return @{ текст = $заг + $вывод }
}

# ───────────────────────────── «запусти»: программа из «Пуска», путь, ms-settings: ─────────────────────────────
function Пуск-Папки {
  if ($env:RUKI_PC_PUSK) { return @($env:RUKI_PC_PUSK) }
  return @((Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'), (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs'), (Join-Path $env:USERPROFILE 'Desktop'), (Join-Path $env:PUBLIC 'Desktop'))
}
function Найти-Программу([string]$имя) {
  $н = Чисто $имя
  $лучшие = @()
  foreach ($п in Пуск-Папки) {
    if (-not $п -or -not (Test-Path -LiteralPath $п)) { continue }
    foreach ($ф in Get-ChildItem -LiteralPath $п -Recurse -File -Include *.lnk, *.url, *.appref-ms -ErrorAction SilentlyContinue) {
      $б = Чисто $ф.BaseName
      $оч = if ($б -eq $н) { 4 } elseif ($б.StartsWith($н)) { 3 } elseif ($б.Contains($н)) { 2 } elseif (@($н -split ' ' | Where-Object { $_ -and -not $б.Contains($_) }).Count -eq 0) { 1 } else { 0 }
      if ($оч -and $б -notmatch 'uninstall|удален|удалить') { $лучшие += @{ оч = $оч; длина = $б.Length; путь = $ф.FullName; имя = $ф.BaseName; вид = 'ярлык' } }
    }
  }
  if (-not $Тест -and (Get-Command Get-StartApps -ErrorAction SilentlyContinue)) {
    foreach ($а in @(Get-StartApps -ErrorAction SilentlyContinue)) {
      $б = Чисто $а.Name
      $оч = if ($б -eq $н) { 4 } elseif ($б.StartsWith($н)) { 3 } elseif ($б.Contains($н)) { 2 } else { 0 }
      if ($оч) { $лучшие += @{ оч = $оч; длина = $б.Length + 1; путь = ('shell:AppsFolder\' + $а.AppID); имя = $а.Name; вид = 'приложение' } }
    }
  }
  if (-not $лучшие.Count) { return $null }
  return ($лучшие | Sort-Object @{ e = { $_.оч }; Descending = $true }, @{ e = { $_.длина } } | Select-Object -First 1)
}
function Запустить([string[]]$р, [bool]$да) {
  $что = ($р -join ' ').Trim().Trim('"')
  if ($Касса) { # только программы из kassa.json, по сохранённому пути, без параметров
    $ч = Чисто $что
    $п = @($Касса.программы) | Where-Object { $ч -and ((Чисто $_.название).Contains($ч) -or (Чисто $_.процесс) -eq $ч) } | Select-Object -First 1
    if (-not $п) { throw ('🛑 Помощник кассы запускает только: ' + (Касса-Имена) + '.') }
    if (-not $п.путь) { throw ('🧾 Не знаю, где лежит «' + $п.название + '» — пусть её откроет человек за компьютером.') }
    W-Запустить ([string]$п.путь) ''; Запись ('запуск ' + $п.название)
    return @{ текст = ('🚀 Запустил «' + $п.название + '». Окно появится за 1–10 с: `система экран`. Попросит пароль — вводит человек за компьютером.') }
  }
  if (-not $что) { throw 'что запустить? `система запусти storehouse` · `система запусти ms-settings:display` · `система запусти C:\Путь\прог.exe`' }
  if ($что -match '^https?://') {
    if ((Чисто $что) -match $БАНК -or $что -match '(?i)sberbank\.ru|tbank\.ru|alfabank\.ru|vtb\.ru|gazprombank\.ru') { throw '🛑 Банк и оплату Руки не открывают — это Ильнур делает сам.' }
    W-Запустить $что ''; return @{ текст = "🌐 Открыл в браузере по умолчанию: $что. Сайты удобнее командами браузера (``браузер пк открой …``)." }
  }
  if ($что -match '^(ms-settings|shell|ms-[a-z-]+):') { W-Запустить $что ''; return @{ текст = "⚙️ Открыл «$что». Посмотри: ``система экран``." } }
  $прог = [IO.Path]::GetFileNameWithoutExtension(($что -split '\s+')[0])
  if (-not $да -and ($прог -match $ОПАСНЫЕ_ПРОГ -or $что -match '\.(ps1|bat|cmd|vbs|js|msi|reg|hta|scr)$')) {
    throw ("🛑 «$что» может менять компьютер — запуск только с «да» Ильнура. Смотреть — ``система повершелл <команда>``.")
  }
  if ($что -match '^[a-z]:\\|^\\\\' -and (Test-Path -LiteralPath $что)) { W-Запустить $что ''; Запись "запуск $что"; return @{ текст = "🚀 Запустил $что. Окно появится за 1–5 с: ``система экран``." } }
  $н = Найти-Программу $что
  if ($н) { W-Запустить $н.путь ''; Запись ('запуск ' + $н.имя); return @{ текст = ('🚀 Запустил «' + $н.имя + '» (' + $н.вид + ' из «Пуска»). Окно появится за 1–5 с: `система экран`.') } }
  $к = Get-Command ($что -split '\s+')[0] -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($к) { W-Запустить $к.Source ''; return @{ текст = ('🚀 Запустил ' + $к.Name + '. Окно появится за 1–5 с: `система экран`.') } }
  throw ("не нашёл «$что» в «Пуске» и на рабочем столе. Можно так: ``система клавиши win`` → ``система печатай $что`` → ``система экран``.")
}

# ───────────────────────────── клавиши ─────────────────────────────
$VK = @{ ctrl = 0x11; control = 0x11; 'контрол' = 0x11; shift = 0x10; 'шифт' = 0x10; alt = 0x12; 'альт' = 0x12; win = 0x5B; 'вин' = 0x5B; 'пуск' = 0x5B;
  enter = 0x0D; 'ввод' = 0x0D; 'энтер' = 0x0D; esc = 0x1B; escape = 0x1B; tab = 0x09; 'таб' = 0x09; space = 0x20; 'пробел' = 0x20; backspace = 0x08;
  delete = 0x2E; del = 0x2E; insert = 0x2D; home = 0x24; end = 0x23; pageup = 0x21; pgup = 0x21; pagedown = 0x22; pgdn = 0x22;
  up = 0x26; 'вверх' = 0x26; down = 0x28; 'вниз' = 0x28; left = 0x25; 'влево' = 0x25; right = 0x27; 'вправо' = 0x27; printscreen = 0x2C; apps = 0x5D; menu = 0x5D }
function VK-Из([string]$клав) {
  $клав = $клав.ToLower().Trim()
  if ($VK.ContainsKey($клав)) { return [int]$VK[$клав] }
  if ($клав -match '^f([1-9]|1[0-2])$') { return 0x6F + [int]$Matches[1] }
  if ($клав -match '^[a-z0-9]$') { return [int][char]$клав.ToUpper() }
  throw "не знаю клавишу «$клав» — ctrl, shift, alt, win, enter, esc, tab, delete, f1–f12, стрелки, буква или цифра"
}

# ───────────────────────────── команды ─────────────────────────────
$СИН = @{ screen = 'экран'; windows = 'окна'; window = 'окно'; elements = 'элементы'; click = 'клик'; 'нажать' = 'нажми'; 'двойной' = 'двойной';
  'правый' = 'правый'; type = 'печатай'; 'напечатай' = 'печатай'; 'введи' = 'печатай'; keys = 'клавиши'; key = 'клавиши'; 'клавиша' = 'клавиши';
  run = 'запусти'; 'открой' = 'запусти'; ps = 'повершелл'; powershell = 'повершелл'; 'пш' = 'повершелл'; scroll = 'колесо'; 'листай' = 'колесо';
  drag = 'тащи'; 'отчет' = 'отчёт'; report = 'отчёт'; text = 'текст'; shot = 'снимок'; hover = 'мышь'; 'наведи' = 'мышь'; wait = 'жди'; ping = 'пинг'; type2 = 'впиши' }
$КОМАНДЫ = @('экран', 'снимок', 'окна', 'окно', 'элементы', 'текст', 'нажми', 'впиши', 'клик', 'двойной', 'правый', 'мышь', 'тащи', 'колесо',
  'печатай', 'клавиши', 'запусти', 'повершелл', 'жди', 'пинг', 'укажи', 'отчёт')
function Кадр($р) { # снимок после шага (агент смотрит сам, Ильнуру не уходит)
  Start-Sleep -Milliseconds 550
  $р.снимок = 'data:image/jpeg;base64,' + (Снимок-Б64); $р.кадр = $true
  return $р
}
function Снимок-Б64 {
  $б = W-Снимок 62
  if ($б.Length -gt 900000) { $б = W-Снимок 40 }
  return $б
}
function Описать-Активное {
  $о = W-Активное
  if ($Касса -and -not (Касса-Наше $о)) { return 'сейчас на экране не касса' }
  if ($null -eq $о) { return 'активного окна нет (рабочий стол)' }
  return ('активно «' + $о.заголовок + '» (' + $о.процесс + ')')
}
function Кнопки-Эл([long]$h) { return @(W-Кнопки $h | ForEach-Object { @{ имя = $_.имя; тип = 'Button'; x = $_.x; y = $_.y; w = $_.w; h = $_.h; пароль = $false; вкл = $true; знач = ''; эл = $null } }) }
function Эл-По([string]$ц) { # номер из последних `элементы` или часть надписи
  $спис = @($Сост.элементы)
  if ($ц -match '^\d+$') {
    $н = [int]$ц
    if ($н -lt 1 -or $н -gt $спис.Count) { throw "нет элемента [$ц] — сначала ``система элементы`` (номера меняются после каждого списка)" }
    return $спис[$н - 1]
  }
  if (-not $спис.Count) {
    $акт2 = [long](W-Активное).h; $Сост.элементы = @((W-Элементы $акт2).список)
    if ($Касса -and -not $Сост.элементы.Count) { $Сост.элементы = @(Кнопки-Эл $акт2) }
    $спис = @($Сост.элементы)
  }
  $ч = Чисто $ц
  $эл = $спис | Where-Object { (Чисто $_.имя) -eq $ч } | Select-Object -First 1
  if (-not $эл) { $эл = $спис | Where-Object { (Чисто $_.имя).Contains($ч) } | Select-Object -First 1 }
  if (-not $эл) { throw "не нашёл «$ц» в окне — ``система элементы`` (список) или ``система клик X Y`` по кадру" }
  return $эл
}
function Центр($эл) {
  $x = [int]($эл.x + $эл.w / 2); $y = [int]($эл.y + $эл.h / 2)
  $вне = ($x -lt $Сост.x0 -or $y -lt $Сост.y0 -or $x -ge $Сост.x0 + $Сост.w -or $y -ge $Сост.y0 + $Сост.h)
  return @($x, $y, $вне)
}
# 🖱 1.2 (19.12, Ильнур: «мышь курсор не двигался. мышь стояла на месте. Исправь»): шаги без нажатия — переключить окно, запустить
# программу, прочитать окно — тоже ведут настоящую мышь: к заголовку окна, с которым Руки сейчас работают. Не нажимает.
function К-Окну($о, [bool]$всегда) {
  if ($null -eq $о -or $о.свёрнуто -or [int]$о.w -lt 40 -or [int]$о.ht -lt 30) { return }
  $м = W-Курсор
  $внутри = ([int]$м[0] -ge $о.x -and [int]$м[0] -lt $о.x + $о.w -and [int]$м[1] -ge $о.y -and [int]$м[1] -lt $о.y + $о.ht)
  if ($внутри -and -not $всегда) { return }
  $x = [int]($о.x + $о.w / 2); $y = [int]($о.y + [Math]::Min(16, [int]($о.ht / 2)))
  $x = [Math]::Max($Сост.x0 + 3, [Math]::Min($Сост.x0 + $Сост.w - 4, $x)); $y = [Math]::Max($Сост.y0 + 3, [Math]::Min($Сост.y0 + $Сост.h - 4, $y))
  W-Мышь $x $y
}
function Нажать-Точку([int]$x, [int]$y, [string]$кнопка, [int]$раз) {
  Касса-Точка $x $y
  W-Мышь $x $y
  W-Клик $кнопка $раз
  W-Волна $x $y
}

function Команда([string[]]$к, [bool]$да, [bool]$кадр) {
  $сырое = if ($к.Count) { ([string]$к[0]).ToLower() } else { '' }
  $что = if ($СИН.ContainsKey($сырое)) { $СИН[$сырое] } else { $сырое }
  $р = @($к | Select-Object -Skip 1)
  if ($КОМАНДЫ -notcontains $что) { throw ('не знаю «' + $сырое + '» — система: ' + ($КОМАНДЫ -join ', ')) }
  if ($что -eq 'пинг') { return @{ текст = ("🖥 Программа Windows Рук $ВЕРСИЯ на связи" + $(if ($Тест) { ' (проверка)' } else { ' · ' + [Environment]::OSVersion.VersionString }) + $(if ($Касса) { "`n" + (Касса-КтоЗдесь) } else { '' })); версия = $ВЕРСИЯ } }
  Размер
  $Сост.последнее = [datetime]::Now
  Сеанс-Проверить $что
  W-Плашка $true
  $акт = W-Активное
  if ($Касса) { Касса-Проверить $что $р $акт $да; Касса-Человек $что; if (-not (Касса-Наше $акт)) { $акт = $null } }
  $размерТ = ('экран ' + $Сост.w + '×' + $Сост.h + ' → кадр ' + [int][Math]::Round($Сост.w * $Сост.масштаб) + '×' + [int][Math]::Round($Сост.h * $Сост.масштаб))
  switch ($что) {
    'экран' {
      $м = W-Курсор
      $ок = @(W-Окна).Count
      $т = ('🖥 ' + $размерТ + ' (координаты для `система клик X Y` — пиксели кадра). ' + (Описать-Активное) + '. Мышь: ' + (ВКадр $м[0] $м[1]) +
            ". Окон: $ок — ``система окна``; что нажать в активном — ``система элементы``.")
      return @{ текст = $т; снимок = ('data:image/jpeg;base64,' + (Снимок-Б64)); кадр = $true }
    }
    'снимок' {
      $имя = ($р -join ' ').Trim(); if (-not $имя) { $имя = 'экран' }
      return @{ текст = ('📸 Снимок экрана (' + $размерТ + ') — уйдёт Ильнуру.'); снимок = ('data:image/jpeg;base64,' + (Снимок-Б64)); имя = ('пк_' + $имя) }
    }
    'жди' {
      $сек = 2; if ($р.Count -and $р[0] -match '^\d+$') { $сек = [Math]::Min(30, [Math]::Max(1, [int]$р[0])) }
      $ч = [Diagnostics.Stopwatch]::StartNew(); while ($ч.Elapsed.TotalSeconds -lt $сек) { W-Насос; Start-Sleep -Milliseconds 100 }
      $о = @{ текст = "⏱ Подождал $сек с. " + (Описать-Активное) }
      if ($кадр) { return (Кадр $о) }; return $о
    }
    'окна' {
      $список = @(W-Окна)
      $Сост.окна = $список
      if (-not $список.Count) { return @{ текст = '🪟 Открытых окон нет — рабочий стол. `система запусти <программа>` или `система клавиши win`.' } }
      $строки = for ($i = 0; $i -lt $список.Count; $i++) {
        $о = $список[$i]
        ('[' + ($i + 1) + '] «' + $о.заголовок + '» — ' + $о.процесс + $(if ($о.свёрнуто) { ' (свёрнуто)' } else { '' }) + $(if ($акт -and $о.h -eq $акт.h) { ' ← активно' } else { '' }))
      }
      return @{ текст = ("🪟 Окна:`n" + ($строки -join "`n") + "`nПереключиться — ``система окно N`` (или часть названия).") }
    }
    'окно' {
      $ц = ($р -join ' ').Trim()
      if (-not $ц) { throw 'какое окно? `система окно 2` или `система окно storehouse` — список: `система окна`' }
      $список = @($Сост.окна); if (-not $список.Count -or $ц -notmatch '^\d+$') { $список = @(W-Окна); $Сост.окна = $список }
      $о = $null
      if ($ц -match '^\d+$') { if ([int]$ц -ge 1 -and [int]$ц -le $список.Count) { $о = $список[[int]$ц - 1] } }
      else { $ч = Чисто $ц; $о = $список | Where-Object { (Чисто ($_.заголовок + ' ' + $_.процесс)).Contains($ч) } | Select-Object -First 1 }
      if (-not $о) { throw "нет такого окна «$ц» — ``система окна``" }
      Окно-Проверить $о 'окно'
      Стоп-Проверить
      $вышло = W-Вперёд ([long]$о.h)
      if ($вышло) { К-Окну $о $true }
      $Сост.элементы = @()
      $т = if ($вышло) { '🪟 Активно «' + $о.заголовок + '». Что в нём нажать — `система элементы`.' } else { '⚠️ Windows не дала поднять «' + $о.заголовок + '» — нажми на него мышью: `система экран`, потом `система клик X Y`.' }
      $ответ = @{ текст = $т }
      if ($кадр) { return (Кадр $ответ) }; return $ответ
    }
    { $_ -in @('элементы', 'текст') } {
      if ($null -eq $акт) { throw 'активного окна нет — `система окна`' }
      Окно-Проверить $акт $что
      К-Окну $акт $false
      $найдено = W-Элементы ([long]$акт.h)
      $все = @($найдено.список)
      if ($Касса -and $что -eq 'элементы' -and -not $все.Count) { $все = @(Кнопки-Эл ([long]$акт.h)) }
      if ($что -eq 'текст') {
        $строки = @($все | ForEach-Object { $т = $_.имя; if ($_.знач -and $_.знач -ne $_.имя) { $т = ($т + ' ' + $_.знач).Trim() }; $т } | Where-Object { $_ })
        $всё = ($строки -join "`n")
        $заг = '📄 Текст окна «' + $акт.заголовок + '»' + $(if ($найдено.обрезано) { ' (окно большое — первые ' + $строки.Count + ' строк)' } else { '' }) + ":`n"
        if ($всё.Length -gt 6000) { return @{ текст = $заг + $всё.Substring(0, 6000) + "`n…"; полный = $всё } }
        return @{ текст = $заг + $(if ($всё) { $всё } else { '(текста нет — посмотри кадр: `система экран`)' }) }
      }
      $видимые = @($все | Where-Object { $_.тип -ne 'Text' -or $_.имя.Length -le 60 } | Select-Object -First 200)
      $Сост.элементы = $видимые
      $строки = for ($i = 0; $i -lt $видимые.Count; $i++) {
        $э = $видимые[$i]; $ц = Центр $э
        $имя = if ($э.имя.Length -gt 70) { $э.имя.Substring(0, 70) + '…' } else { $э.имя }
        ('[' + ($i + 1) + '] ' + $ТИПЫ[$э.тип] + ' «' + $имя + '»' + $(if ($э.знач -and $э.знач -ne $э.имя) { ' = ' + $(if ($э.знач.Length -gt 50) { $э.знач.Substring(0, 50) + '…' } else { $э.знач }) } else { '' }) +
         $(if ($э.пароль) { ' 🔒пароль' } else { '' }) + $(if (-not $э.вкл) { ' (неактивно)' } else { '' }) + $(if ($ц[2]) { ' (за краем экрана)' } else { ' @' + (ВКадр $ц[0] $ц[1]) }))
      }
      $хром = if ((Чисто $акт.процесс) -match '^(chrome|msedge|yandex|browser|firefox|opera)$') { "`nЭто браузер — сайты удобнее командами ``браузер пк …`` (окно «🧭 Агент»)." } else { '' }
      if (-not $видимые.Count) { return @{ текст = ('🔎 В окне «' + $акт.заголовок + '» Windows не показывает элементов (так бывает у старых программ) — смотри кадр `система экран` и жми `система клик X Y`.' + $хром) } }
      $т = ('🔎 «' + $акт.заголовок + '» (' + $акт.процесс + ')' + $(if ($найдено.обрезано) { ' — окно большое, показаны первые' } else { '' }) + ":`n" + ($строки -join "`n") +
            "`n``система нажми N`` · ``система впиши N текст [⏎]`` · @X,Y — пиксели кадра для ``система клик X Y``." + $хром)
      if ($т.Length -gt 7000) { return @{ текст = $т.Substring(0, 7000) + "`n…"; полный = $т } }
      return @{ текст = $т }
    }
    { $_ -in @('нажми') } {
      $ц = (@($р | Where-Object { $_ -notin @('--двойной', '--правый') }) -join ' ').Trim()
      if (-not $ц) { throw 'что нажать? `система нажми 3` (номер из `система элементы`) или `система нажми Сохранить`' }
      Окно-Проверить $акт $что
      $эл = Эл-По $ц
      Надпись-Проверить $эл.имя $да ('`система нажми ' + $ц + ' --да`')
      if ($Касса -and -not $да -and $эл.тип -in @('CheckBox', 'RadioButton', 'Edit', 'Spinner', 'Slider')) { throw ('🛑 «' + $эл.имя + '» — ' + $ТИПЫ[$эл.тип] + ': нажатие может изменить данные в кассе, только с «да» Ильнура (`--да`).') }
      Стоп-Проверить
      $ц2 = Центр $эл
      $кнопка = if ($р -contains '--правый') { 'right' } else { 'left' }; $раз = if ($р -contains '--двойной') { 2 } else { 1 }
      if ($ц2[2]) {
        if (-not (W-Шаблоном $эл.эл)) { throw ('«' + $эл.имя + '» за краем экрана, и нажать его без мыши нельзя — прокрути: `система колесо вниз`') }
        $т = '👆 Нажал «' + $эл.имя + '» (без мыши — он за краем экрана).'
      } else {
        Нажать-Точку $ц2[0] $ц2[1] $кнопка $раз
        $т = '👆 Нажал ' + $ТИПЫ[$эл.тип] + ' «' + $эл.имя + '» @' + (ВКадр $ц2[0] $ц2[1]) + '.'
      }
      Запись ('нажми ' + $эл.имя)
      $Сост.элементы = @()
      $о = @{ текст = $т + ' Номера элементов теперь другие — `система элементы`.' }
      if ($кадр) { return (Кадр $о) }; return $о
    }
    'впиши' {
      $ввод = $false; $сл = @($р)
      if ($сл.Count -and $сл[-1] -in @('⏎', '--ввод', '--enter')) { $ввод = $true; $сл = @($сл | Select-Object -First ($сл.Count - 1)) }
      if ($сл.Count -lt 2) { throw 'как: `система впиши <N> <текст> [⏎]` — N из `система элементы`' }
      $текст = (@($сл | Select-Object -Skip 1) -join ' ')
      Окно-Проверить $акт $что
      Консоль-Проверить $акт $да 'ввод'
      $эл = Эл-По $сл[0]
      if ($эл.пароль) { throw '🛑 Это поле пароля — пароли Руки не вписывают никогда. Пусть Ильнур введёт сам.' }
      Пароль-Проверить $акт $null
      Стоп-Проверить
      $ц2 = Центр $эл
      if ($ц2[2]) { throw ('поле «' + $эл.имя + '» за краем экрана — прокрути: `система колесо вниз`, потом `система элементы`') }
      Нажать-Точку $ц2[0] $ц2[1] 'left' 1
      Start-Sleep -Milliseconds 120
      if (-not $Тест -and (W-Фокус).пароль) { throw '🛑 Курсор оказался в поле пароля — пароли Руки не вписывают.' }
      W-Клавиши @(0x11, 0x41)                     # ctrl+a — заменить, а не дописать
      W-Печать $текст
      $зн = if ($эл.тип -in @('Edit', 'ComboBox')) { W-Значение $эл.эл $текст } else { $false }
      if ($ввод) {
        Надпись-Проверить (W-Фокус).имя $да ('`система впиши ' + $сл[0] + ' … ⏎ --да`')
        W-Клавиши @(0x0D)
      }
      Запись ('впиши [' + $эл.имя + '] ' + $текст.Length + ' зн.')
      $о = @{ текст = ('⌨️ Вписал в «' + $эл.имя + '»' + $(if ($ввод) { ' и нажал Enter' } else { '' }) + '.') }
      if ($кадр) { return (Кадр $о) }; return $о
    }
    { $_ -in @('клик', 'двойной', 'правый', 'мышь') } {
      if ($р.Count -lt 2) { throw ("как: ``система $что X Y`` — пиксели последнего кадра ``система экран``") }
      Окно-Проверить $акт $что
      $т = ВЭкран $р[0] $р[1]
      if ($что -ne 'мышь') {
        $под = W-Под $т[0] $т[1]
        Надпись-Проверить $под.имя $да ("``система $что $($р[0]) $($р[1]) --да``")
      }
      Стоп-Проверить
      if ($что -eq 'мышь') { W-Мышь $т[0] $т[1]; $о = @{ текст = ('🖱 Мышь в ' + $р[0] + ',' + $р[1] + '.') } }
      else {
        $кн = if ($что -eq 'правый') { 'right' } else { 'left' }; $раз = if ($что -eq 'двойной') { 2 } else { 1 }
        Нажать-Точку $т[0] $т[1] $кн $раз
        $под2 = if ($под.имя) { ' — «' + $под.имя + '»' } else { '' }
        $о = @{ текст = ('🖱 ' + @{ 'клик' = 'Нажал'; 'двойной' = 'Дважды нажал'; 'правый' = 'Правой кнопкой' }[$что] + ' в ' + $р[0] + ',' + $р[1] + $под2 + '.') }
        Запись ("$что " + $р[0] + ',' + $р[1] + $под2)
      }
      $Сост.элементы = @()
      if ($кадр) { return (Кадр $о) }; return $о
    }
    'тащи' {
      if ($р.Count -lt 4) { throw 'как: `система тащи X1 Y1 X2 Y2` — пиксели кадра' }
      Окно-Проверить $акт $что
      $а = ВЭкран $р[0] $р[1]; $б = ВЭкран $р[2] $р[3]
      Стоп-Проверить
      Касса-Точка $а[0] $а[1]; Касса-Точка $б[0] $б[1]
      W-Мышь $а[0] $а[1]; W-Кнопка 'left' $true; Start-Sleep -Milliseconds 120; W-Мышь $б[0] $б[1]; Start-Sleep -Milliseconds 120; W-Кнопка 'left' $false
      $о = @{ текст = ('🖱 Перетащил ' + $р[0] + ',' + $р[1] + ' → ' + $р[2] + ',' + $р[3] + '.') }
      if ($кадр) { return (Кадр $о) }; return $о
    }
    'колесо' {
      $вверх = ($р -contains 'вверх') -or ($р -contains 'up')
      $числа = @($р | Where-Object { $_ -match '^\d+$' })
      $н = 5; if ($числа.Count -eq 1 -or $числа.Count -eq 3) { $н = [Math]::Min(30, [int]$числа[0]) }
      Окно-Проверить $акт $что
      if ($Касса -and $числа.Count -lt 2) { К-Окну $акт $false; $м = W-Курсор; Касса-Точка ([int]$м[0]) ([int]$м[1]) }
      if ($числа.Count -ge 2) { $т = ВЭкран $числа[-2] $числа[-1]; Стоп-Проверить; Касса-Точка $т[0] $т[1]; W-Мышь $т[0] $т[1] } else { Стоп-Проверить }
      W-Колесо $(if ($вверх) { $н } else { -$н })
      $о = @{ текст = ('🖱 Прокрутил ' + $(if ($вверх) { 'вверх' } else { 'вниз' }) + " на $н.") }
      $Сост.элементы = @()
      if ($кадр) { return (Кадр $о) }; return $о
    }
    'печатай' {
      $ввод = $false; $сл = @($р)
      if ($сл.Count -and $сл[-1] -in @('⏎', '--ввод', '--enter')) { $ввод = $true; $сл = @($сл | Select-Object -First ($сл.Count - 1)) }
      $текст = ($сл -join ' ')
      if (-not $текст) { throw 'что напечатать? `система печатай storehouse` (в то, где сейчас курсор)' }
      Окно-Проверить $акт $что
      Консоль-Проверить $акт $да 'печать'
      Пароль-Проверить $акт (W-Фокус)
      Стоп-Проверить
      W-Печать $текст
      if ($ввод) { Надпись-Проверить (W-Фокус).имя $да '`… ⏎ --да`'; W-Клавиши @(0x0D) }
      Запись ('печатай ' + $текст.Length + ' зн.')
      $о = @{ текст = ('⌨️ Напечатал ' + $текст.Length + ' зн.' + $(if ($ввод) { ' и Enter' } else { '' }) + ' в «' + $(if ($акт) { $акт.заголовок } else { 'рабочий стол' }) + '».') }
      if ($кадр) { return (Кадр $о) }; return $о
    }
    'клавиши' {
      if (-not $р.Count) { throw 'какие? `система клавиши win` · `система клавиши ctrl+c` · `система клавиши alt+tab` · `система клавиши enter`' }
      Окно-Проверить $акт $что
      $сделано = @()
      foreach ($сочет in $р) {
        $части = @(([string]$сочет).ToLower() -split '\+' | Where-Object { $_ })
        $vks = @($части | ForEach-Object { VK-Из $_ })
        $ст = ($части -join '+')
        if ($ст -in @('win+r') -or ($vks -contains 0x5B -and $vks.Count -eq 1)) { } # открыть «Пуск» / «Выполнить» — можно
        elseif ($vks -contains 0x0D -or $vks -contains 0x20) {
          Консоль-Проверить $акт $да 'Enter'
          Надпись-Проверить (W-Фокус).имя $да "``система клавиши $ст --да``"
        } elseif ($ст -match '^(ctrl\+s|ctrl\+shift\+s|ctrl\+p|shift\+delete|shift\+del)$' -and -not $да) {
          throw ("🛑 $ст — сохраняет, печатает или удаляет насовсем: только с «да» Ильнура (``✅ ДА, ЖМИ: …``, потом ``--да``).")
        } elseif ($ст -match '^(delete|del)$' -and -not $да -and $акт -and (Чисто $акт.процесс) -eq 'explorer') {
          throw '🛑 Delete в проводнике удаляет файлы — только с «да» Ильнура.'
        } else { Консоль-Проверить $акт $да 'клавиши' }
        Стоп-Проверить
        W-Клавиши ([int[]]$vks)
        Start-Sleep -Milliseconds 150
        $сделано += $ст
      }
      $Сост.элементы = @()
      $о = @{ текст = ('⌨️ Нажал ' + ($сделано -join ', ') + '.') }
      if ($кадр) { return (Кадр $о) }; return $о
    }
    'запусти' {
      $о = Запустить $р $да
      $Сост.элементы = @()
      $было = if ($акт) { [long]$акт.h } else { 0 }
      $ч = [Diagnostics.Stopwatch]::StartNew(); $новое = $null
      while ($ч.ElapsedMilliseconds -lt $(if ($Тест) { 300 } else { 3000 })) {
        $а = W-Активное
        if ($а -and [long]$а.h -ne $было) { $новое = $а; break }
        W-Насос; Start-Sleep -Milliseconds 100
      }
      if ($новое) { К-Окну $новое $true }
      if ($кадр) { Start-Sleep -Milliseconds $(if ($новое) { 500 } else { 1500 }); return (Кадр $о) }; return $о
    }
    'укажи' {
      # 🖱 1.2: нажатие на странице в Chrome (расширение жмёт без мыши Windows) — настоящая мышь едет туда же, окно агента — вперёд.
      # `укажи <доля X> <доля Y> <заголовок вкладки…>`; доли — от размера страницы (0…1). Мышь в углу — «⛔», и расширение не жмёт.
      if ($р.Count -lt 3 -or $р[0] -notmatch '^[\d.]+$' -or $р[1] -notmatch '^[\d.]+$') { throw 'как: `укажи <доля X> <доля Y> <заголовок вкладки>`' }
      Стоп-Проверить
      $ки = [Globalization.CultureInfo]::InvariantCulture
      $дх = [Math]::Min(1.0, [Math]::Max(0.0, [double]::Parse($р[0], $ки))); $ду = [Math]::Min(1.0, [Math]::Max(0.0, [double]::Parse($р[1], $ки)))
      $заг = Чисто ((@($р | Select-Object -Skip 2) -join ' '))
      if ($заг.Length -gt 40) { $заг = $заг.Substring(0, 40) }
      $хромы = @(W-Окна | Where-Object { (Чисто $_.процесс) -match '^(chrome|msedge|yandex|browser)$' })
      $о = $хромы | Where-Object { $заг -and (Чисто $_.заголовок).Contains($заг) } | Sort-Object @{ e = { if ($акт -and $_.h -eq $акт.h) { 0 } else { 1 } } } | Select-Object -First 1
      if (-not $о) { return @{ текст = '🖱 Окно Chrome со страницей не нашёл — мышь осталась на месте.'; мимо = $true } }
      if (-not $акт -or [long]$акт.h -ne [long]$о.h) { $null = W-Вперёд ([long]$о.h) }
      $с = W-Страница $о
      if (-not $с) { $с = @(([int]$о.x + 8), ([int]$о.y + [int]([int]$о.ht * 0.12)), ([int]$о.w - 16), ([int]([int]$о.ht * 0.86))) }
      $x = [int]([int]$с[0] + $дх * [int]$с[2]); $y = [int]([int]$с[1] + $ду * [int]$с[3])
      if ($x -le $Сост.x0 + 2 -and $y -le $Сост.y0 + 2) { $x = $Сост.x0 + 3; $y = $Сост.y0 + 3 }
      W-Мышь $x $y
      return @{ текст = ('🖱 Мышь — к месту на странице @' + (ВКадр $x $y) + '.') }
    }
    'повершелл' { return (ПШ ($р -join ' ') $да) }
    'отчёт' {
      if (-not $Касса) { throw '«отчёт» — только на компьютере кассы: `браузер пк --комп касса система отчёт`' }
      $Сост.элементы = @()
      return (Касса-Отчёт $р)
    }
  }
}

# 🧾 За компьютером человек — сначала спросить его: «Можно / Не сейчас». Разрешил — работаем, пока команды идут (перерыв 5 минут —
# спросим снова). Человек не трогал мышь две минуты — не спрашиваем; свои нажатия в счёт не идут (1.9, Kto).
function Касса-Людно { # подключены по удалённому рабочему столу (калькулятор из дома) — тишина 2 минуты ещё не «никого»: ждём 15
  return ((W-Простой) -lt $(if ((W-Сеанс) -eq 3) { 900 } else { 120 }))
}
function Касса-Рано { # 29.12: «попросил не сейчас» говорили и тогда, когда кнопку никто не нажимал, — теперь это разные слова
  $до = $Сост.позжеДо.ToString('HH:mm')
  if ($Сост.позжеОтказ) { return "🙋 Человек за компьютером ответил «Не сейчас» — до $до не беспокою." }
  return "🙋 На вопрос «Можно?» на экране никто не ответил — до $до не переспрашиваю, потом спрошу снова. Это не отказ: «Не сейчас» не нажимали."
}
function Касса-Человек([string]$что) {
  if ($что -in @('пинг', 'жди', 'окна')) { return }
  $т = [datetime]::Now
  if ($Сост.позжеДо -and $т -lt $Сост.позжеДо) { throw (Касса-Рано) }
  if ($Сост.сеансДо -and $т -lt $Сост.сеансДо) { $Сост.сеансДо = $т.AddMinutes(5); return }
  if (Касса-Людно) {
    $о = W-Спросить ('Помощник кассы хочет поработать в программе «' + (Касса-Имена) + '» несколько минут: мышь будет двигаться сама.' + "`n`n" +
      'В другие программы, файлы и почту он не заходит. Остановить в любой момент — мышь в левый верхний угол экрана.')
    if ($о -ne 1) {
      $Сост.позжеОтказ = ($о -eq 0)
      $Сост.позжеДо = [datetime]::Now.AddMinutes($(if ($о -eq 0) { 15 } else { 3 }))
      Запись $(if ($о -eq 0) { 'человек: не сейчас' } else { 'человек не ответил' })
      throw (Касса-Рано)
    }
    Запись 'человек: можно'
  }
  $Сост.сеансДо = [datetime]::Now.AddMinutes(5)
}
function Касса-КтоЗдесь { # для `система пинг`: есть ли за компьютером человек и спросит ли Помощник, если начать сейчас
  $сек = W-Простой; $сн = W-Сеанс; $т = [datetime]::Now
  $давно = if ($сек -lt 60) { "$сек сек" } elseif ($сек -lt 7200) { ('' + [int][Math]::Floor($сек / 60) + ' мин') } else { 'больше ' + [int][Math]::Floor($сек / 3600) + ' ч' }
  $связьТ = if ($сн -eq 3) { 'сюда подключены по удалённому рабочему столу Windows' } elseif ($сн -eq 2) { 'удалённый рабочий стол закрыт — экрана нет' } elseif ($сн -eq 1) { 'экран заблокирован' } else { 'по удалённому рабочему столу Windows не подключены' }
  $дальше = if ($Сост.позжеДо -and $т -lt $Сост.позжеДо) { Касса-Рано } elseif ($Сост.сеансДо -and $т -lt $Сост.сеансДо) { 'Работаю: до ' + $Сост.сеансДо.ToString('HH:mm') + ' спрашивать «Можно?» не буду, каждая команда продлевает.' } elseif (Касса-Людно) { 'Начнём сейчас — сначала спрошу «Можно?» на экране.' } else { 'Начнём сейчас — спрашивать не буду, за компьютером никого.' }
  return ("🙋 Человек не трогал мышь и клавиатуру $давно (мои нажатия не в счёт); $связьТ. AnyDesk, TeamViewer и похожие не распознаю: кто работает через них, для меня — человек за столом.`n" + $дальше)
}
# 1.9: перезапуск ради новой версии — той же работе не конец. «Можно», «не сейчас» и чьё было последнее нажатие уходят новой программе
# (через окружение запуска: в файлах не остаётся). Дольше обычного не верим: «можно» — 5 минут, «не сейчас» — 15.
function Касса-Запомнить {
  $т = [datetime]::Now
  $срокТ = { param($д) if ($д -and $т -lt $д) { ([datetime]$д).ToString('s') } else { '' } }
  $env:RUKI_KASSA_PAMYAT = ((& $срокТ $Сост.сеансДо), (& $срокТ $Сост.позжеДо), $(if ($Сост.позжеОтказ) { '1' } else { '' }), $(if ($Тест) { '' } else { [RukiPc.Kto]::Save() })) -join '|'
}
function Касса-Вспомнить {
  $память = [string]$env:RUKI_KASSA_PAMYAT; $env:RUKI_KASSA_PAMYAT = $null
  if (-not $память) { return }
  try {
    $части = @($память -split '\|'); $т = [datetime]::Now
    if ($части.Count -ne 4) { return }
    if ($части[0]) { $когда = [datetime]::Parse($части[0], [Globalization.CultureInfo]::InvariantCulture); if ($когда -gt $т -and $когда -le $т.AddMinutes(5)) { $Сост.сеансДо = $когда } }
    if ($части[1]) { $когда = [datetime]::Parse($части[1], [Globalization.CultureInfo]::InvariantCulture); if ($когда -gt $т -and $когда -le $т.AddMinutes(15)) { $Сост.позжеДо = $когда; $Сост.позжеОтказ = ($части[2] -eq '1') } }
    if (-not $Тест) { [RukiPc.Kto]::Load($части[3]) }
  } catch { Запись ('память прошлого запуска: ' + $_.Exception.Message) }
}

function Обработать($з) {
  $Script:Действия.Clear()
  $к = @($з.к | ForEach-Object { [string]$_ })
  $кратко = if ($к.Count) { $к[0] + $(if ($к[0] -in @('печатай', 'впиши', 'повершелл')) { ' …' } else { ' ' + ((@($к | Select-Object -Skip 1) -join ' ') -replace '^(.{60}).+$', '$1…') }) } else { '?' }
  try {
    $р = Команда $к ([bool]$з.да) ([bool]$з.кадр)
    $р.ок = $true
    Запись ('ок: ' + $кратко)
  } catch {
    $т = ([string]$_.Exception.Message -split "`n")[0]
    $р = @{ ок = $false; текст = $т }
    Запись ('нет: ' + $кратко + ' — ' + $т.Substring(0, [Math]::Min(160, $т.Length)))
  }
  if ($Тест) { $р.журнал = @($Script:Действия) }
  return $р
}

# ───────────────────────────── 🧾 «Помощник кассы»: своя связь, без Chrome ─────────────────────────────
# Ключ (kassa.json, «токен») сервер принимает только для этого компьютера и только на «взять задание» и «сдать итог» — чаты, файлы и
# другие компьютеры с ним не открыть. Напрямую не вышло — 10 минут через Google-пересылку, как телефон и расширение.
$КАССА_ШАГОВ = 10
function Касса-Послать([string]$адрес, [string]$тело, [string]$тип, [int]$мс) {
  $с = New-Object System.Net.Http.StringContent($тело, [Text.Encoding]::UTF8, $тип)
  $з = $Script:Сеть.PostAsync($адрес, $с)
  $ч = [Diagnostics.Stopwatch]::StartNew()
  while (-not $з.Wait(100)) { Касса-Тик; if ($ч.ElapsedMilliseconds -gt $мс) { throw 'сервер не ответил' } }
  $т = $з.Result.Content.ReadAsStringAsync().Result
  if ($т -notmatch '^\s*[\[{]') { throw ('сервер ответил ' + [int]$з.Result.StatusCode) }
  $о = $т | ConvertFrom-Json
  if ($о -is [array]) { $о = $о[0] }
  if ($о.пересылка -and $о.связь -eq $false) { throw 'сервер не ответил и через Google' }
  return $о
}
function Касса-Запрос($ms, [int]$мс) {
  $ms.действие = 'руки'; $ms.касса = [string]$Касса.токен; $ms.версия = '2.7'; $ms.комп = @{ id = [string]$Касса.id; имя = [string]$Касса.имя }
  $тело = ConvertTo-Json -InputObject @{ ms = $ms } -Depth 8 -Compress
  $прямо = [string]$Касса.n + 'phone-press?v=133&pc=1&kassa=' + $ВЕРСИЯ
  $гугл = if ($Касса.g) { [string]$Касса.g + '?p=phone-press&v=133&pc=1&kassa=' + $ВЕРСИЯ } else { '' }
  if ($гугл -and $Сост.гуглДо -and [datetime]::Now -lt $Сост.гуглДо) {
    try { return (Касса-Послать $гугл $тело 'text/plain' ($мс + 20000)) } catch { $Сост.гуглДо = $null }
  }
  try { return (Касса-Послать $прямо $тело 'application/json' $мс) }
  catch { if (-not $гугл) { throw }; $Сост.гуглДо = [datetime]::Now.AddMinutes(10); return (Касса-Послать $гугл $тело 'text/plain' ($мс + 20000)) }
}
function Касса-Задание($з) { # цепочка «… --затем …»; каждый шаг — `система …`
  $шаги = New-Object System.Collections.Generic.List[object]; $тек = @()
  foreach ($а in @($з.к)) { if ([string]$а -in @('--затем', '--потом', '--then')) { $шаги.Add($тек); $тек = @() } else { $тек += [string]$а } }
  $шаги.Add($тек); $ш = @($шаги | Where-Object { @($_).Count })
  if (-not $ш.Count -or $ш.Count -gt $КАССА_ШАГОВ) { return @{ ок = $false; текст = "⛓ От одного до $КАССА_ШАГОВ шагов за раз." } }
  $сделано = @(); $о = $null
  for ($i = 0; $i -lt $ш.Count; $i++) {
    $к = @($ш[$i])
    if ($к[0] -in @('смотри', 'снимок') -and $к.Count -eq 1) { $к = @('система', $(if ($к[0] -eq 'снимок') { 'снимок' } else { 'экран' })) }
    if ($к[0] -notin @('система', 'windows')) { return @{ ок = $false; текст = ('🧾 Это компьютер кассы: здесь нет ни сайтов, ни файлов, ни других программ — только `система …` в «' + (Касса-Имена) + '».' + $(if ($сделано.Count) { ' Сделано: ' + ($сделано -join ' · ') } else { '' })) } }
    $к = @($к | Select-Object -Skip 1); if (-not $к.Count) { $к = @('экран') }
    $посл = ($i -eq $ш.Count - 1)
    $о = Обработать @{ к = $к; да = [bool]$з.да; кадр = [bool]($з.кадр -and $посл) }
    if (-not $о.ок) {
      if ($ш.Count -gt 1) { $о.текст = '⛓ Шаг ' + ($i + 1) + ' из ' + $ш.Count + ' («' + $к[0] + '») не вышел: ' + $о.текст + $(if ($сделано.Count) { "`nСделано: " + ($сделано -join ' · ') } else { '' }) }
      return $о
    }
    $сделано += ('' + ($i + 1) + ') ' + $к[0] + ' ✓')
  }
  if ($ш.Count -gt 1) { $о.текст = '⛓ ' + ($сделано -join ' · ') + "`n" + $о.текст }
  return $о
}
function Касса-Тик { # пока ждём сервер: значок у часов, плашка гаснет через минуту тишины
  if ($Тест) { return }
  W-Насос
  if (([datetime]::Now - $Сост.последнее).TotalSeconds -gt 60) { W-Плашка $false }
  $н = [RukiPc.W]::TrayClick; [RukiPc.W]::TrayClick = 0
  if ($н -eq 1) {
    $Сост.паузаДо = if ($Сост.паузаДо -and [datetime]::Now -lt $Сост.паузаДо) { $null } else { [datetime]::Now.AddHours(1) }
    Запись $(if ($Сост.паузаДо) { 'пауза на час' } else { 'пауза снята' }); Касса-Значок
  } elseif ($н -eq 2) { try { Start-Process notepad.exe -ArgumentList ('"' + $ЖурналФ + '"') } catch { } }
  elseif ($н -eq 3) { Запись 'выход — человек закрыл программу'; $Сост.выход = $true; throw 'выход' }
}
function Касса-Значок { if (-not $Тест) { [RukiPc.W]::Tray($(if ($Сост.паузаДо -and [datetime]::Now -lt $Сост.паузаДо) { 'Помощник кассы — пауза до ' + $Сост.паузаДо.ToString('HH:mm') } else { 'Помощник кассы — работает только в кассе' }), [bool]($Сост.паузаДо -and [datetime]::Now -lt $Сост.паузаДо)) } }
function Касса-Обновить { # раз в час: программа на странице другая — подменить себя и перезапуститься
  $б = (New-Object Net.WebClient).DownloadData([string]$Касса.страница + 'ruki-pc.ps1?t=' + [DateTime]::UtcNow.Ticks)
  $т = [Text.Encoding]::UTF8.GetString($б)
  if ($б.Length -lt 60000 -or $б[0] -ne 0xEF -or $т -notmatch 'Помощник кассы' -or $т -notmatch 'function Касса-Цикл') { return $false }
  $я = Join-Path $Папка 'ruki-pc.ps1'
  if ([Convert]::ToBase64String([IO.File]::ReadAllBytes($я)) -eq [Convert]::ToBase64String($б)) { return $false }
  [IO.File]::WriteAllBytes($я, $б); Запись 'обновился со страницы — перезапускаюсь'
  return $true
}
function Касса-Тихо([datetime]$срок) { # посреди работы не обновляемся (29.12 в 19:54 так потеряли «можно»): 5 минут без команд, но ждём не дольше часа
  return (([datetime]::Now - $Сост.последнее).TotalMinutes -ge 5 -or [datetime]::Now -gt $срок.AddHours(1))
}
function Касса-Цикл {
  $один = New-Object Threading.Mutex($false, 'Local\PomoshchnikKassy')
  if (-not $Тест -and -not $один.WaitOne(0)) { return }              # уже запущен
  try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
  Add-Type -AssemblyName System.Net.Http
  $Script:Сеть = New-Object System.Net.Http.HttpClient; $Script:Сеть.Timeout = [TimeSpan]::FromSeconds(90)
  Запись ("старт $ВЕРСИЯ · работает только в: " + (Касса-Имена)); Касса-Вспомнить; Касса-Значок
  $обновлять = [datetime]::Now.AddMinutes(10); $срыв = 0; $круг = 0; $заново = $false
  # проверка: «обновляться пора, последняя команда была N минут назад»
  if ($Тест -and $env:RUKI_KASSA_OBNOVIT) { $обновлять = [datetime]::Now.AddSeconds(-1); $Сост.последнее = [datetime]::Now.AddMinutes(-[int]$env:RUKI_KASSA_OBNOVIT) }
  try {
    while ($true) {
      if ($env:RUKI_KASSA_KRUGOV -and $круг -ge [int]$env:RUKI_KASSA_KRUGOV) { break }
      $круг++
      if ($Сост.паузаДо -and [datetime]::Now -lt $Сост.паузаДо) { Касса-Тик; Start-Sleep -Milliseconds 200; $круг--; continue }
      if ([datetime]::Now -gt $обновлять -and (Касса-Тихо $обновлять)) { $обновлять = [datetime]::Now.AddHours(1); try { if (Касса-Обновить) { $заново = $true; break } } catch { Запись ('обновление: ' + $_.Exception.Message) } }
      try {
        $о = Касса-Запрос @{ оп = 'взять'; ждать = 20 } 28000
        $срыв = 0
        if (-not $о.ок) { Запись ('сервер: ' + $о.ошибка); Касса-Ждать $(if ([string]$о.ошибка -match 'не подключ') { 600 } else { 30 }); continue }
        if (-not $о.задание) { continue }
        $и = Касса-Задание $о.задание
        $сн = [string]$и.снимок; $и.Remove('снимок')
        $null = Касса-Запрос @{ оп = 'сдать'; id = $о.задание.id; итог = $и; b64 = $сн } 60000
      } catch {
        if ($Сост.выход) { break }
        $срыв++; if ($срыв -in 1, 10, 100) { Запись ('связь: ' + ([string]$_.Exception.Message -split "`n")[0]) }
        Касса-Ждать ([Math]::Min(60, 3 * $срыв))
      }
    }
  } finally {
    if (-not $Тест) { W-Плашка $false; [RukiPc.W]::TrayHide() }
    try { $один.ReleaseMutex() } catch { }; $один.Dispose()
  }
  if ($заново) { Касса-Запомнить; if ($Тест) { Запись ('перезапуск · ' + $env:RUKI_KASSA_PAMYAT); return }; Start-Process wscript.exe -ArgumentList ('"' + (Join-Path $Папка 'pomoshchnik.vbs') + '"') }
}
function Касса-Ждать([int]$сек) { if ($Тест) { return }; $ч = [Diagnostics.Stopwatch]::StartNew(); while ($ч.Elapsed.TotalSeconds -lt $сек) { Касса-Тик; Start-Sleep -Milliseconds 200 } }
if ($Аргументы -contains 'kassa') {
  if (-not $Касса -or -not $Касса.токен) { Запись 'нет kassa.json — сначала kassa-ustanovka.ps1'; exit 1 }
  Касса-Цикл
  exit 0
}

# ───────────────────────────── native messaging: 4 байта длины + JSON UTF-8 ─────────────────────────────
$Вход = [Console]::OpenStandardInput()
$Выход = [Console]::OpenStandardOutput()
function Читать([int]$n) {
  $б = New-Object byte[] $n
  $есть = 0
  while ($есть -lt $n) {
    $ar = $Вход.BeginRead($б, $есть, $n - $есть, $null, $null)
    while (-not $ar.AsyncWaitHandle.WaitOne(100)) {
      W-Насос
      $тихо = ([datetime]::Now - $Сост.последнее).TotalSeconds
      if ($тихо -gt 60) { W-Плашка $false }
      if ($тихо -gt 900) { return $null }       # расширение молчит 15 минут — закрываемся (Chrome запустит снова)
    }
    $r = $Вход.EndRead($ar)
    if ($r -le 0) { return $null }
    $есть += $r
  }
  return ,$б
}
function Ответить($о) {
  $json = ConvertTo-Json -InputObject $о -Depth 6 -Compress
  $б = [Text.Encoding]::UTF8.GetBytes($json)
  $Выход.Write([BitConverter]::GetBytes([int]$б.Length), 0, 4)
  $Выход.Write($б, 0, $б.Length)
  $Выход.Flush()
}

$null = & {
  Запись ("старт $ВЕРСИЯ " + ($Аргументы -join ' '))
  while ($true) {
    $д = Читать 4
    if ($null -eq $д) { break }
    $n = [BitConverter]::ToInt32($д, 0)
    if ($n -le 0 -or $n -gt 8MB) { break }
    $т = Читать $n
    if ($null -eq $т) { break }
    $з = $null
    try { $з = [Text.Encoding]::UTF8.GetString($т) | ConvertFrom-Json } catch { Ответить @{ ок = $false; текст = 'не JSON' }; continue }
    $ответ = Обработать $з
    $ответ.id = $з.id
    Ответить $ответ
  }
  W-Плашка $false
  Запись 'конец'
}
