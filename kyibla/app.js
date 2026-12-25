// 🕌 Кыйбла: экран. Расчёт — namaz.js (без сети), пояс по координатам — tz.js, склонение компаса — magnit.js, карта — maplibre-gl.js.
'use strict';
const $ = (i) => document.getElementById(i), Н = window.Намаз, МСК = 'Europe/Moscow', МИН = 60000;
const э = (s) => String(s == null ? '' : s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const КЛЮЧ = 'kyibla1';
const НАЧАЛО = { н: { метод: 'авто', кратность: 2, утро: 90, тахаджуд: [30, 25, 20], высота: false, хиджра: 0, тема: 'авто', поправки: {} },
  места: [{ имя: 'Казань', lat: 55.7903, lon: 49.1125 }, { имя: 'Сая', lat: 56.054, lon: 49.178 }, { имя: 'Кобулети', lat: 41.8214, lon: 41.7792 }],
  где: { вид: 'место', имя: 'Казань', lat: 55.7903, lon: 49.1125 }, карта: 'kaaba' };
let С = JSON.parse(JSON.stringify(НАЧАЛО));
try { const x = JSON.parse(localStorage.getItem(КЛЮЧ) || 'null'); if (x) С = { ...С, ...x, н: { ...С.н, ...(x.н || {}) } }; } catch (e) { /* первый запуск */ }
const сохранить = () => { try { localStorage.setItem(КЛЮЧ, JSON.stringify(С)); } catch (e) { /* память закрыта — работаем без неё */ } };
const теперь = () => Date.now();

let тостТ = 0;
function тост(s) { const т = $('tost'); т.textContent = s; т.classList.add('on'); clearTimeout(тостТ); тостТ = setTimeout(() => т.classList.remove('on'), 2600); }

// ---------- место
const поясМеста = (м) => { try { return window.tzlookup(м.lat, м.lon) || МСК; } catch (e) { return МСК; } };
function рядом(lat, lon) {
  let л = null;
  for (const г of window.ГОРОДА) { const км = Н.километры({ lat, lon }, г); if (!л || км < л.км) л = { ...г, км }; }
  return л;
}
const имяРядом = (lat, lon) => { const г = рядом(lat, lon); return г && г.км < 6 ? г.имя : г && г.км < 60 ? 'Рядом: ' + г.имя : lat.toFixed(2) + ', ' + lon.toFixed(2); };
function поставитьМесто(м, тихо) {
  С.где = { ...м, пояс: м.пояс || поясМеста(м) };
  сохранить(); посчитать(); карта.место(!тихо);
}

let слежу = null, имяОт = null;
function gpsВкл(сразуСказать) {
  if (!navigator.geolocation) return тост('Этот телефон не отдаёт место — выберите город');
  С.где = { ...С.где, вид: 'gps' }; сохранить();
  if (слежу != null) navigator.geolocation.clearWatch(слежу);
  слежу = navigator.geolocation.watchPosition((п) => {
    const к = п.coords, было = С.где, lat = к.latitude, lon = к.longitude;
    if (С.где.вид !== 'gps') return;
    const первый = !было.gpsВ, сдвиг = Н.километры({ lat, lon }, было) * 1000;
    if (!первый && сдвиг < 25) return;
    const далеко = !имяОт || Н.километры({ lat, lon }, имяОт) > 2;
    поставитьМесто({ вид: 'gps', gpsВ: теперь(), lat, lon, точность: Math.round(к.accuracy || 0), alt: к.altitude == null ? null : Math.round(к.altitude),
      имя: далеко ? имяРядом(lat, lon) : было.имя }, сдвиг < 3000 && !первый);
    if (далеко) узнатьИмя(lat, lon);
    if (сразуСказать) { сразуСказать = false; тост('Место определено'); }
  }, (e) => {
    if (e.code === 1) { gpsВыкл(); тост('Доступ к месту закрыт. Разрешите его в настройках сайта или выберите город'); } else тост('GPS пока не поймал место — показываю прежнее');
    рисовать();
  }, { enableHighAccuracy: true, maximumAge: 15000, timeout: 30000 });
}
function gpsВыкл() { if (слежу != null) navigator.geolocation.clearWatch(слежу); слежу = null; if (С.где.вид === 'gps') С.где.вид = 'место'; delete С.где.gpsВ; сохранить(); }

const сеть = async (адрес, мс) => { const c = new AbortController(), т = setTimeout(() => c.abort(), мс || 7000); try { const о = await fetch(адрес, { signal: c.signal }); if (!о.ok) throw new Error(о.status); return await о.json(); } finally { clearTimeout(т); } };
async function узнатьИмя(lat, lon) {
  имяОт = { lat, lon };
  try {
    const о = await сеть('https://nominatim.openstreetmap.org/reverse?format=jsonv2&zoom=13&accept-language=ru&lat=' + lat + '&lon=' + lon);
    const а = о.address || {}, имя = а.village || а.hamlet || а.town || а.city || а.municipality || а.suburb || о.name;
    if (имя && Н.километры({ lat, lon }, С.где) < 3) { С.где.имя = имя; сохранить(); рисовать(); }
  } catch (e) { имяОт = null; }        // нет связи — остаётся «Рядом: …», попробуем при следующем сдвиге
}
async function искать(q) {
  const н = q.trim().toLowerCase().replace(/ё/g, 'е');
  const свои = window.ГОРОДА.filter((г) => г.имя.toLowerCase().replace(/ё/g, 'е').startsWith(н)).slice(0, 4).map((г) => ({ ...г, где: 'есть без интернета' }));
  const разобрать = (сп) => { const out = []; for (const x of сп) if (![...свои, ...out].some((y) => Н.километры(x, y) < 4 && x.имя === y.имя)) out.push(x); return out; };
  try {
    const о = await сеть('https://nominatim.openstreetmap.org/search?format=jsonv2&limit=7&accept-language=ru&q=' + encodeURIComponent(q));
    return [...свои, ...разобрать(о.map((x) => ({ имя: x.name || x.display_name.split(',')[0], lat: +x.lat, lon: +x.lon, где: x.display_name.split(', ').slice(1).filter((ч) => !/^\d+$/.test(ч)).slice(0, 3).join(', ') })))];
  } catch (e) { /* второй справочник */ }
  try {
    const о = await сеть('https://photon.komoot.io/api/?limit=7&q=' + encodeURIComponent(q));
    return [...свои, ...разобрать(о.features.map((f) => ({ имя: f.properties.name, lat: f.geometry.coordinates[1], lon: f.geometry.coordinates[0], где: [f.properties.county, f.properties.state, f.properties.country].filter(Boolean).join(', ') })))];
  } catch (e) { if (!свои.length) throw new Error('нет связи'); return свои; }
}

// ---------- время
const ИМЕНА = { моё: ['Иртәнге', 'утренний, мой', 'утреннего'], зухр: ['Зухр', 'Өйлә', 'Зухра'], аср: ['Аср', 'Икенде', 'Асра'], магриб: ['Магриб', 'Ахшам', 'Магриба'], иша: ['Иша', 'Ястү', 'Иши'] };
const ХИДЖРА = ['мухаррама', 'сафара', 'раби аль-авваля', 'раби ас-сани', 'джумада аль-уля', 'джумада ас-сани', 'раджаба', 'шаабана', 'рамадана', 'шавваля', 'зуль-каада', 'зуль-хиджжа'];
let дни = [], деньВид = 0, деньСам = true, пояс = МСК, dayKey = '';
const форматы = {};
const ч = (t, п) => (t == null ? '—' : (форматы[п] = форматы[п] || new Intl.DateTimeFormat('ru-RU', { timeZone: п, hour: '2-digit', minute: '2-digit', hourCycle: 'h23' })).format(new Date(t)));
const другойПояс = () => Н.смещение(пояс, теперь()) !== 180;

function посчитать() {
  const г = С.где, t = теперь(); пояс = г.пояс || поясМеста(г);
  const н = { ...С.н, высотаМ: С.н.высота && г.alt > 0 ? г.alt : 0 };
  дни = [-1, 0, 1, 2].map((k) => Н.день(Н.датаМеста(t, пояс, k), г.lat, г.lon, пояс, н));
  const ключ = Н.датаМеста(t, пояс) + пояс; if (ключ !== dayKey) деньСам = true; dayKey = ключ; рисовать();
}
const день = (k) => дни[k + 1];

function хиджра(д0) {
  try {
    const п = {}; for (const x of new Intl.DateTimeFormat('en-u-ca-islamic-umalqura', { timeZone: 'UTC', day: 'numeric', month: 'numeric', year: 'numeric' }).formatToParts(new Date(д0 + (С.н.хиджра || 0) * 864e5))) п[x.type] = parseInt(x.value, 10);
    return п.month >= 1 && п.month <= 12 ? п.day + ' ' + ХИДЖРА[п.month - 1] + ' ' + п.year : '';
  } catch (e) { return ''; }
}

function рисовать() {
  if (!дни.length) return;
  const t = теперь(), г = С.где, два = другойПояс(), с = Н.сейчас(t, дни);
  if (деньСам) деньВид = день(0).иша != null && t >= день(0).иша ? 1 : 0;      // после Иши сегодняшнее прошло — сразу завтрашняя таблица
  const д = день(деньВид);
  $('mestoIm').textContent = г.имя || 'Место';
  $('chasy').innerHTML = два
    ? '<div><span>Москва, GMT+3</span><b>' + ч(t, МСК) + '</b></div><div class="tut"><span>Здесь, ' + Н.поясТекст(Н.смещение(пояс, t)) + '</span><b>' + ч(t, пояс) + '</b></div>'
    : '<div class="tut"><span>Сейчас по Москве, GMT+3</span><b>' + ч(t, МСК) + '</b></div>';
  const сл = с.след, ид = с.идёт;
  if (ид && ид.к === 'моё') {
    $('gPodpis').innerHTML = 'Идёт <b>утренний</b>, до восхода'; $('gKogda').innerHTML = 'Восход в <b>' + ч(ид.конец, пояс) + '</b>' + (два ? ', по Москве ' + ч(ид.конец, МСК) : '');
  } else if (сл) {
    $('gPodpis').innerHTML = (ид ? 'Идёт <b>' + ИМЕНА[ид.к][0] + '</b>, до ' : 'До ') + ИМЕНА[сл.к][2];
    $('gKogda').innerHTML = ИМЕНА[сл.к][0] + ' в <b>' + ч(сл.t, пояс) + '</b>' + (два ? ', по Москве ' + ч(сл.t, МСК) : '');
  }
  отсчёт();
  document.querySelectorAll('#segDen button').forEach((b) => b.classList.toggle('on', +b.dataset.d === деньВид));
  $('data').innerHTML = э(new Intl.DateTimeFormat('ru-RU', { timeZone: 'UTC', weekday: 'short', day: 'numeric', month: 'long' }).format(new Date(д.д0))) + '<br>' + э(хиджра(д.д0));
  const в = (x) => (два ? '<u>' + ч(x, МСК) + '</u>' : '') + ч(x, пояс);
  const р = (к, имя, под, x, кл) => '<div class="r ' + (кл || '') + (ид && ид.к === к && ид.t === x ? ' idet' : сл && сл.к === к && сл.t === x ? ' sled' : x != null && x < t ? ' byl' : '') + '" data-k="' + к + '"><div class="n"><b>' + имя + '</b><i>' + под + '</i></div><div class="v">' + в(x) + '</div></div>';
  $('tab').className = 'tab' + (два ? ' dva' : '');
  $('tab').innerHTML = (два ? '<div class="r shapka"><div class="n">Намаз</div><div class="v"><u>по Москве</u>здесь</div></div>' : '')
    + (д.тахаджуд.length ? '<div class="r melk tah' + (д.тахаджуд[д.тахаджуд.length - 1] < t ? ' byl' : '') + '" data-k="тахаджуд"><div class="n"><b>Тахаджуд</b><i>за ' + (С.н.тахаджуд || []).join(', ') + ' мин до моего утреннего</i></div><div class="v">' + д.тахаджуд.map((x) => '<span>' + (два ? '<u>' + ч(x, МСК) + '</u>' : '') + ч(x, пояс) + '</span>').join('') + '</div></div>' : '')
    + р('фаджр', 'Фаджр', 'таблица ' + э(д.метод.имя) + (д.лето.фаджр ? ', летнее правило' : ''), д.фаджр, 'melk')
    + р('моё', 'Иртәнге', 'мой утренний, за ' + С.н.утро + ' мин до восхода', д.моё)
    + р('восход', 'Восход', 'конец утреннего', д.восход, 'melk')
    + р('зенит', 'Зенит', 'Зәвәл, солнце в высшей точке', д.зенит, 'melk')
    + р('зухр', 'Зухр', 'Өйлә, обеденный', д.зухр) + р('аср', 'Аср', 'Икенде, ' + (С.н.кратность === 1 ? 'одна тень' : 'по Ханафи'), д.аср)
    + р('магриб', 'Магриб', 'Ахшам, закат', д.магриб) + р('иша', 'Иша', 'Ястү, ночной' + (д.лето.иша ? ', летнее правило' : ''), д.иша);
  $('pod').textContent = 'Метод: ' + д.метод.имя + '. Считает телефон, интернет не нужен.' + (г.вид === 'gps' && г.точность ? ' GPS ±' + г.точность + ' м.' : '');
  дуга(д, t); тема(t);
}
function отсчёт() {
  const с = Н.сейчас(теперь(), дни); if (с.до == null) return;
  const сек = Math.max(0, Math.round((с.до - теперь()) / 1000)), ча = Math.floor(сек / 3600), м = Math.floor(сек / 60) % 60, с2 = String(сек % 60).padStart(2, '0');
  $('gOtschet').innerHTML = (ча ? ча + ':' + String(м).padStart(2, '0') : м) + '<small>' + (ча ? с2 : ':' + с2) + '</small>';
}

// Дуга дня: настоящая высота солнца над горизонтом этого места по часам суток.
function дуга(д, t) {
  const сд = Н.смещение(пояс, д.зенит) * МИН, н0 = д.д0 - сд, г = С.где, X = (x) => (x - н0) / 864e5 * 360, Y = (h) => 72 - h * 0.98, точки = [];
  for (let k = 0; k <= 96; k++) { const x = н0 + k * 9e5; точки.push([X(x), Y(Н.солнцеВысоко(x, г.lat, г.lon))]); }
  const п = (сп) => сп.map((a, i) => (i ? 'L' : 'M') + a[0].toFixed(1) + ' ' + a[1].toFixed(1)).join('');
  const в = X(д.восход), з = X(д.магриб), свет = [[в, 72], ...точки.filter((a) => a[0] > в && a[0] < з && a[1] < 72), [з, 72]];
  const с = Н.сейчас(t, дни);
  let h = '<path class="noch" d="' + п(точки) + '"/><path class="zal" d="' + п(свет) + 'Z"/><path class="svet" d="' + п(свет) + '"/><path class="gor" d="M0 72H360"/>';
  for (const к of ['моё', 'зухр', 'аср', 'магриб', 'иша']) if (д[к] != null) h += '<circle class="tk' + (с.идёт && с.идёт.к === к && с.идёт.t === д[к] ? ' on' : '') + '" r="4.500" cx="' + X(д[к]).toFixed(1) + '" cy="' + Y(Н.солнцеВысоко(д[к], г.lat, г.lon)).toFixed(1) + '"/>';
  if (t >= н0 && t < н0 + 864e5) { const a = Н.солнцеВысоко(t, г.lat, г.lon); h += '<circle class="' + (a > -0.8 ? 'sol' : 'lun') + '" r="9" cx="' + X(t).toFixed(1) + '" cy="' + Y(a).toFixed(1) + '"/>'; }
  const низ = Math.max(...точки.map((a) => a[1]));
  for (const x of [6, 12, 18]) h += '<text x="' + x * 15 + '" y="' + (низ + 12).toFixed(1) + '">' + x + ':00</text>';
  const верх = Math.min(...точки.map((a) => a[1]), 40);
  $('duga').setAttribute('viewBox', '0 ' + Math.floor(верх - 14) + ' 360 ' + Math.ceil(низ - верх + 30)); $('duga').innerHTML = h;
}
let темаСейчас = '';
function тема(t) {
  const в = С.н.тема, д = в === 'день' || (в !== 'ночь' && день(0) && t >= день(0).восход && t < день(0).магриб), и = д ? 'den' : 'noch';
  if (и === темаСейчас) return; темаСейчас = и;
  document.documentElement.dataset.tema = и; document.querySelector('meta[name=theme-color]').content = д ? '#f4eee1' : '#0c1729'; карта.тема();
}

// ---------- компас
const компас = (() => {
  let курс = null, x = 0, y = 0, точный = false, ios = null, вид = 'нет', сырые = [], вкл = false, последнее = 0;
  function изУглов(α, β, γ) {
    const р = Math.PI / 180, a = α * р, b = β * р, g = γ * р;
    // телефон лежит — куда смотрит его верх; стоит (наклон больше 60°) — куда смотрит задняя камера
    const в = Math.abs(β) > 60 && Math.abs(β) < 120
      ? [-(Math.cos(a) * Math.sin(g) + Math.sin(a) * Math.sin(b) * Math.cos(g)), -(Math.sin(a) * Math.sin(g) - Math.cos(a) * Math.sin(b) * Math.cos(g))]
      : [-Math.cos(b) * Math.sin(a), Math.cos(b) * Math.cos(a)];
    return (Math.atan2(в[0], в[1]) / р + 360) % 360;
  }
  function событие(e) {
    let к = null;
    if (typeof e.webkitCompassHeading === 'number') { к = e.webkitCompassHeading; точный = true; ios = e.webkitCompassAccuracy; } else if (e.alpha != null) {
      const абс = e.type === 'deviceorientationabsolute' || e.absolute === true;
      if (!абс && точный) return;          // точные данные уже идут — неточные не слушаем вовсе (из-за них надпись мигала зелёным и красным)
      if (абс) точный = true; к = изУглов(e.alpha, e.beta || 0, e.gamma || 0);
    }
    if (к == null) return;
    к = (к + ((screen.orientation || {}).angle || 0) + window.Магнит.склонение(С.где.lat, С.где.lon, теперь()) + 360) % 360;
    вид = 'есть'; последнее = теперь(); const р = к * Math.PI / 180, д = курс == null ? 1 : 0.18; x += (Math.sin(р) - x) * д; y += (Math.cos(р) - y) * д;
    курс = (Math.atan2(x, y) / Math.PI * 180 + 360) % 360; сырые.push(к); if (сырые.length > 30) сырые.shift();
  }
  const дрожь = () => { const n = сырые.length || 1, s = сырые.reduce((a, к) => [a[0] + Math.sin(к * Math.PI / 180), a[1] + Math.cos(к * Math.PI / 180)], [0, 0]), R = Math.hypot(...s) / n; return R >= 1 ? 0 : Math.sqrt(-2 * Math.log(Math.max(R, 1e-6))) * 57.3; };
  async function включить() {
    if (вкл) return true;
    const D = window.DeviceOrientationEvent; if (!D) { вид = 'не бывает'; return false; }
    let отказ = 'не бывает';
    if (typeof D.requestPermission === 'function') { try { if (await D.requestPermission() !== 'granted') отказ = 'запрещён'; } catch (e) { вид = 'нажать'; return false; } }
    // слушаем и после отказа: часть браузеров отвечает «нельзя», а датчик отдаёт. Не пришло ничего за 2,5 с — говорим причину
    вкл = true; вид = 'жду'; addEventListener('deviceorientationabsolute', событие); addEventListener('deviceorientation', событие);
    setTimeout(() => { if (вид === 'жду') { вид = отказ; карта.подпись(); } }, 2500);
    return true;
  }
  function выключить() { if (!вкл) return; вкл = false; removeEventListener('deviceorientationabsolute', событие); removeEventListener('deviceorientation', событие); курс = null; сырые = []; точный = false; }
  function качество() {
    if (!точный) return ['плохо', 'Компас неточный. Покрутите телефон восьмёркой'];
    if (ios != null && ios >= 0) return ios > 20 ? ['плохо', 'Компас ошибается до ' + Math.round(ios) + '°. Покрутите телефон восьмёркой'] : ['хорошо', 'Точность компаса ±' + Math.round(ios) + '°'];
    return дрожь() > 9 && сырые.length > 20 ? ['плохо', 'Стрелка гуляет: рядом металл или телефон качается'] : ['хорошо', 'В машине и у металла компас врёт. Сверьте с улицей на карте'];
  }
  return { включить, выключить, качество, изУглов, get курс() { return курс; }, get вид() { return вид; }, get вкл() { return вкл; } };
})();

// ---------- карта
const СТИЛИ = { den: 'https://basemaps.cartocdn.com/gl/voyager-gl-style/style.json', noch: 'https://basemaps.cartocdn.com/gl/dark-matter-gl-style/style.json' };
const РАСТР = [{ и: 'Carto', u: (т) => ['a', 'b', 'c'].map((x) => 'https://' + x + '.basemaps.cartocdn.com/rastertiles/' + (т === 'den' ? 'voyager' : 'dark_all') + '/{z}/{x}/{y}@2x.png'), а: '© OpenStreetMap, © CARTO' },
  { и: 'OSM', u: () => ['https://tile.openstreetmap.org/{z}/{x}/{y}.png'], а: '© OpenStreetMap' }];
const ВЕТРА = ['севере', 'северо-востоке', 'востоке', 'юго-востоке', 'юге', 'юго-западе', 'западе', 'северо-западе'];
function кольцо() {
  let h = '<circle class="kr" cx="132" cy="132" r="112"/>';
  for (let a = 0; a < 360; a += 10) if (a % 90) h += '<path class="dl" transform="rotate(' + a + ' 132 132)" d="M132 20v' + (a % 30 ? 6 : 11) + '"/>';
  h += '<path class="st" d="M132 6l8 15h-16z"/><text x="132" y="35">С</text><text x="231" y="132">В</text><text x="132" y="231">Ю</text><text x="33" y="132">З</text>';
  h += '<g data-luch><path class="luch0" d="M132 118V40"/><path class="luch" d="M132 118V40"/><g transform="translate(132 20)"><rect class="kub" x="-14" y="-14" width="28" height="28" rx="4"/><path class="kub2" d="M-14 -6h28v5h-28z"/></g></g><circle class="ya" cx="132" cy="132" r="9"/>';
  return '<svg class="kolco" viewBox="0 0 264 264">' + h + '</svg>';
}
const карта = (() => {
  let м = null, маркер = null, нос = null, готова = false, слежение = true, поворот = 0, степень = 0, плиток = 0, ошибок = 0, попытка = 0, грузим = false, палец = false, совпало = false, стоп = 0;
  const q = () => Н.кибла(С.где.lat, С.где.lon);
  const видна = () => document.body.dataset.vid === 'kibla' || matchMedia('(min-width:900px)').matches;
  const скрипт = (src) => new Promise((ok, no) => { if (window.maplibregl) return ok(); const s = document.createElement('script'); s.src = src; s.onload = ok; s.onerror = no; document.head.append(s); });

  function стрелки() {
    document.querySelectorAll('[data-luch]').forEach((g) => g.setAttribute('transform', 'rotate(' + q().toFixed(1) + ' 132 132)'));
    document.querySelectorAll('.kolco text').forEach((b) => b.setAttribute('transform', 'rotate(' + поворот.toFixed(1) + ' ' + b.getAttribute('x') + ' ' + b.getAttribute('y') + ')'));   // буквы сторон — всегда прямо
    const б = $('bezkarty').querySelector('.kolco'); if (б) б.style.transform = 'rotate(' + (-поворот) + 'deg)';
    $('sever').style.transform = 'rotate(' + (-поворот) + 'deg)';
  }
  function повернуть(b, плавно) {
    поворот = (b + 360) % 360;
    if (м) { if (плавно) м.easeTo({ bearing: поворот, duration: 450 }); else м.setBearing(поворот); }
    стрелки();
  }
  function линия() {
    if (!м || !м.getStyle()) return;
    const д = { type: 'Feature', geometry: { type: 'LineString', coordinates: Н.дуга(С.где, 120) } };
    if (м.getSource('kibla')) return м.getSource('kibla').setData(д);
    м.addSource('kibla', { type: 'geojson', data: д });
    м.addLayer({ id: 'kibla0', type: 'line', source: 'kibla', layout: { 'line-cap': 'round' }, paint: { 'line-color': темаСейчас === 'den' ? '#fffaf0' : '#0c1729', 'line-width': 9, 'line-opacity': 0.7 } });
    м.addLayer({ id: 'kibla1', type: 'line', source: 'kibla', layout: { 'line-cap': 'round' }, paint: { 'line-color': темаСейчас === 'den' ? '#b9770e' : '#e6b85c', 'line-width': 4.5 } });
  }
  const пустой = () => ({ version: 8, sources: {}, layers: [{ id: 'fon', type: 'background', paint: { 'background-color': темаСейчас === 'den' ? '#ece3d0' : '#132238' } }] });
  // Названия улиц — по-русски, если есть; ночью дороги и подписи светлее, чем в готовом стиле: по ним и встают.
  function подправить(с) {
    for (const л of с.layers) {
      const L = л.layout || {}, имя = JSON.stringify(L['text-field'] || '');
      if (л.type === 'symbol' && /name/.test(имя)) L['text-field'] = ['coalesce', ['get', 'name:ru'], ['get', 'name'], ['get', 'name_en']];
      if (темаСейчас !== 'noch') continue;
      if (л.type === 'symbol' && L['text-field']) л.paint = { ...(л.paint || {}), 'text-color': '#efe7d5', 'text-halo-color': '#0c1729', 'text-halo-width': 1.6 };
      if (л.type === 'line' && л['source-layer'] === 'transportation') л.paint = { ...(л.paint || {}), 'line-color': /case/.test(л.id) ? '#0c1729' : '#566d91', 'line-opacity': 1 };
    }
    return с;
  }
  async function стиль() {
    if (!м) return; const моя = ++попытка; плиток = ошибок = 0;
    let с = null;
    try { if (степень === 0) с = подправить(await сеть(СТИЛИ[темаСейчас] || СТИЛИ.noch, 8000)); } catch (e) { степень = 1; }
    if (моя !== попытка) return;
    if (!с && степень <= РАСТР.length) { const р = РАСТР[степень - 1]; с = { version: 8, sources: { r: { type: 'raster', tiles: р.u(темаСейчас), tileSize: 256, maxzoom: 19, attribution: р.а } }, layers: [...пустой().layers, { id: 'r', type: 'raster', source: 'r' }] }; }
    if (!с) с = пустой();
    м.setStyle(с, { diff: false }); м.once('styledata', () => { линия(); });
    clearTimeout(стоп); стоп = setTimeout(() => { if (моя === попытка && !плиток) дальше(); }, 9000);
  }
  function дальше() { if (степень <= РАСТР.length) { степень++; стиль(); } if (степень > РАСТР.length) без(true); }
  function без(да) { const б = $('bezkarty'); if (да && !б.innerHTML) { б.innerHTML = кольцо(); стрелки(); } б.hidden = !да; подпись(); }

  async function открыть() {
    if (грузим || !видна()) return; грузим = true;
    try {
      await скрипт('maplibre-gl.js');
      м = new maplibregl.Map({ container: 'karta', style: пустой(), center: [С.где.lon, С.где.lat], zoom: 16.4, bearing: поворот, attributionControl: { compact: true }, dragRotate: false, pitchWithRotate: false, touchPitch: false, maxPitch: 0, fadeDuration: 0 });
    } catch (e) { м = null; без(true); режим(С.карта); return; }
    м.touchZoomRotate.disableRotation(); м.keyboard.disableRotation();
    const р = document.createElement('div'); р.innerHTML = кольцо();
    маркер = new maplibregl.Marker({ element: р, rotationAlignment: 'map', pitchAlignment: 'map' }).setLngLat([С.где.lon, С.где.lat]).addTo(м); стрелки();
    м.on('dragstart', () => { палец = true; слежение = false; $('kCentr').classList.add('nado'); }); м.on('dragend', () => { палец = false; });
    м.on('data', (e) => { if (e.dataType === 'source' && e.tile && e.sourceId !== 'kibla' && e.tile.state === 'loaded') { плиток++; if (!$('bezkarty').hidden) без(false); } });
    м.on('error', (e) => { if (e && e.sourceId && e.sourceId !== 'kibla' && !плиток && ++ошибок === 4) дальше(); });
    м.on('contextmenu', (e) => { const т = { lat: e.lngLat.lat, lon: e.lngLat.lng }; gpsВыкл(); поставитьМесто({ вид: 'место', ...т, имя: имяРядом(т.lat, т.lon) }, true); узнатьИмя(т.lat, т.lon); тост('Место поставлено здесь'); });
    готова = true; режим(С.карта); стиль();
  }
  function режим(р) {
    С.карта = р; сохранить(); document.querySelectorAll('#segKarta button').forEach((b) => b.classList.toggle('on', b.dataset.r === р));
    if (р !== 'kompas') компас.выключить();
    if (р === 'kaaba') повернуть(q(), true); if (р === 'sever') повернуть(0, true);
    if (р === 'kompas' && видна()) компас.включить().then(подпись);
    домой(); подпись();
  }
  function домой() { слежение = true; $('kCentr').classList.remove('nado'); if (м) м.easeTo({ center: [С.где.lon, С.где.lat], bearing: поворот, duration: 400 }); }
  function подпись() {
    const к = $('kniz'), у = q(), связь = $('bezkarty').hidden ? '' : '<span class="chut">Карта не загрузилась. Направление верное и без неё.</span>';
    $('kGrad').textContent = Math.round(у) + '°'; $('kKm').textContent = 'до Каабы ' + Math.round(Н.километры(С.где, Н.КААБА)).toLocaleString('ru-RU') + ' км';
    let h = '', точно = false;
    if (С.карта === 'kaaba') h = '<b>Кааба — вверх по экрану</b>' + (связь || 'Найдите на карте свою улицу и встаньте так, чтобы она легла как на экране. Компас не нужен.');
    else if (С.карта === 'sever') h = '<b>Кааба на ' + ВЕТРА[Math.round(у / 45) % 8] + '</b>' + (связь || 'Золотая линия идёт от вас к Каабе, север сверху.');
    else if (компас.курс == null) {
      const в = компас.вид;
      h = в === 'нажать' ? '<b>Компас выключен</b><button class="glavn" data-kompas>Включить компас</button>' : в === 'запрещён' ? '<b>Доступ к компасу закрыт</b>Разрешите датчики движения в настройках браузера.'
        : в === 'не бывает' ? '<b>Компаса здесь нет</b>Выберите «Кааба вверх» и вставайте по улице на карте.' : '<b>Ищу компас…</b>Держите телефон ровно, экраном вверх.';
    } else {
      const Δ = ((у - компас.курс + 540) % 360) - 180, [кач, текст] = компас.качество(); точно = Math.abs(Δ) <= 3 && кач === 'хорошо';
      h = '<b>' + (Math.abs(Δ) <= 3 ? 'Вы смотрите на Каабу' : (Δ > 0 ? 'Повернитесь вправо на ' : 'Повернитесь влево на ') + Math.round(Math.abs(Δ)) + '°') + '</b><span class="chut">' + текст + '</span>';
      if (точно && !совпало && navigator.vibrate) navigator.vibrate(40); совпало = точно;
    }
    if (к.dataset.h !== h) { к.innerHTML = h; к.dataset.h = h; } к.classList.toggle('tochno', точно);
  }
  let подпВ = 0;
  function кадр() {
    if (С.карта === 'kompas' && компас.курс != null && видна()) {
      if (!палец) { поворот = компас.курс; if (м) м.setBearing(поворот); стрелки(); }
      if (теперь() - подпВ > 160) { подпВ = теперь(); подпись(); }
    }
    requestAnimationFrame(кадр);
  }
  requestAnimationFrame(кадр);
  return { открыть, режим, домой, подпись, тема() { if (готова) стиль(); },
    место(вернуть) { if (маркер) маркер.setLngLat([С.где.lon, С.где.lat]); if (м && м.getSource && готова) { try { линия(); } catch (e) { /* стиль ещё грузится — линия ляжет с ним */ } } if (С.карта === 'kaaba') повернуть(q()); стрелки(); if (вернуть || слежение) домой(); подпись(); },
    зум(d) { if (м) м.easeTo({ zoom: м.getZoom() + d, duration: 220 }); }, размер() { if (м) м.resize(); }, снова() { if (готова && !$('bezkarty').hidden) { степень = 0; стиль(); } }, get м() { return м; } };
})();

// ---------- окна
function спискиМест() {
  const тут = (а) => Н.километры(а, С.где) < 0.05 && С.где.вид !== 'gps';
  $('gps').classList.toggle('on', С.где.вид === 'gps');
  $('gpsI').textContent = С.где.вид === 'gps' ? 'Включено' + (С.где.точность ? ', точность ' + С.где.точность + ' м' : '') : 'Само найдёт место, пояс и время';
  const есть = С.места.some((а) => Н.километры(а, С.где) < 0.5);
  $('spisok').innerHTML = (есть ? '' : '<button class="stroka" data-add><svg class="i"><use href="#i-plus"/></svg><span><b>Сохранить «' + э(С.где.имя) + '»</b><i>Текущее место</i></span></button>')
    + С.места.map((а, i) => '<div class="stroka' + (тут(а) ? ' on' : '') + '" role="button" tabindex="0" data-m="' + i + '"><span><b>' + э(а.имя) + '</b><i>' + Н.поясТекст(Н.смещение(поясМеста(а), теперь())) + ', Кааба ' + Math.round(Н.кибла(а.lat, а.lon)) + '°</i></span><button class="kn" data-im="' + i + '" aria-label="Переименовать"><svg class="i"><use href="#i-pero"/></svg></button><button class="kn" data-del="' + i + '" aria-label="Удалить"><svg class="i"><use href="#i-krest"/></svg></button></div>').join('');
}
function окноНастроек() {
  const н = С.н, поле = (имя, под, тело) => '<div class="pole"><span>' + имя + (под ? '<i>' + под + '</i>' : '') + '</span>' + тело + '</div>';
  const выбор = (k, сп) => '<select data-n="' + k + '">' + сп.map(([v, т]) => '<option value="' + v + '"' + (String(н[k]) === String(v) ? ' selected' : '') + '>' + т + '</option>').join('') + '</select>';
  $('nastrTelo').innerHTML = '<h2>Настройки</h2>'
    + поле('Мой утренний', 'минут до восхода', '<input type="number" data-n="утро" min="20" max="180" value="' + н.утро + '">')
    + поле('Тахаджуд', 'минут до моего утреннего', '<input type="text" data-n="тахаджуд" inputmode="text" value="' + н.тахаджуд.join(', ') + '">')
    + поле('Метод', 'сам по стране: Россия — ДУМ РТ, Грузия — 18°/17°', выбор('метод', [['авто', 'Сам'], ['дум', 'ДУМ РТ'], ['грузия', 'Грузия'], ['лига', 'Лига']]))
    + поле('Аср', '', выбор('кратность', [[2, 'Ханафи'], [1, 'Одна тень']]))
    + поле('Учитывать высоту', 'в горах восход раньше, закат позже; таблица ДУМ РТ высоту не учитывает', '<input type="checkbox" data-n="высота"' + (н.высота ? ' checked' : '') + '>')
    + поле('Дата по хиджре', 'сдвиг, если у муфтията другой день', выбор('хиджра', [[-1, '−1 день'], [0, 'как есть'], [1, '+1 день']]))
    + поле('Вид', '', выбор('тема', [['авто', 'По солнцу'], ['день', 'Светлый'], ['ночь', 'Тёмный']]))
    + '<h3>Поправки к таблице мечети, минут</h3><div class="popr">' + [['фаджр', 'Фаджр'], ['восход', 'Восход'], ['зухр', 'Зухр'], ['аср', 'Аср'], ['магриб', 'Магриб'], ['иша', 'Иша']].map(([k, т]) => '<label>' + т + '<input type="number" data-p="' + k + '" min="-60" max="60" value="' + (н.поправки[k] || 0) + '"></label>').join('') + '</div>'
    + '<button class="zakr" data-zakr>Готово</button>';
}

// ---------- нажатия
$('mesto').onclick = () => { спискиМест(); $('naideno').innerHTML = ''; $('q').value = ''; $('dMesto').showModal(); };
$('nastr').onclick = () => { окноНастроек(); $('dNastr').showModal(); };
document.querySelectorAll('dialog').forEach((d) => d.addEventListener('click', (e) => { if (e.target === d || e.target.closest('[data-zakr]')) d.close(); }));
$('gps').onclick = () => { имяОт = null; delete С.где.gpsВ; gpsВкл(true); $('dMesto').close(); тост('Ищу место…'); };
let найдено = [];
$('poisk').onsubmit = async (e) => {
  e.preventDefault(); const v = $('q').value.trim(); if (v.length < 2) return;
  $('naideno').innerHTML = '<p class="melko">Ищу…</p>';
  try { найдено = await искать(v); } catch (x) { $('naideno').innerHTML = '<p class="melko">Нет связи, а в памяти такого места нет. Попробуйте ближайший город.</p>'; return; }
  $('naideno').innerHTML = найдено.length ? найдено.map((x, i) => '<button class="stroka" data-f="' + i + '"><span><b>' + э(x.имя) + '</b><i>' + э(x.где) + '</i></span></button>').join('') : '<p class="melko">Не нашёл. Проверьте название.</p>';
};
$('naideno').onclick = (e) => { const b = e.target.closest('[data-f]'); if (!b) return; const x = найдено[+b.dataset.f]; gpsВыкл(); поставитьМесто({ вид: 'место', имя: x.имя, lat: x.lat, lon: x.lon }); $('dMesto').close(); };
$('spisok').onclick = (e) => {
  const у = e.target.closest('[data-del]'), и = e.target.closest('[data-im]'), в = e.target.closest('[data-m]');
  if (e.target.closest('[data-add]')) { С.места.push({ имя: С.где.имя, lat: С.где.lat, lon: С.где.lon }); сохранить(); спискиМест(); return тост('Сохранено'); }
  if (у) { const [x] = С.места.splice(+у.dataset.del, 1); сохранить(); спискиМест(); return тост('«' + x.имя + '» убрано'); }
  if (и) { const x = С.места[+и.dataset.im], имя = prompt('Название места', x.имя); if (имя && имя.trim()) { if (С.где.имя === x.имя) С.где.имя = имя.trim(); x.имя = имя.trim().slice(0, 40); сохранить(); спискиМест(); рисовать(); } return; }
  if (в) { const x = С.места[+в.dataset.m]; gpsВыкл(); поставитьМесто({ вид: 'место', имя: x.имя, lat: x.lat, lon: x.lon }); $('dMesto').close(); }
};
$('nastrTelo').onchange = (e) => {
  const n = e.target.dataset.n, p = e.target.dataset.p, v = e.target.value;
  if (p) С.н.поправки[p] = Math.max(-60, Math.min(60, Math.round(+v) || 0));
  else if (n === 'утро') С.н.утро = Math.max(20, Math.min(180, Math.round(+v) || 90));
  else if (n === 'тахаджуд') { const м = (v.match(/\d+/g) || []).map(Number).filter((x) => x > 0 && x <= 240).slice(0, 4).sort((a, b) => b - a); С.н.тахаджуд = м.length ? м : [30, 25, 20]; e.target.value = С.н.тахаджуд.join(', '); }
  else if (n === 'высота') С.н.высота = e.target.checked; else if (n) С.н[n] = n === 'кратность' || n === 'хиджра' ? +v : v;
  сохранить(); посчитать();
};
$('segDen').onclick = (e) => { const b = e.target.closest('button'); if (b) { деньВид = +b.dataset.d; деньСам = false; рисовать(); } };
$('segKarta').onclick = (e) => { const b = e.target.closest('button'); if (b) карта.режим(b.dataset.r); };
$('kniz').onclick = (e) => { if (e.target.closest('[data-kompas]')) компас.включить().then(() => карта.подпись()); };
$('kPlus').onclick = () => карта.зум(1); $('kMinus').onclick = () => карта.зум(-1); $('kCentr').onclick = () => карта.домой();
document.querySelector('nav').onclick = (e) => { const b = e.target.closest('button'); if (!b) return; document.body.dataset.vid = b.dataset.v; document.querySelectorAll('nav button').forEach((x) => x.classList.toggle('on', x === b)); карта.открыть(); карта.размер(); if (b.dataset.v !== 'kibla') компас.выключить(); else if (С.карта === 'kompas') карта.режим('kompas'); };

// ---------- ход времени
let минута = 0;
setInterval(() => { if (document.hidden) return; const t = теперь(), м = Math.floor(t / МИН); if (м !== минута) { минута = м; if (Н.датаМеста(t, пояс) + пояс !== dayKey) посчитать(); else рисовать(); } else отсчёт(); }, 1000);
document.addEventListener('visibilitychange', () => { if (!document.hidden) посчитать(); });
addEventListener('online', () => карта.снова()); addEventListener('resize', () => { карта.открыть(); карта.размер(); });
С.где.пояс = поясМеста(С.где); посчитать(); карта.режим(С.карта); карта.открыть();
if (С.где.вид === 'gps') gpsВкл(false);
if ('serviceWorker' in navigator && location.protocol === 'https:') navigator.serviceWorker.register('sw.js').catch(() => {});
