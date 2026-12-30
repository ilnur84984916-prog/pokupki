// 🛍 Скрипт страниц магазинов для «Подбора» (PodborActivity, 27.10; Ильнур: «поиск товаров на Озон, WB, Маркет,
// ВсеИнструменты, Лемана ПРО, Максидом, Мегастрой, Колорит… например, мне нужна краска»). Подставляется в страницу
// поиска любого магазина и даёт window.__podbor:
//   state()      — что на странице: карточки товаров, проверка «вы не робот», «ничего не нашлось»;
//   search(q)    — найти строку поиска на странице и искать (для магазинов, чей адрес поиска не известен заранее);
//   template(q)  — адрес этой страницы с {q} вместо запроса: так телефон запоминает адрес поиска магазина;
//   scroll()     — прокрутить вниз: многие сайты дорисовывают карточки и картинки по прокрутке.
// Один способ на все магазины, без знания вёрстки: от каждой цены («₽», «руб.») вверх до наименьшего блока, где есть
// ссылка и картинка, — это карточка. Текст карточки разбирает модель в n8n («🛍 Подбор», pokupki/подбор.js).
// С 2.20 «Помощник» берёт этот файл с GitHub Pages (pokupki/podbor_page.js), встроенный — запасной: правится без новой
// версии приложения. Новая версия скрипта — новое `v`, иначе на открытой странице останется старая.
// Проверка — pokupki/widget/test_podbor_page.js (живые Колорит и Максидом, макеты Озона, проверки и строки поиска).
// v3 (06.12, «Подбор 2», шаг 0 — pokupki/ПОДБОР_2.md): product() — что видно на странице товара (пустили ли, «я не робот»,
// цена, характеристики, отзывы, продавец, доставка, город) — для режима «🧪 Проверка магазинов».
// v4 (06.12, «Подбор 2», после шага 0: характеристики WB, Максидома, Ситилинка ловились на 0–1 из 6): страница товара для
// Claude — prepare() раскрывает спрятанное («Характеристики», «О товаре», «Показать все», «Все отзывы») и прокручивает к
// отзывам, extract() — суть страницы JSON-строкой: цена, характеристики парами, рейтинг и отзывы, продавец, доставка,
// наличие, урезанный текст. Тест — pokupki/widget/test_podbor_extract.js.
// v5 (07.12, Ильнур: «в поиске ты тоже в сегодняшнем не смог увидеть все характеристики и отзывы на некоторых площадках»;
// живой поиск: Озон — 0 отзывов из 134, ВИ и Ситилинк — 0, WB — 1 характеристика): extract() отдаёт ещё ссылки на свои
// страницы отзывов и характеристик товара (…/reviews/, …/feedbacks, …/otzyvy/, …/properties/) — телефон их откроет и
// допишет; reviews() жмёт вкладку «Отзывы» на этой же странице (prepare() из полосы вкладок жмёт одну — «Характеристики»);
// у WB характеристики и отзывы — из файлов самой карточки (card.json с её же сервера картинок, отзывы — feedbacks*.wb.ru).
// Отзывов до 15 по 400 знаков; характеристики и отзывы — своими полями, в «текст» не дублируются (место — остальному).
(function () {
  if (window.__podbor && window.__podbor.v === 7) return;
  var PRICE = /\d[\d\s  ]*(?:[.,]\d{1,2})?\s*(?:₽|руб\.?|р\.(?![а-яё]))/i;
  var МАКС = 40;
  function txt(el) { return String((el && (el.innerText || el.textContent)) || '').replace(/[\s  ]+/g, ' ').trim(); }
  function abs(u) { try { return new URL(u, location.href).href; } catch (e) { return ''; } }
  function goodHref(a) {
    var h = String(a.getAttribute('href') || '');
    return h && h.charAt(0) !== '#' && !/^(javascript|mailto|tel):/i.test(h);
  }
  function hrefs(el) {
    var s = {};
    [].forEach.call(el.querySelectorAll('a[href]'), function (a) { if (goodHref(a)) s[abs(a.getAttribute('href')).split('#')[0]] = a; });
    return s;
  }
  function imgOf(el) {
    var im = el.querySelector('img');
    if (!im) return '';
    var s = im.currentSrc || im.getAttribute('src') || '';
    if (!s || /^data:/.test(s)) s = im.getAttribute('data-src') || im.getAttribute('data-original') || im.getAttribute('data-lazy') || '';
    if (!s || /^data:/.test(s)) s = String(im.getAttribute('srcset') || im.getAttribute('data-srcset') || '').trim().split(/\s+/)[0] || '';
    return s && !/^data:/.test(s) ? abs(s) : '';
  }
  // Блоки с ценой: элементы, чей собственный текст — цена (короткий), без вложенных таких же. root — где искать (v4).
  // Текст предков запоминается на время вызова: иначе у каждой цифры в списке из сотен отзывов innerText всего списка
  // считался заново (v4, 06.12: 5 с на странице в 5 тысяч элементов).
  function priceEls(root) {
    var out = [], w = document.createTreeWalker(root || document.body, NodeFilter.SHOW_TEXT, null);
    var seen = typeof Set !== 'undefined' ? new Set() : null, память = typeof Map !== 'undefined' ? new Map() : null;
    var т = function (e) {
      if (!память || !e) return txt(e);
      var v = память.get(e);
      if (v === undefined) { v = txt(e); память.set(e, v); }
      return v;
    };
    for (var n = w.nextNode(); n; n = w.nextNode()) {
      var t = n.nodeValue;
      if (!t || !/\d/.test(t)) continue;
      var el = n.parentElement;
      // «1 299» и «₽» бывают в соседних элементах — берём родителя, пока текст короткий и цена в нём есть.
      for (var k = 0; k < 3 && el && !PRICE.test(т(el)); k++) el = el.parentElement;
      if (!el || !PRICE.test(т(el)) || т(el).length > 60) continue;
      if (seen) { if (seen.has(el)) continue; seen.add(el); }
      out.push(el);
    }
    return out;
  }
  // Ссылки с картинкой внутри: у карточки она одна (картинка и название ведут на один товар), у сетки — по одной на товар.
  function imgLinks(el) {
    var s = {};
    [].forEach.call(el.querySelectorAll('a[href]'), function (a) { if (goodHref(a) && a.querySelector('img')) s[abs(a.getAttribute('href')).split('#')[0]] = 1; });
    return Object.keys(s).length;
  }
  // От цены вверх: последний уровень, где ссылка с картинкой одна (нет таких — ссылок не больше двух), есть картинка.
  function cardOf(priceEl) {
    var el = priceEl, best = null;
    for (var k = 0; k < 12 && el && el !== document.body; k++) {
      el = el.parentElement;
      if (!el || el === document.body) break;
      var il = imgLinks(el), hs = Object.keys(hrefs(el)).length;
      if (il > 1 || (il === 0 && hs > 2) || txt(el).length > 1500) break;
      if (hs && el.querySelector('img')) best = el;
    }
    return best;
  }
  // Ссылка на сам товар: не корзина, не бренд, не отзывы; с картинкой внутри или встречается в карточке дважды
  // (картинка и название), иначе — с самым длинным текстом. У WB, например, ссылка товара — пустая накладка поверх
  // карточки, а с текстом — «В корзину» (тогда все карточки слиплись бы в одну).
  var NOT_ITEM = /(basket|cart|korzin|корзин|brand|seller|shop\/|store\/|review|feedback|otzyv|compare|favorite|wishlist|login|auth|#)/i;
  function mainLink(card) {
    var счёт = {}, сКартинкой = {}, текст = {}, ссылка = {};
    [].forEach.call(card.querySelectorAll('a[href]'), function (a) {
      if (!goodHref(a)) return;
      var h = abs(a.getAttribute('href')).split('#')[0];
      if (NOT_ITEM.test(h.replace(/^https?:\/\/[^\/]+/, ''))) return;
      счёт[h] = (счёт[h] || 0) + 1;
      if (a.querySelector('img')) сКартинкой[h] = 1;
      var l = Math.max(txt(a).length, String(a.getAttribute('aria-label') || a.getAttribute('title') || '').length);
      if (!ссылка[h] || l > (текст[h] || 0)) { ссылка[h] = a; текст[h] = l; }
    });
    var hs = Object.keys(ссылка);
    if (!hs.length) return null;
    hs.sort(function (x, y) {
      return (сКартинкой[y] || 0) - (сКартинкой[x] || 0) || (счёт[y] > 1) - (счёт[x] > 1) || (текст[y] || 0) - (текст[x] || 0);
    });
    return { href: hs[0], a: ссылка[hs[0]] };
  }
  function cards() {
    var out = [], byHref = {};
    priceEls().forEach(function (p) {
      if (out.length >= МАКС) return;
      var c = cardOf(p);
      if (!c) return;
      var m = mainLink(c);
      if (!m || byHref[m.href]) return;
      byHref[m.href] = 1;
      out.push({ i: out.length, href: m.href, img: imgOf(c), т: txt(c).slice(0, 400),
        н: (txt(m.a) || String(m.a.getAttribute('aria-label') || m.a.getAttribute('title') || '')).slice(0, 200) });
    });
    return out;
  }
  function body() { return txt(document.body).slice(0, 6000); }
  function visible(e) { return !!(e.offsetWidth || e.offsetHeight || (e.getClientRects && e.getClientRects().length)); }
  function searchInput() {
    var sel = ['input[type="search"]', 'input[name="q"]', 'input[name="text"]', 'input[name="search"]', 'input[name="query"]',
      'input[name="what"]', 'input[name="s"]', 'input[placeholder*="оиск"]', 'input[placeholder*="айти"]', 'input[aria-label*="оиск"]'];
    for (var i = 0; i < sel.length; i++) {
      var l = [].slice.call(document.querySelectorAll(sel[i]));
      for (var j = 0; j < l.length; j++) if (visible(l[j]) && !l[j].disabled) return l[j];
      if (l.length) return l[0];
    }
    return null;
  }
  // Страница товара (v3): только признаки, без разбора вёрстки — текст потом читает модель («Подбор 2», С2).
  var ГОРОДА = ['Москва', 'Санкт-Петербург', 'Казань', 'Екатеринбург', 'Новосибирск', 'Нижний Новгород', 'Самара', 'Уфа',
    'Набережные Челны', 'Краснодар', 'Ростов-на-Дону', 'Челябинск', 'Пермь', 'Воронеж', 'Волгоград', 'Омск', 'Красноярск',
    'Тюмень', 'Ижевск', 'Ульяновск', 'Саратов', 'Оренбург', 'Альметьевск', 'Зеленодольск'];
  var ПРИЗНАКИ = /(?:^|[\s:])(бренд|производитель|страна(?: производства)?|вес|объ[её]м|цвет|материал|размер|мощность|артикул|гарантия|модель|комплектация|напряжение|расход|состав|тип|назначение|габариты|ширина|высота|длина|упаковка)(?=[\s:])/gi;
  // «Я не робот»: по адресу и заголовку — всегда; по словам — только если это не страница товара (нет заголовка с ценой)
  // или она совсем короткая: в отзывах и описании бывает «подозрительно».
  function этоПроверка(всё, h1, t) {
    return /xpvnsulc|showcaptcha|captcha|ddos-guard|__qrator|challenge|antibot|blocked/i.test(location.href)
      || /^\s*(?:HTTP\s*)?(?:403|429)\b|forbidden|access denied|доступ (?:запрещ|ограничен)|почти готово|just a moment/i.test(t)
      || ((всё.length < 1000 || !(h1 && PRICE.test(всё)))
        && /(не робот|подтвердите, что вы|проверка браузера|проверяем браузер|checking your browser|доступ ограничен|ddos-guard|пройдите проверку|подозрительн)/i.test(всё));
  }
  function городНа(всё) {
    var город = '';
    for (var i = 0, нач = всё.slice(0, 2500); i < ГОРОДА.length; i++) {
      var at = нач.indexOf(ГОРОДА[i]);
      if (at >= 0 && (!город || at < нач.indexOf(город))) город = ГОРОДА[i];
    }
    return город;
  }
  function product() {
    var b = body() || '', всё = txt(document.body), t = document.title || '';
    var h1 = document.querySelector('h1');
    var признаки = {};
    (всё.match(ПРИЗНАКИ) || []).forEach(function (x) { признаки[x.replace(/[\s:]/g, '').toLowerCase()] = 1; });
    var строк = document.querySelectorAll('dl dt, table tr, [class*="characteristic"], [class*="Characteristic"], [class*="spec"], [class*="attribute"], [class*="props"]').length;
    var отз = всё.match(/(\d[\d\s  ]{0,7})\s*(?:отзыв|оценк)/i), рейт = всё.match(/([1-5][.,]\d)\s*(?:★|\/\s*5|из\s*5)|(?:рейтинг|оценка)\s*:?\s*([1-5][.,]\d)/i);
    var дост = всё.match(/(?:доставк[а-яё]*|самовывоз|в наличии|нет в наличии|привез[её]м)[^.!?]{0,70}/i);
    var город = городНа(всё);
    var хар = всё.search(/характеристик|технические данные|параметры товара|о товаре|спецификац/i);
    return JSON.stringify({
      адрес: location.href.slice(0, 300), заголовок: t.slice(0, 120), h1: h1 ? txt(h1).slice(0, 160) : '',
      проверка: этоПроверка(всё, h1, t),
      текст: всё.length, цена: (всё.match(PRICE) || [''])[0].replace(/[\s  ]+/g, ' ').slice(0, 30),
      хар: хар >= 0 && (Object.keys(признаки).length >= 3 || строк >= 5), признаков: Object.keys(признаки).length, строк: строк,
      образец: хар >= 0 ? всё.slice(хар, хар + 200) : '',
      отзывов: отз ? Number(отз[1].replace(/[\s  ]/g, '')) || 0 : 0, рейтинг: рейт ? (рейт[1] || рейт[2]).replace(',', '.') : '',
      текстыОтзывов: (всё.match(/достоинства|недостатки|комментарий|опыт использования|отзыв покупател/gi) || []).length,
      продавец: /продав[её]ц|магазин продавца|поставщик/i.test(всё), доставка: дост ? дост[0].slice(0, 80) : '', город: город,
      готово: document.readyState, пусто: b.length < 300
    });
  }
  // ── v4: страница товара для Claude ──────────────────────────────────────────────────────────────────────────────────
  // Только общие признаки: dl/dt/dd, таблицы в две ячейки, строки «имя — значение» под заголовком «Характеристики»,
  // разметка schema.org (JSON-LD, itemprop), встроенный JSON с характеристиками, «★», даты, слова «доставка», «в наличии».
  function норм(s) { return String(s === undefined || s === null ? '' : s).replace(/[\s  ]+/g, ' ').trim(); }
  function совп(el, sel) {
    var f = el && (el.matches || el.webkitMatchesSelector || el.msMatchesSelector);
    try { return !!(f && f.call(el, sel)); } catch (e) { return false; }
  }
  function ближ(el, sel, до) {
    for (var k = 0; el && el.nodeType === 1 && k <= (до === undefined ? 60 : до); el = el.parentElement, k++) if (совп(el, sel)) return el;
    return null;
  }
  // Есть ли у страницы раскладка: в окне без размера видимость не проверить — тогда считаем видимым всё.
  function разметка() { var d = document.documentElement; return !!(d && d.clientWidth > 0 && d.clientHeight > 0); }
  function виден(e) { return !разметка() || visible(e); }
  function тихо(f, запас) { try { var r = f(); return r === undefined ? запас : r; } catch (e) { return запас; } }
  // Текст узлов через пробел — и у спрятанного (вкладка, окно): «<b>1,1</b><i>кг</i>» → «1,1 кг».
  function плоско(el) {
    if (!el) return '';
    var out = [], w = document.createTreeWalker(el, NodeFilter.SHOW_TEXT, null);
    for (var n = w.nextNode(); n; n = w.nextNode()) {
      var p = n.parentElement && n.parentElement.tagName;
      if (p === 'SCRIPT' || p === 'STYLE' || p === 'NOSCRIPT' || p === 'TEMPLATE') continue;
      if (/\S/.test(n.nodeValue)) out.push(n.nodeValue);
    }
    return норм(out.join(' '));
  }
  function видТекст(el) { return !el ? '' : разметка() && visible(el) ? String(el.innerText || '') : плоско(el); }
  function строки(s) { return String(s || '').split(/\n+/).map(норм).filter(Boolean); }
  function число(s) { var n = Number(String(s === undefined || s === null ? '' : s).replace(/[\s  ]/g, '').replace(',', '.')); return isFinite(n) ? n : 0; }
  function руб(n) { return String(Math.round(n * 100) / 100).replace(/\B(?=(\d{3})+(?!\d))/g, ' ') + ' ₽'; }
  function атр(e) { return e ? норм(e.getAttribute('content') || e.getAttribute('href') || e.getAttribute('value') || плоско(e)) : ''; }

  // Шапка, подвал, меню страницы — не содержимое. Но header внутри article/main (заголовок товара) — содержимое.
  var ШАПКА = 'header, footer, nav, [role="navigation"], [role="banner"], [role="contentinfo"]';
  function вШапке(el, h1) {
    var ш = ближ(el, ШАПКА);
    if (!ш || (h1 && ш.contains(h1))) return false;
    return !ближ(ш.parentElement, 'main, article, [role="main"]');
  }
  function главныйH1() {
    var все = document.querySelectorAll('h1');
    for (var i = 0; i < все.length; i++) if (виден(все[i]) && норм(все[i].textContent) && !вШапке(все[i], null)) return все[i];
    return все[0] || null;
  }

  // ── prepare(): раскрыть спрятанное. Жмём только «раскрывашки»: кнопки, вкладки, якоря (#…, javascript:), ссылки на эту же
  // страницу; ссылка на другую страницу, отправка формы, корзина, покупка, вход, выбор размера и цвета — никогда.
  var РАСКРЫТЬ = [   // по важности: характеристики → описание → «показать все» → «подробнее» → отзывы
    /^(?:все |всё о товаре и |подробные |полные |основные |смотреть все |показать все |перейти к |к )?характеристик[а-яё]*(?: и описание| товара)?(?:\s*[\d\s]+)?$|^(?:описание|о товаре) и характеристики$/i,
    /^(?:всё |полное )?(?:о товаре|описание(?: товара)?)$|^перейти к описанию$/i,
    /^(?:показать|смотреть|развернуть|раскрыть|читать)(?:\s+(?:все|всё|ещё|еще|полностью|целиком|больше|далее|подробнее))?(?:\s+(?:характеристики|описание|отзывы))?$/i,
    /^подробнее(?:\s+о товаре)?$/i,
    /^(?:(?:все|смотреть все|читать все|показать все|ещё)\s+)?отзыв[а-яё]*(?:\s+(?:и вопросы|покупателей|о товаре))?(?:\s*[\d\s]+)?$/i
  ];
  var НЕ_ЖАТЬ = /корзин|купить|куплю|оформ|подпис|войти|вход(?![а-яё])|авториз|регистр|оплат|заказ|избранн|сравн|поделит|пожалов|написать|задать вопрос|оставить|выбрать|выберите|размер|цвет|удалить|выйти|позвонить|уведом|сообщить|промокод|кредит|рассрочк|cart|basket|buy|checkout|login|sign ?in|subscribe/i;
  var ВЫБОР = /(?:^|[-_\s])(?:size|sizes|color|colors|colour|swatch|razmer|cvet)(?:[-_\s]|$)/i;
  var ЖМЁТСЯ = 'button, a, summary, [role="button"], [role="tab"], [role="link"], [role="menuitem"], [onclick], [tabindex]';
  var МАКС_НАЖАТИЙ = 6;
  var нажатые = [];   // память между вызовами (скрипт с тем же v не перезапускается): вкладку дважды не жмём — закроется
  function кнопкаДля(el) {
    var c = ближ(el, ЖМЁТСЯ, 4);
    if (c) return c;
    for (var k = 0, e = el; e && k < 2; k++, e = e.parentElement) if (тихо(function () { return getComputedStyle(e).cursor === 'pointer'; }, false)) return e;
    return null;
  }
  function тотЖеАдрес(a) {
    var h = String(a.getAttribute('href') || '').trim();
    if (!h || h.charAt(0) === '#' || /^javascript:/i.test(h)) return true;
    try { var u = new URL(h, location.href); return u.origin === location.origin && u.pathname === location.pathname && u.search === location.search; } catch (e) { return false; }
  }
  function можноЖать(c, h1) {
    if (!c || нажатые.indexOf(c) >= 0 || c.disabled) return false;
    if (c.getAttribute('aria-disabled') === 'true' || c.getAttribute('aria-expanded') === 'true' || c.getAttribute('aria-selected') === 'true') return false;
    if (!виден(c) || вШапке(c, h1)) return false;
    if (ближ(c, '[role="radiogroup"], [role="listbox"], [role="search"], select, label', 8)) return false;
    var т = txt(c);
    if (т.length > 80) return false;
    if (НЕ_ЖАТЬ.test(т + ' ' + (c.getAttribute('aria-label') || '') + ' ' + (c.getAttribute('title') || ''))) return false;
    for (var k = 0, e = c; e && k < 3; k++, e = e.parentElement) if (ВЫБОР.test(String(e.getAttribute('class') || '') + ' ' + (e.id || ''))) return false;
    var a = ближ(c, 'a[href]', 8);
    if (a && !тотЖеАдрес(a)) return false;
    if (ближ(c, 'form') && (c.tagName === 'INPUT' || (c.tagName === 'BUTTON' && String(c.getAttribute('type') || 'submit').toLowerCase() === 'submit'))) return false;
    return true;
  }
  function нажать(c) {
    if (typeof c.click === 'function') c.click();
    else c.dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true, view: window }));
  }
  // Куда прокрутить: заголовок «Отзывы» (или блок с review в классе) — там ленивые отзывы.
  var ЗАГ_ОТЗ = /^(?:отзывы(?: покупателей| о товаре| и вопросы| и оценки)?|все отзывы)\s*:?(?:\s*[\d\s ]+)?$/i;
  function заголовкиОтзывов(h1) {
    var out = [], w = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT, null);
    for (var n = w.nextNode(); n && out.length < 6; n = w.nextNode()) {
      var t = норм(n.nodeValue), el = n.parentElement;
      if (t && t.length <= 40 && ЗАГ_ОТЗ.test(t) && el && !вШапке(el, h1)) out.push(el);
    }
    return out;
  }
  // 27.12 (Ильнур: «если что запускай агента на телефоне» — меню соседей): карточка кафе на 2ГИС, вкладка «Меню» — страница целиком и по
  // строкам: список подгружается по мере прокрутки, а что уехало вверх — пропадает. Собираем, пока страница ждёт перед extract().
  function меню2гис() { return /(^|\.)2gis\.\w+$/.test(location.hostname) && /\/tab\/(prices|menu)/.test(location.pathname); }
  function собратьМеню() {
    var окно = document.scrollingElement || document.documentElement, блок = null, все = document.querySelectorAll('div,main,section,article,ul');
    for (var i = 0; i < все.length; i++) {
      var e = все[i];
      if (e.clientHeight < 200 || e.scrollHeight < e.clientHeight + 100 || !/auto|scroll/.test(getComputedStyle(e).overflowY)) continue;
      if (!блок || e.scrollHeight - e.clientHeight > блок.scrollHeight - блок.clientHeight) блок = e;
    }
    if (блок && окно.scrollHeight - window.innerHeight > блок.scrollHeight - блок.clientHeight) блок = null;
    var что = блок || окно, шаг = (блок ? блок.clientHeight : window.innerHeight) * 0.7, собрано = [], стоит = 0, раз = 0;
    function взять() {
      var н = строки((блок || document.body).innerText);
      if (!собрано.length) { собрано = н; return; }
      for (var к = Math.min(12, собрано.length); к > 0; к--) {
        var хвост = собрано.slice(-к).join('\n');
        for (var j = н.length - к; j >= 0; j--) if (н.slice(j, j + к).join('\n') === хвост) { собрано = собрано.concat(н.slice(j + к)); return; }
      }
      var есть = собрано.slice(-60);
      собрано = собрано.concat(н.filter(function (с) { return есть.indexOf(с) < 0; }));
    }
    var шапка = строки(document.body.innerText).slice(0, 80).join('\n');
    что.scrollTop = 0;
    (function дальше() {
      тихо(взять);
      window.__podborМеню = (шапка + '\n———\n' + собрано.join('\n')).slice(0, 60000);
      if (стоит >= 3 || раз++ > 140) { window.__podborМенюВсё = true; return; }
      var у = что.scrollTop, д = что.scrollHeight;
      что.scrollTop = у + шаг;
      setTimeout(function () { стоит = что.scrollTop <= у + 2 && что.scrollHeight <= д + 2 ? стоит + 1 : 0; дальше(); }, 220);
    })();
  }

  function prepare() {
    var нажато = [], прокручено = false;
    if (document.body && меню2гис()) { тихо(собратьМеню); return JSON.stringify({ нажато: нажато, прокручено: true }); }
    if (!document.body) return JSON.stringify({ нажато: нажато, прокручено: прокручено });
    var h1 = тихо(главныйH1, null);
    // 1) прокрутка: к отзывам, иначе на три экрана; дальше — шагами, пока страница ждёт перед extract()
    тихо(function () {
      var se = document.scrollingElement || document.documentElement, y0 = se.scrollTop || window.pageYOffset || 0;
      var к = заголовкиОтзывов(h1).filter(виден)[0] || document.querySelector('[itemprop="review"], [class*="review"], [class*="Review"], [class*="feedback"]');
      for (var i = 0; i < 3; i++) window.scrollBy(0, Math.max(600, window.innerHeight || 0));
      if (к && к.scrollIntoView) к.scrollIntoView();
      прокручено = (se.scrollTop || window.pageYOffset || 0) !== y0;
      var шаг = 0;
      (function дальше() { if (шаг++ >= 4) return; try { window.scrollBy(0, Math.max(400, window.innerHeight || 0)); } catch (e) { /* нет */ } setTimeout(дальше, 350); })();
    });
    // 2) кнопки: надпись — у текстового узла, жмём ближайшее нажимаемое
    тихо(function () {
      var список = [], виделиКнопки = [], w = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT, null);
      for (var n = w.nextNode(); n; n = w.nextNode()) {
        var t = норм(n.nodeValue), el = n.parentElement;
        if (!t || t.length > 50 || !el || /^(SCRIPT|STYLE|NOSCRIPT|TEMPLATE|OPTION)$/.test(el.tagName)) continue;
        var весь = норм(el.textContent);
        if (весь.length > 60) весь = t;
        var пр = -1;
        for (var i = 0; i < РАСКРЫТЬ.length && пр < 0; i++) if (РАСКРЫТЬ[i].test(весь) || РАСКРЫТЬ[i].test(t)) пр = i;
        if (пр < 0) continue;
        var c = кнопкаДля(el);
        if (!c || виделиКнопки.indexOf(c) >= 0) continue;
        виделиКнопки.push(c);
        if (c.tagName === 'SUMMARY') {    // <details> раскрываем свойством: щелчок по открытому закрыл бы его
          var d = c.parentElement;
          if (d && d.tagName === 'DETAILS' && !d.open && нажатые.indexOf(c) < 0) список.push({ c: c, пр: пр, н: весь.slice(0, 40), п: список.length, d: d });
          continue;
        }
        if (можноЖать(c, h1)) список.push({ c: c, пр: пр, н: весь.slice(0, 40), п: список.length });
      }
      // Полоса вкладок («Описание | Характеристики | Отзывы» — короткий общий предок или role=tablist): жмём одну, главную.
      // Многие сайты держат на странице только открытую вкладку — вторая закрыла бы первую. В полосе, где уже нажимали
      // или «Характеристики» уже открыты, больше не жмём.
      список.forEach(function (x) {
        if (x.d) return;
        var полоса = ближ(x.c, '[role="tablist"]', 4);
        for (var k = 1, a = x.c.parentElement; !полоса && a && a !== document.body && k <= 3; k++, a = a.parentElement) {
          if (txt(a).length > 100) break;
          if (список.some(function (y) { return y !== x && !y.d && a.contains(y.c); })) полоса = a;
        }
        x.полоса = полоса;
      });
      список = список.filter(function (x) {
        var п = x.полоса;
        if (!п) return true;
        if (нажатые.some(function (z) { return п.contains(z); })) return false;
        if ([].some.call(п.querySelectorAll('[aria-selected="true"], [aria-current="true"], [aria-current="page"]'), function (s) { return РАСКРЫТЬ[0].test(txt(s)); })) return false;
        return !список.some(function (y) { return y !== x && y.полоса === п && (y.пр < x.пр || (y.пр === x.пр && y.п < x.п)); });
      });
      // важные — в первые шесть; жмём с конца, главное — последним (раскрытое одно другое не закроет)
      var выбрано = список.sort(function (a, b) { return a.пр - b.пр || a.п - b.п; }).slice(0, МАКС_НАЖАТИЙ);
      for (var j = выбрано.length - 1; j >= 0; j--) {
        var x = выбрано[j];
        нажатые.push(x.c);
        try { if (x.d) x.d.open = true; else нажать(x.c); } catch (e) { continue; }
        нажато.unshift(x.н);
      }
    });
    return JSON.stringify({ нажато: нажато, прокручено: прокручено });
  }

  // ── extract(): суть страницы товара ──
  // Разметка schema.org: JSON-LD с @type Product (общий стандарт, есть у многих магазинов).
  function лд() {
    var найдено = null;
    [].forEach.call(document.querySelectorAll('script[type="application/ld+json"]'), function (s) {
      if (найдено) return;
      var д = тихо(function () { return JSON.parse(s.textContent); }, null);
      (function найти(o, г) {
        if (найдено || !o || typeof o !== 'object' || г > 6) return;
        if (Array.isArray(o)) { o.forEach(function (x) { найти(x, г + 1); }); return; }
        var т = o['@type'];
        т = Array.isArray(т) ? т.join(' ') : String(т || '');
        if (/(?:^|\s)(?:Product|IndividualProduct|ProductModel|ProductGroup)(?:\s|$)/.test(т)) { найдено = o; return; }
        if (o['@graph']) найти(o['@graph'], г + 1);
        if (o.mainEntity) найти(o.mainEntity, г + 1);
      })(д, 0);
    });
    return найдено;
  }
  function первый(x) { return Array.isArray(x) ? x[0] : x; }
  function ldСтрока(x) { x = первый(x); return x && typeof x === 'object' ? норм(x.name || x['@value'] || '') : норм(x); }

  // Характеристики: сборщик пар без повторов (по имени; та же строка подлиннее заменяет короткую).
  var МАКС_ХАР = 60;
  var НЕ_ИМЯ = /^(?:характеристик|описани|отзыв|о товаре|все |показать|подробнее|параметр$|наименование$|свойство$|цена$|итого|достоинств|недостат|комментари|опыт использования|ответ)/i;
  function чистИмя(s) { return норм(s).replace(/[\s.…·_:—–?-]+$/, '').replace(/^[\s•·*—–-]+/, ''); }
  function чистЗн(s) { return норм(s).replace(/^[\s.…·_:]+/, ''); }
  function годнаяПара(и, з) {
    return и.length >= 2 && и.length <= 60 && з.length >= 1 && з.length <= 200 && /[a-zа-яё]/i.test(и) && !/^\d/.test(и)
      && и.split(' ').length <= 8 && и.toLowerCase() !== з.toLowerCase() && !PRICE.test(и) && !НЕ_ИМЯ.test(и) && !/^(?:значение|value)$/i.test(з);
  }
  function сборщикПар() {
    var список = [], где = {};
    return {
      список: список,
      add: function (и, з) {
        и = чистИмя(и); з = чистЗн(з);
        if (!годнаяПара(и, з)) return false;
        var к = и.toLowerCase().replace(/ё/g, 'е');
        if (где[к] !== undefined) {
          var было = список[где[к]];
          if (з.length > было[1].length && з.toLowerCase().indexOf(было[1].toLowerCase()) >= 0) было[1] = з;
          return false;
        }
        if (список.length >= МАКС_ХАР) return false;
        где[к] = список.length;
        список.push([и, з]);
        return true;
      }
    };
  }
  function парыDl(add, h1) {
    [].forEach.call(document.querySelectorAll('dt'), function (dt) {
      if (вШапке(dt, h1)) return;
      var зн = [], s = dt.nextElementSibling;
      while (s && s.tagName === 'DD') { зн.push(плоско(s)); s = s.nextElementSibling; }
      if (!зн.length && !s) {   // <div><dt/></div><div><dd/></div>
        var p = dt.parentElement && dt.parentElement.nextElementSibling;
        var dd = p && (p.tagName === 'DD' ? p : p.querySelector('dd'));
        if (dd) зн.push(плоско(dd));
      }
      if (зн.length) add(плоско(dt), зн.join(', '));
    });
  }
  function парыТаблиц(add, h1) {
    [].forEach.call(document.querySelectorAll('tr, [role="row"]'), function (tr) {
      if (вШапке(tr, h1) || tr.querySelector('table, tr')) return;
      var c = [].filter.call(tr.children, function (x) {
        return x.tagName === 'TD' || x.tagName === 'TH' || /^(?:cell|gridcell|rowheader|columnheader)$/.test(x.getAttribute('role') || '');
      });
      if (c.length !== 2 || (c[0].tagName === 'TH' && c[1].tagName === 'TH') || c[1].getAttribute('role') === 'columnheader') return;
      add(плоско(c[0]), плоско(c[1]));
    });
  }
  // Строки «Имя: значение» и «Имя ……… значение» одним текстом, или «имя» и «значение» двумя соседними частями.
  var ДВОЕТ = /^([^:]{2,50}):\s*(\S.{0,199})$/;
  var ТОЧКИ = /^(.{2,60}?)\s*(?:\.{3,}|…+|·{3,}|_{3,}|-{4,})\s*(\S.{0,199})$/;
  var ПУСТАЯ_ЧАСТЬ = /^[\s.…·_:—–-]*$/;
  function строкиВ(блок, add) {
    var els = [блок].concat([].slice.call(блок.querySelectorAll('*'), 0, 3000)), канд = [];
    els.forEach(function (e) {
      if (канд.length > 400 || /^(SCRIPT|STYLE|SVG|BUTTON|SELECT|OPTION|INPUT|TEXTAREA|NOSCRIPT|IMG|TABLE|THEAD|TBODY|TR|DL)$/i.test(e.tagName)) return;
      var всего = норм(e.textContent).length;
      if (всего < 3 || всего > 300) return;
      var части = [], текстом = [];
      [].forEach.call(e.childNodes, function (c) {
        if (c.nodeType === 3) {
          var t = норм(c.nodeValue);
          if (t && !ПУСТАЯ_ЧАСТЬ.test(t)) { части.push(t); текстом.push(t); }
        } else if (c.nodeType === 1 && !/^(SCRIPT|STYLE|SVG|BUTTON|NOSCRIPT)$/i.test(c.tagName)) {
          var t2 = плоско(c);
          if (t2 && !ПУСТАЯ_ЧАСТЬ.test(t2)) части.push(t2);
        }
      });
      var пары = [];
      if (части.length === 2 && !ДВОЕТ.test(части[0]) && !ДВОЕТ.test(части[1])) пары.push(части);
      else текстом.forEach(function (t) { var m = ДВОЕТ.exec(t) || ТОЧКИ.exec(t); if (m) пары.push([m[1], m[2]]); });
      пары = пары.filter(function (п) { return годнаяПара(чистИмя(п[0]), чистЗн(п[1])); });
      if (пары.length) канд.push({ e: e, пары: пары });
    });
    // строка не содержит другую строку: берём самые глубокие (иначе обёртка двух строк склеит их в одну пару)
    канд.forEach(function (к) {
      for (var i = 0; i < канд.length; i++) if (канд[i] !== к && к.e.contains(канд[i].e)) return;
      к.пары.forEach(function (п) { add(п[0], п[1]); });
    });
  }
  // Блок под заголовком: сначала соседи после него до следующего заголовка; там пусто (заголовок — вкладка) — от
  // заголовка вверх до первой обёртки, где есть ещё что-то, нет строк — ещё на уровень выше.
  function блокПосле(el, add) {
    var упр = ближ(el, '[aria-controls]', 3), панель = упр && document.getElementById(упр.getAttribute('aria-controls'));
    if (панель) { строкиВ(панель, add); return; }
    var з = el, соседи = [], найдено = 0;
    for (var k0 = 0; k0 < 3 && з && !з.nextElementSibling && з.parentElement && з.parentElement !== document.body; k0++) з = з.parentElement;
    for (var s = з && з.nextElementSibling; s && соседи.length < 12; s = s.nextElementSibling) {
      if (/^H[1-6]$/.test(s.tagName) || (соседи.length && s.firstElementChild && /^H[1-6]$/.test(s.firstElementChild.tagName))) break;
      соседи.push(s);
    }
    соседи.forEach(function (с) { строкиВ(с, function () { найдено++; return add.apply(null, arguments); }); });
    if (найдено || соседи.some(function (с) { return /^(DL|TABLE)$/.test(с.tagName) || с.querySelector('dt, tr'); })) return;   // dl и таблицы — свои сборщики
    var база = норм(el.textContent).length, p = el, сверх = 0;
    for (var k = 0; k < 8 && p && p.parentElement && p.parentElement !== document.body; k++) {
      p = p.parentElement;
      var длина = норм(p.textContent).length;
      if (длина <= база + 30) continue;
      if (длина > 40000) return;
      var до = 0, счёт = function () { до++; return add.apply(null, arguments); };
      строкиВ(p, счёт);
      if (до >= 2 || ++сверх >= 3) return;
    }
  }
  var ЗАГ_ХАР = /^(?:все |основные |общие |технические |подробные |полные )?(?:характеристик[а-яё]*(?: и описание| товара)?|технические данные|параметры(?: товара)?|спецификаци[а-яё]*|о товаре|описание и характеристики)\s*:?$/i;
  function парыПодЗаголовком(add, h1) {
    var заголовки = [], w = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT, null);
    for (var n = w.nextNode(); n && заголовки.length < 12; n = w.nextNode()) {
      var t = норм(n.nodeValue), el = n.parentElement;
      if (t && t.length <= 50 && ЗАГ_ХАР.test(t) && el && заголовки.indexOf(el) < 0 && !вШапке(el, h1)) заголовки.push(el);
    }
    заголовки.forEach(function (el) { блокПосле(el, add); });
    // блоки с «характеристиками» в классе или id — только внешние
    var блоки = [].slice.call(document.querySelectorAll('[class*="haracterist"], [class*="harakterist"], [class*="xarakterist"], [class*="pecification"], [id*="haracterist"], [id*="pecification"]'), 0, 200);
    блоки.filter(function (b) {
      for (var i = 0; i < блоки.length; i++) if (блоки[i] !== b && блоки[i].contains(b)) return false;
      return !вШапке(b, h1) && норм(b.textContent).length <= 40000;
    }).slice(0, 10).forEach(function (b) { строкиВ(b, add); });
  }
  function парыМикро(add) {
    [].forEach.call(document.querySelectorAll('[itemprop="additionalProperty"]'), function (e) {
      add(атр(e.querySelector('[itemprop="name"]')), атр(e.querySelector('[itemprop="value"]')));
    });
  }
  // Встроенный JSON (данные карточки в <script> и data-state): пары имя/значение под ключами вроде characteristics,
  // options, specifications; имя — по-русски (так отсекаются служебные настройки страницы).
  var КЛЮЧИ_ХАР = /charact|option|specif|propert|attribute|feature|harakter|xarakter/i;
  function значениеJson(v) {
    if (typeof v === 'string' || typeof v === 'number') return String(v);
    if (Array.isArray(v)) return v.map(значениеJson).filter(Boolean).join(', ');
    if (v && typeof v === 'object') return значениеJson(v.text !== undefined ? v.text : v.value !== undefined ? v.value : v.name !== undefined ? v.name : '');
    return '';
  }
  function парыJson(add) {
    var счёт = { n: 0 }, бюджет = 3000000;
    function обойти(o, г, внутри) {
      if (счёт.n++ > 40000 || г > 16 || !o || typeof o !== 'object') return;
      if (Array.isArray(o)) { for (var i = 0; i < o.length && i < 500; i++) обойти(o[i], г + 1, внутри); return; }
      if (внутри) {
        var и = [o.name, o.title, o.label, o.charcName, o.key].filter(function (x) { return typeof x === 'string' && /[а-яё]/i.test(x); })[0];
        var з = o.value !== undefined ? o.value : o.values !== undefined ? o.values : o.text;
        var зс = и && з !== undefined && typeof з !== 'boolean' ? значениеJson(з) : '';
        if (зс && !/^[a-z_]+$/.test(зс)) add(и, зс);   // «popular», «msk» — коды настроек, не значения
      }
      for (var k in o) if (Object.prototype.hasOwnProperty.call(o, k) && o[k] && typeof o[k] === 'object') обойти(o[k], г + 1, внутри || КЛЮЧИ_ХАР.test(k));
    }
    function разобрать(s) {
      if (!s || s.length < 30 || s.length > 2000000 || (бюджет -= s.length) < 0 || !/charact|option|specif|харак/i.test(s)) return;
      var a = s.search(/[{\[]/);
      if (a < 0) return;
      var д = тихо(function () { return JSON.parse(s.slice(a)); }, null);
      if (!д) { var b = Math.max(s.lastIndexOf('}'), s.lastIndexOf(']')); д = b > a ? тихо(function () { return JSON.parse(s.slice(a, b + 1)); }, null) : null; }
      if (д) обойти(д, 0, false);
    }
    [].forEach.call(document.querySelectorAll('script:not([src])'), function (s) {
      var тип = String(s.getAttribute('type') || '').toLowerCase();
      if ((!тип || /json|javascript/.test(тип)) && тип.indexOf('ld+json') < 0) разобрать(s.textContent);
    });
    [].forEach.call(document.querySelectorAll('[data-state], [data-props], [data-json]'), function (e) {
      разобрать(e.getAttribute('data-state') || e.getAttribute('data-props') || e.getAttribute('data-json') || '');
    });
  }

  // Цена у товара: от заголовка вверх до первого блока с ценами; рассрочка, бонусы, доставка, «за м²» — не цена товара.
  // 07.12, первый живой поиск: ВсеИнструменты «от 885 ₽» (рассрочка без слова «мес»), Озон «Покупайте за 1 ₽» (акция) — тоже мимо.
  var НЕ_ЦЕНА = /мес(?:яц)?(?![а-яё])|×|(?:^|\s)[xх]\s?\d|платеж|частями|сплит|рассрочк|кредит|бонус|балл|кешб|кэшб|cashback|выгод|скидк|эконом|доставк|самовывоз|^\s*от\s+\d|покупайте|за\s+1\s*₽/i;
  var ЗА_ЕДИНИЦУ = /₽\s*\/|руб\.?\s*\/|\/\s*(?:шт|м|кг|г|л|уп|м²|м2|м³|пог|рул|лист)(?![а-яё])|за\s+(?:1\s+)?(?:шт|м|кг|л|уп|лист|рулон|м²)(?![а-яё])/i;
  var СТАРАЯ_КЛАСС = /(?:^|[-_\s])(?:old|crossed|strike|through|was|prev|before)(?:[-_\s]|$)|oldprice|old-price|price-old|priceold|price_old/i;
  function зачёркнута(el) {
    for (var k = 0, e = el; e && k < 4 && e !== document.body; k++, e = e.parentElement) {
      if (/^(S|DEL|STRIKE)$/.test(e.tagName) || (k < 2 && СТАРАЯ_КЛАСС.test(String(e.getAttribute('class') || '')))) return true;
      var ст = тихо(function () { return getComputedStyle(e); }, null);
      if (ст && /line-through/.test((ст.textDecorationLine || '') + ' ' + (ст.textDecoration || ''))) return true;
    }
    return false;
  }
  function цены(h1) {
    // искать от заголовка: первый предок, в тексте которого есть цена (вся страница — только если так не нашлось)
    var корень = null;
    for (var e0 = h1 && h1.parentElement, k0 = 0; e0 && e0 !== document.body && k0 < 10 && !корень; e0 = e0.parentElement, k0++) if (PRICE.test(e0.textContent || '')) корень = e0;
    var свои = function (r) { return priceEls(r).filter(function (e) { return !вШапке(e, h1); }); };
    var все = корень ? свои(корень) : [];
    if (!все.filter(виден).length) все = свои(document.body);
    var видимые = все.filter(виден);
    if (видимые.length) все = видимые;   // видимых нет (окно без раскладки) — какие есть
    if (!все.length) return { цена: 0, старая: 0 };
    var блок = null;
    for (var el = h1 && h1.parentElement, k = 0; el && k < 10 && !блок; el = el.parentElement, k++) {
      var в = все.filter(function (p) { return el.contains(p); });
      if (в.length) блок = в;
    }
    блок = (блок || все).slice(0, 8);
    var обычные = [], старые = [], единичные = [];
    блок.forEach(function (e) {
      var т = txt(e), m = т.match(PRICE), n = m ? число(m[0].replace(/[^\d.,\s  ]/g, '').replace(/[.,]$/, '')) : 0;
      if (!(n > 0)) return;
      // «1 148 ₽» + «× 4 платежа», «459 ₽» + «/мес», «/шт» — соседним элементом; отдельный блок «Выгода 610 ₽» — не сосед
      var сосед = txt(e.nextElementSibling);
      сосед = сосед.length <= 20 && /^(?:[×xх]\s*\d|\/|в\s*мес|мес|за\s|платеж)/i.test(сосед) ? сосед : '';
      var род = e.parentElement && txt(e.parentElement);
      // родитель — только если цена в нём одна («459 ₽ /мес»); в общем блоке «27 690 ₽ · 4 платежа по 6 923 ₽» — не судим по соседям
      var ценВРод = род ? (род.match(new RegExp(PRICE.source, 'gi')) || []).length : 0;
      if (НЕ_ЦЕНА.test(т + ' ' + сосед) || (род && род.length <= 50 && ценВРод <= 1 && НЕ_ЦЕНА.test(род))) return;
      if (зачёркнута(e)) старые.push(n);
      else if (ЗА_ЕДИНИЦУ.test(т + ' ' + сосед)) единичные.push(n);
      else обычные.push(n);
    });
    if (!обычные.length) обычные = единичные;
    var цена = обычные.length ? Math.min.apply(null, обычные) : старые.length ? Math.min.apply(null, старые) : 0;
    var выше = старые.filter(function (n) { return n > цена; });
    var старая = выше.length ? Math.max.apply(null, выше) : 0;
    if (!старая) {   // зачёркнутой нет, а у товара две цены (с картой и без) — бо́льшая «старая»
      var разные = обычные.filter(function (n, i) { return обычные.indexOf(n) === i; });
      if (разные.length === 2 && Math.max.apply(null, разные) <= цена * 3) старая = Math.max.apply(null, разные);
    }
    return { цена: цена, старая: старая };
  }

  // Звёзды отзыва: подпись «Оценка 5 из 5», data-rating, ★/☆, значки звёзд с «active/fill» в классе, ширина «80%».
  function звёзды(el) {
    var mm, i, c, подписи = [el].concat([].slice.call(el.querySelectorAll('[aria-label], [title], [data-rating], [data-rate], [data-score], [data-stars], [itemprop="ratingValue"]'), 0, 40));
    for (i = 0; i < подписи.length; i++) {
      c = подписи[i];
      var s = (c.getAttribute('aria-label') || '') + ' ' + (c.getAttribute('title') || '');
      mm = s.match(/([1-5](?:[.,]\d)?)\s*(?:из\s*5|\/\s*5|зв[её]зд|★)|(?:оценк[а-яё]*|рейтинг)\s*:?\s*([1-5](?:[.,]\d)?)(?![\d.,])/i);
      if (mm) return число(mm[1] || mm[2]);
      var d = c.getAttribute('data-rating') || c.getAttribute('data-rate') || c.getAttribute('data-score') || c.getAttribute('data-stars')
        || (c.getAttribute('itemprop') === 'ratingValue' ? (c.getAttribute('content') || c.textContent) : '');
      if (d && число(d) >= 1 && число(d) <= 5) return число(d);
    }
    var t = el.textContent || '', полных = (t.match(/★/g) || []).length, пустых = (t.match(/☆/g) || []).length;
    if (полных >= 1 && полных <= 5 && полных + пустых <= 5) return полных;
    var значки = [].filter.call(el.querySelectorAll('[class*="star"], [class*="Star"]'), function (e) { return !e.querySelector('[class*="star"], [class*="Star"]'); });
    if (значки.length >= 3 && значки.length <= 10) {
      var полные = значки.filter(function (e) { return /active|fill|full|checked|selected|(?:^|[-_\s])on(?:[-_\s]|$)/i.test(String(e.getAttribute('class') || '')) && !/empty|half/i.test(String(e.getAttribute('class') || '')); }).length;
      if (полные) return Math.min(5, полные);
    }
    var ш = el.querySelector('[class*="star"][style*="width"], [class*="rating"][style*="width"], [class*="Star"][style*="width"], [class*="Rating"][style*="width"]');
    mm = ш && String(ш.getAttribute('style')).match(/width\s*:\s*(\d+(?:\.\d+)?)%/);
    if (mm) return Math.round(число(mm[1]) / 20);
    mm = норм(t).match(/(?:оценк[а-яё]*|рейтинг)\s*:?\s*([1-5])(?![\d.,])|([1-5])\s*из\s*5(?![\d.,])/i);
    return mm ? число(mm[1] || mm[2]) : 0;
  }
  var ОТЗ_СЛОВА = /достоинств|недостат|комментари|опыт использования|отзыв покупател/i;
  var МЕСЯЦЫ = { янв: 0, фев: 1, мар: 2, апр: 3, мая: 4, май: 4, июн: 5, июл: 6, авг: 7, сен: 8, окт: 9, ноя: 10, дек: 11 };
  var ДАТА = /(\d{1,2})\s+(янв|фев|мар|апр|ма[йя]|июн|июл|авг|сен|окт|ноя|дек)[а-яё]*\.?(?:\s+(\d{4}))?|(\d{1,2})\.(\d{1,2})\.(\d{2,4})|(сегодня|вчера)|(\d+)\s+(дн[а-яё]*|день|недел[а-яё]*|месяц[а-яё]*)\s+назад/i;
  function когда(t) {
    var m = ДАТА.exec(t), сейчас = Date.now();
    if (!m) return 0;
    if (m[1]) {
      var d = new Date(m[3] ? +m[3] : new Date().getFullYear(), МЕСЯЦЫ[m[2].toLowerCase()], +m[1]).getTime();
      return !m[3] && d > сейчас + 864e5 ? new Date(new Date().getFullYear() - 1, МЕСЯЦЫ[m[2].toLowerCase()], +m[1]).getTime() : d;
    }
    if (m[4]) { var y = +m[6]; return new Date(y < 100 ? y + 2000 : y, +m[5] - 1, +m[4]).getTime(); }
    if (m[7]) return сейчас - (/вчера/i.test(m[7]) ? 864e5 : 0);
    var ед = m[9].toLowerCase();
    return сейчас - +m[8] * (ед.charAt(0) === 'д' ? 864e5 : ед.charAt(0) === 'н' ? 7 * 864e5 : 30 * 864e5);
  }
  function похожНаОтзыв(c) {
    var t = c.textContent || '', l = норм(t).length;
    return l >= 25 && l <= 4000 && (ОТЗ_СЛОВА.test(t) || ДАТА.test(t) || звёзды(c) > 0);
  }
  // Список отзывов — родитель, у которого больше всего детей «как отзыв» (звёзды, дата, «Достоинства»); при равенстве — внешний.
  var КНОПКИ_ОТЗ = /^(?:полезно|нравится|не нравится|ответить|пожаловаться|показать (?:полностью|ещё|еще)|читать (?:полностью|далее)|ещё|еще|да|нет)?\s*\d*$/i;
  function отзывыDOM(h1) {
    var кандидаты = [];
    function доб(e) { if (e && e !== document.body && e.children && e.children.length >= 2 && кандидаты.indexOf(e) < 0 && !вШапке(e, h1)) кандидаты.push(e); }
    заголовкиОтзывов(h1).forEach(function (з) {
      var база = норм(з.textContent).length, p = з;
      for (var k = 0; k < 6 && p.parentElement && p.parentElement !== document.body; k++) { p = p.parentElement; if (норм(p.textContent).length > база + 100) break; }
      доб(p);
      [].slice.call(p.querySelectorAll('*'), 0, 1500).forEach(доб);
    });
    var семена = [].slice.call(document.querySelectorAll('[itemprop="review"], [class*="review"], [class*="Review"], [class*="feedback"], [class*="Feedback"], [class*="otzyv"], [class*="comment"]'), 0, 300);
    var w = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT, null);
    for (var n = w.nextNode(); n && семена.length < 400; n = w.nextNode()) if (n.nodeValue.length < 40 && ОТЗ_СЛОВА.test(n.nodeValue) && n.parentElement) семена.push(n.parentElement);
    семена.forEach(function (с) { for (var k = 0, e = с; e && k < 6; k++, e = e.parentElement) доб(e); });
    var лучший = null, счёт = 0;
    кандидаты.slice(0, 800).forEach(function (L) {
      var n = 0;
      for (var i = 0; i < L.children.length && i < 60; i++) if (похожНаОтзыв(L.children[i])) n++;
      if (n > счёт || (n === счёт && n && L.contains(лучший))) { лучший = L; счёт = n; }
    });
    if (счёт < 2) return [];
    var список = [].filter.call(лучший.children, похожНаОтзыв).slice(0, 40).map(function (c, i) {
      var т = строки(видТекст(c)).filter(function (l) { return !КНОПКИ_ОТЗ.test(l); }).join(' ');
      return { звёзды: звёзды(c), текст: т.slice(0, 300), к: когда(c.textContent || ''), i: i };
    }).filter(function (о) { return о.текст; });
    if (список.filter(function (о) { return о.к; }).length >= 2) список.sort(function (a, b) { return (b.к - a.к) || (a.i - b.i); });
    return список;
  }

  // Строки основного текста: без шапки, подвала и меню, без повторов; окна (WB открывает характеристики окном) — тоже.
  function строкиСтраницы(h1) {
    var корень = document.querySelector('main, [role="main"]');
    if (!корень || (h1 && !корень.contains(h1)) || норм(корень.textContent).length < 200) корень = document.body;
    var чужие = {};
    [].forEach.call(document.querySelectorAll(ШАПКА), function (e) {
      if (вШапке(e, h1) && корень.contains(e)) строки(видТекст(e)).forEach(function (l) { чужие[l.toLowerCase()] = 1; });
    });
    var текст = видТекст(корень);
    if (корень !== document.body) [].forEach.call(document.querySelectorAll('[role="dialog"], dialog[open], [aria-modal="true"]'), function (d) { if (!корень.contains(d)) текст += '\n' + видТекст(d); });
    var было = {}, out = [];
    строки(текст).forEach(function (l) {
      var к = l.toLowerCase();
      if (чужие[к] || было[к] || (l.length < 2 && !/\d/.test(l))) return;
      было[к] = 1;
      out.push(l);
    });
    return out;
  }
  function описаниеТовара(h1, ld) {
    var лучшее = '';
    [].forEach.call(document.querySelectorAll('[itemprop="description"], [id*="escription"], [class*="escription"], [id*="opisanie"], [class*="opisanie"]'), function (e) {
      if (e.tagName === 'META' || (h1 && e.contains(h1)) || вШапке(e, h1)) return;
      var t = видТекст(e);
      if (норм(t).length < 40) t = плоско(e);
      if (норм(t).length > норм(лучшее).length && t.length <= 30000) лучшее = t;
    });
    if (норм(лучшее).length < 40) {   // под заголовком «Описание»
      var w = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT, null);
      for (var n = w.nextNode(); n; n = w.nextNode()) {
        var t0 = норм(n.nodeValue), el = n.parentElement;
        if (!t0 || t0.length > 30 || !/^(?:описание(?: товара)?|о товаре)\s*:?$/i.test(t0) || !el || вШапке(el, h1)) continue;
        for (var k = 0, p = el; k < 5 && p.parentElement && p.parentElement !== document.body; k++) {
          p = p.parentElement;
          var т = видТекст(p);
          if (норм(т).length > t0.length + 40) { лучшее = т.replace(t0, ''); break; }
        }
        if (норм(лучшее).length >= 40) break;
      }
    }
    if (норм(лучшее).length < 40) лучшее = (ld && typeof ld.description === 'string' && ld.description) || атр(document.querySelector('meta[property="og:description"]')) || атр(document.querySelector('meta[name="description"]')) || '';
    return строки(лучшее).join('\n');
  }
  function продавецТовара(строкиТекста, ld) {
    var имя = '', рядом = '';
    [].some.call(document.querySelectorAll('a[href]'), function (a) {
      var h = String(a.getAttribute('href') || '');
      if (!/\/sellers?\/|\/business--|\/shop--|[?&]seller(?:_?id)?=/i.test(h)) return false;
      var т = txt(a);
      if (т.length < 2 || т.length > 60 || /^(?:перейти|в магазин|все товары|магазин|подписаться|продав[её]ц)/i.test(т)) return false;
      имя = т;
      for (var k = 0, e = a; e && k < 4; k++, e = e.parentElement) if (txt(e).length <= 200) рядом = txt(e);
      return true;
    });
    if (!имя) {
      for (var i = 0; i < строкиТекста.length && !имя; i++) {
        var m = строкиТекста[i].match(/^(?:продав[её]ц|магазин(?![а-яё])|поставщик)\s*:?\s*(.*)$/i);
        if (!m) continue;
        var ост = m[1] || строкиТекста[i + 1] || '';
        имя = норм(ост.split(/\s*(?:[,·•|(]|рейтинг|оценка|\d[.,]\d)/i)[0]);
        рядом = строкиТекста[i] + ' ' + (m[1] ? '' : строкиТекста[i + 1] || '') + ' ' + (строкиТекста[i + 2] || '').slice(0, 60);
        if (имя.length < 2 || имя.length > 60) имя = '';
      }
    }
    if (!имя && ld) имя = ldСтрока(первый(ld.offers) && первый(ld.offers).seller);
    var r = рядом.match(/(?:^|[^\d.,])([1-5][.,]\d{1,2})(?![\d.,]|\s*(?:₽|руб|%|кг|л(?![а-яё])|м(?![а-яё])|см|мм))/);
    return { имя: имя.slice(0, 80), рейтинг: r ? число(r[1]) : 0 };
  }
  function доставкаТовара(строкиТекста) {
    var есть = строкиТекста.filter(function (l) {
      return l.length <= 120 && /доставк|доставим|доставят|самовывоз|курьер|привез[её]м|привезут|пункт[а-яё]* выдачи|постамат|забрать|получить (?:завтра|сегодня|\d)/i.test(l);
    });
    var когда = есть.filter(function (l) { return /завтра|сегодня|послезавтра|\d+\s*(?:дн|час|мин)|\d{1,2}\s+(?:янв|фев|мар|апр|ма[йя]|июн|июл|авг|сен|окт|ноя|дек)|бесплатн|₽/i.test(l); });
    return (когда.length ? когда : есть).slice(0, 2).join(' · ').slice(0, 160);
  }
  function наличиеТовара(строкиТекста, ld) {
    var НЕТ = /нет в наличии|нет на складе|товар закончился|закончил[а-яё]*|распродан[а-яё]*|раскупили|снят с продажи|недоступ[а-яё]* для (?:заказа|покупки)|уведомить о поступлении/i;
    var ЕСТЬ = /(?:осталось|остался|осталась)\s+(?:всего\s+)?(?:мало|\d+\s*(?:шт[а-яё.]*)?)|в наличии(?:\s+(?:в|на)\s+[^,.;]{1,40}|\s*:?\s*\d+\s*шт[а-яё.]*)?|под заказ[^,.;]{0,30}|ожидается[^,.;]{0,30}|в \d+ магазин[а-яё]*|на складе[^,.;]{0,30}/i;
    for (var i = 0; i < строкиТекста.length; i++) {
      var l = строкиТекста[i];
      if (l.length > 160) continue;
      var m = l.match(НЕТ) || l.match(ЕСТЬ);
      if (m) return норм(m[0]).slice(0, 80);
    }
    var д = ld && первый(ld.offers) && String(первый(ld.offers).availability || '');
    return /InStock|LimitedAvailability|OnlineOnly/i.test(д) ? 'в наличии' : /OutOfStock|SoldOut|Discontinued/i.test(д) ? 'нет в наличии' : /PreOrder|BackOrder/i.test(д) ? 'под заказ' : '';
  }
  function рейтингТовара(текст, ld) {
    var ар = ld && первый(ld.aggregateRating), ag = document.querySelector('[itemprop="aggregateRating"]');
    var р = ар ? число(ар.ratingValue) : 0, о = ар ? число(ар.reviewCount || ар.ratingCount) : 0;
    if (!р) р = число(атр((ag || document).querySelector('[itemprop="ratingValue"]')));
    if (!о) о = число(атр((ag || document).querySelector('[itemprop="reviewCount"]')) || атр((ag || document).querySelector('[itemprop="ratingCount"]')));
    if (!(р > 0 && р <= 5)) {
      var m = текст.match(/([1-5][.,]\d{1,2})\s*(?:★|\/\s*5|из\s*5)|(?:рейтинг|оценка)\s*:?\s*([1-5][.,]\d{1,2})|★\s*([1-5][.,]\d{1,2})|(?:^|[^\d.,])([1-5][.,]\d)\s*[·•|]?\s*\d{1,3}(?:[\s  ]\d{3})*\s*(?:отзыв|оценк)/i);
      р = m ? число(m[1] || m[2] || m[3] || m[4]) : 0;
    }
    if (!о) {
      var н = текст.match(/(?:^|[^\d.,])(\d{1,3}(?:[\s  ]\d{3})+|\d+)\s*отзыв/i) || текст.match(/отзыв[а-яё]*\s*\(?\s*(\d{1,3}(?:[\s  ]\d{3})+|\d+)(?![\d.,])/i)
        || текст.match(/(?:^|[^\d.,])(\d{1,3}(?:[\s  ]\d{3})+|\d+)\s*оцен(?:ок|ки|ка)/i);
      о = н ? число(н[1]) : 0;
    }
    return { рейтинг: р > 0 && р <= 5 ? Math.round(р * 100) / 100 : 0, отзывов: Math.max(0, Math.round(о)) };
  }
  // Цена, которую страница говорит о себе: JSON-LD offers, meta itemprop / product:price, «купить за 25 952 ₽» в <title>.
  function опорная(ld, title) {
    var оф = ld ? первый(ld.offers) || {} : {};
    var n = число(оф.price || оф.lowPrice);
    if (n > 0) return n;
    var m = document.querySelector('meta[itemprop="price"][content], meta[property="product:price:amount"][content], meta[property="og:price:amount"][content]');
    n = m ? число(m.getAttribute('content')) : 0;
    if (n > 0) return n;
    var т = String(title || '').match(/(?:купить|цена)\s+(?:за|от)?\s*(\d[\d\s  ]{1,12})\s*(?:₽|руб)/i);
    return т && !/от\s*\d/i.test(т[0]) ? число(т[1]) : 0;
  }
  // ── v5: свои страницы отзывов и характеристик ──
  // Ссылка той же площадки, не «оставить отзыв» и не отзывы о магазине; от адреса товара (/product/x-123/reviews/) или с его
  // номером (/catalog/123/feedbacks) — чтобы не взять отзывы «похожих товаров».
  var ОТЗ_ССЫЛКА = /отзыв|review|feedback|otzyv|otziv|opinion/i;
  var ХАР_ССЫЛКА = /характеристик|specification|propert|harakter|xarakter|(?:^|\/)specs?(?:\/|$)/i;
  var НЕ_ССЫЛКА = /оставить|написать|добавить|оценить|ответить|о магазине|о компании|о продавце|вопрос|write|add[-_]|new[-_]|create|question|seller|shop[-_]?review/i;
  function номерТовара(путь) { var m = String(путь).match(/\d{5,}/g); return m ? m[m.length - 1] : ''; }
  function своиСтраницы(h1) {
    var база = location.pathname.replace(/\/detail\.aspx$/i, '').replace(/\/+$/, ''), ид = номерТовара(location.pathname);
    var лучшие = { отзывы: null, хар: null };
    тихо(function () {
      [].forEach.call(document.querySelectorAll('a[href]'), function (a) {
        var h = String(a.getAttribute('href') || '').trim();
        if (!h || h.charAt(0) === '#' || /^javascript:/i.test(h)) return;
        var u; try { u = new URL(h, location.href); } catch (e) { return; }
        if (u.origin !== location.origin || (u.pathname === location.pathname && u.search === location.search) || вШапке(a, h1)) return;
        var т = норм(txt(a) || a.getAttribute('aria-label') || a.getAttribute('title') || '').slice(0, 80), п = u.pathname + u.search;
        if (т.length > 60 || НЕ_ССЫЛКА.test(т + ' ' + п)) return;
        var свой = база.length > 1 && u.pathname.indexOf(база + '/') === 0, сНомером = !!ид && п.indexOf(ид) >= 0;
        if (!свой && !сНомером) return;
        var вид = ОТЗ_ССЫЛКА.test(т) || ОТЗ_ССЫЛКА.test(п) ? 'отзывы' : ХАР_ССЫЛКА.test(т) || ХАР_ССЫЛКА.test(п) ? 'хар' : '';
        if (!вид) return;
        var вес = (свой ? 2 : 0) + ((вид === 'отзывы' ? ОТЗ_ССЫЛКА : ХАР_ССЫЛКА).test(п) ? 1 : 0);
        if (!лучшие[вид] || вес > лучшие[вид].в) лучшие[вид] = { u: u.href.split('#')[0], в: вес };
      });
    });
    var out = { отзывы: лучшие.отзывы ? лучшие.отзывы.u : '', хар: лучшие.хар ? лучшие.хар.u : '' };
    // ссылки на странице не нашлось (кнопка без адреса, ещё не дорисовано) — адрес, который площадка даёт этим страницам
    var хост = location.hostname, m;
    if (/(?:^|\.)ozon\.ru$/.test(хост) && (m = /^\/product\/[^\/]+/.exec(location.pathname))) out.отзывы = out.отзывы || location.origin + m[0] + '/reviews/';
    else if (/(?:^|\.)wildberries\.ru$/.test(хост) && (m = /\/catalog\/(\d+)/.exec(location.pathname))) out.отзывы = out.отзывы || location.origin + '/catalog/' + m[1] + '/feedbacks';
    else if (/(?:^|\.)citilink\.ru$/.test(хост) && (m = /^\/product\/[^\/]+/.exec(location.pathname))) {
      out.отзывы = out.отзывы || location.origin + m[0] + '/otzyvy/';
      out.хар = out.хар || location.origin + m[0] + '/properties/';
    }
    if (out.отзывы === location.href.split('#')[0]) out.отзывы = '';
    if (out.хар === location.href.split('#')[0]) out.хар = '';
    return out;
  }
  // Вкладка или кнопка «Отзывы» на этой же странице (ссылки на другую страницу — своиСтраницы()). Уже открыта — к ней прокрутить.
  function reviews() {
    if (!document.body) return '';
    var h1 = тихо(главныйH1, null), w = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT, null);
    for (var n = w.nextNode(); n; n = w.nextNode()) {
      var t = норм(n.nodeValue), el = n.parentElement;
      if (!t || t.length > 50 || !el || /^(SCRIPT|STYLE|NOSCRIPT|TEMPLATE|OPTION)$/.test(el.tagName)) continue;
      var весь = норм(el.textContent);
      if (весь.length > 60) весь = t;
      if (!(РАСКРЫТЬ[4].test(весь) || РАСКРЫТЬ[4].test(t))) continue;
      var c = кнопкаДля(el);
      if (!c || вШапке(c, h1)) continue;
      if (c.getAttribute('aria-selected') === 'true' || c.getAttribute('aria-expanded') === 'true') { тихо(function () { c.scrollIntoView(); }); return 'открыто'; }
      if (!можноЖать(c, h1)) continue;
      нажатые.push(c);
      try { нажать(c); } catch (e) { continue; }
      тихо(function () { c.scrollIntoView(); });
      return 'нажал';
    }
    return '';
  }

  // ── v5: WB — характеристики и отзывы из файлов карточки. Страница WB дорисовывает их окном и по прокрутке, а карточку
  // (card.json) берёт с того же сервера, что и картинки товара: basket-NN.wbbasket.ru/volV/partP/<номер>/… Отзывы —
  // feedbacks1/2.wb.ru по общему номеру карточки (imt_id). Запросы — в фоне, extract() берёт, что успело прийти.
  var вб = { номер: '', хар: [], описание: '', отзывы: [], рейтинг: 0, отзывов: 0, api: null, апиНомер: '', imt: 0 };
  // v6 (08.12, живой поиск монитора: у всех WB — заголовок из окна, 0 характеристик, «отзывы» — соседние товары, продавец «11 декабря»,
  // «нет в наличии»): страница товара не дорисовалась. Данные карточки WB отдаёт сам (card.wb.ru/cards/v…/detail) — тем, что
  // запросила страница (там её регион), иначе — сами. Оттуда: название, цена, оценка и отзывы ЭТОГО варианта, продавец и его
  // рейтинг, остаток; imt — для отзывов, если card.json не пришёл.
  function вбДеталь(nm) {
    if (вб.апиНомер === nm) return;
    // другой товар в том же окне — прежние данные не его
    if (вб.апиНомер) { вб.api = null; вб.imt = 0; вб.отзывы = []; вб.рейтинг = 0; вб.отзывов = 0; вб.хар = []; вб.описание = ''; }
    вб.апиНомер = nm;
    var все = тихо(function () { return performance.getEntriesByType('resource').map(function (e) { return e.name; }); }, []) || [];
    var своя = все.filter(function (u) { return /card\.wb\.ru\/cards\/v\d+\/detail/.test(u) && u.indexOf(nm) >= 0; })[0];
    var адреса = (своя ? [своя] : []).concat(['https://card.wb.ru/cards/v4/detail?appType=1&curr=rub&dest=-1257786&spp=30&hide_dtype=13&lang=ru&nm=' + nm,
      'https://card.wb.ru/cards/v2/detail?appType=1&curr=rub&dest=-1257786&spp=30&nm=' + nm]);
    (function следующий(i) {
      if (i >= адреса.length) return;
      вбJson(адреса[i]).then(function (д) {
        var список = д && ((д.data && д.data.products) || д.products) || [];
        var п = список.filter(function (x) { return x && String(x.id) === nm; })[0] || список[0];
        if (!п) { следующий(i + 1); return; }
        var цены = (п.sizes || []).map(function (с) { return с && с.price ? [Number(с.price.product || с.price.total) || 0, Number(с.price.basic) || 0] : null; })
          .filter(function (x) { return x && x[0] > 0; });
        var остаток = Number(п.totalQuantity);
        if (!(остаток >= 0)) остаток = (п.sizes || []).reduce(function (s, с) { return s + ((с && с.stocks) || []).reduce(function (a, x) { return a + (Number(x && x.qty) || 0); }, 0); }, 0);
        вб.api = { название: норм([п.brand, п.name].filter(Boolean).join(' ')),
          цена: цены.length ? Math.round(Math.min.apply(null, цены.map(function (x) { return x[0]; })) / 100) : Math.round((Number(п.salePriceU) || 0) / 100),
          старая: цены.length ? Math.round(Math.max.apply(null, цены.map(function (x) { return x[1]; })) / 100) : Math.round((Number(п.priceU) || 0) / 100),
          рейтинг: число(п.nmReviewRating || п.reviewRating || п.rating), отзывов: Number(п.nmFeedbacks || п.feedbacks) || 0,
          продавец: норм(п.supplier || ''), рейтингПродавца: число(п.supplierRating), остаток: остаток, свой: i === 0 && !!своя };
        if (п.root && !вб.imt) { вб.imt = Number(п.root) || 0; вбОтзывы([]); }
      });
    })(0);
  }
  // отзывы по общему номеру карточки (imt); сначала — про этот вариант (nmId), потом свежие
  function вбОтзывы(свои) {
    var nm = вбНомер(), imt = вб.imt;
    var список = свои.concat(imt ? ['https://feedbacks1.wb.ru/feedbacks/v1/' + imt, 'https://feedbacks2.wb.ru/feedbacks/v1/' + imt] : []);
    (function следующий(i) {
      if (i >= список.length || вб.отзывы.length) return;
      вбJson(список[i]).then(function (ф) {
        var все = ф && Array.isArray(ф.feedbacks) ? ф.feedbacks : [];
        if (!все.length) { следующий(i + 1); return; }
        вб.рейтинг = число(ф.valuation);
        вб.отзывов = Number(ф.feedbackCount) || все.length;
        вб.отзывы = все.map(function (x) {
          var т = [x.text, x.pros ? 'Достоинства: ' + x.pros : '', x.cons ? 'Недостатки: ' + x.cons : ''].map(норм).filter(Boolean).join(' ');
          return { звёзды: Number(x.productValuation) || 0, текст: т.slice(0, МАКС_ОТЗЫВ), к: Date.parse(x.createdDate || '') || 0, свой: String(x.nmId || '') === nm ? 1 : 0 };
        }).filter(function (о) { return о.текст.length >= 15; }).sort(function (a, b) { return (b.свой - a.свой) || (b.к - a.к); }).slice(0, МАКС_ОТЗЫВОВ);
      });
    })(0);
  }

  // v6: Озон — отзывы из данных страницы (тот же запрос, каким Озон дорисовывает блок отзывов): /api/entrypoint-api.bx/page/json/v2
  // ?url=/product/…/reviews/ → widgetStates; в них ищем отзывы по виду (текст, достоинства, недостатки, оценка), а не по названиям полей.
  var оз = { путь: '', отзывы: [], рейтинг: 0, отзывов: 0 };
  function озОтзывыИз(о, out, глубина) {
    if (!о || typeof о !== 'object' || глубина > 12 || out.length >= 60) return;
    if (Array.isArray(о)) { о.forEach(function (x) { озОтзывыИз(x, out, глубина + 1); }); return; }
    var к = о.content && typeof о.content === 'object' ? о.content : о;
    var т = [к.comment || к.text || к.reviewText || '', к.positive ? 'Достоинства: ' + к.positive : '', к.negative ? 'Недостатки: ' + к.negative : '']
      .map(function (x) { return typeof x === 'string' ? норм(x) : ''; }).filter(Boolean).join(' ');
    var звёзды = Number(к.score || к.rating || о.score || о.rating) || 0;
    if (т.length >= 15 && звёзды >= 1 && звёзды <= 5) {
      var когда = Number(о.publishedAt || о.createdAt) || Date.parse(о.publishedAt || о.createdAt || о.date || '') || 0;
      out.push({ звёзды: звёзды, текст: т.slice(0, МАКС_ОТЗЫВ), к: когда < 1e11 ? когда * 1000 : когда });
      return;
    }
    Object.keys(о).forEach(function (x) { озОтзывыИз(о[x], out, глубина + 1); });
  }
  function озЗагрузить() {
    var m = /(?:^|\.)ozon\.ru$/.test(location.hostname) && /^\/product\/[^\/]+/.exec(location.pathname);
    if (!m || оз.путь === m[0]) return;
    оз.путь = m[0];
    var u = '/api/entrypoint-api.bx/page/json/v2?url=' + encodeURIComponent(m[0] + '/reviews/');
    try {
      fetch(u, { credentials: 'include' }).then(function (r) { return r.ok ? r.json() : null; }).then(function (д) {
        var ст = (д && д.widgetStates) || {}, out = [];
        Object.keys(ст).filter(function (к) { return /review/i.test(к); }).forEach(function (к) {
          var о = ст[к];
          if (typeof о === 'string') о = тихо(function () { return JSON.parse(о); }, null);
          озОтзывыИз(о, out, 0);
          var сч = о && (о.totalItems || (о.paging && о.paging.total) || о.reviewsCount);
          if (Number(сч) > оз.отзывов) оз.отзывов = Number(сч);
        });
        var было = {};
        оз.отзывы = out.filter(function (о) { var к = о.текст.slice(0, 80).toLowerCase(); if (было[к]) return false; было[к] = 1; return true; })
          .sort(function (a, b) { return b.к - a.к; }).slice(0, МАКС_ОТЗЫВОВ);
      }).catch(function () { /* нет — останется DOM и страница отзывов */ });
    } catch (e) { /* fetch нет */ }
  }
  function вбНомер() { var m = /(?:^|\.)wildberries\.ru$/.test(location.hostname) && /\/catalog\/(\d+)/.exec(location.pathname); return m ? m[1] : ''; }
  function вбJson(u) {
    try { return fetch(u, { credentials: 'omit' }).then(function (r) { return r.ok ? r.json() : null; }).catch(function () { return null; }); }
    catch (e) { return { then: function (f) { f(null); } }; }
  }
  function вбАдреса(nm) {
    var все = тихо(function () { return performance.getEntriesByType('resource').map(function (e) { return e.name; }); }, []) || [];
    [].forEach.call(document.querySelectorAll('img[src], img[srcset], source[srcset]'), function (i) { все.push(i.getAttribute('src') || '', i.getAttribute('srcset') || ''); });
    var карта = все.filter(function (u) { return /\/info\/ru\/card\.json/.test(u) && u.indexOf('/' + nm + '/') >= 0; })[0];
    if (!карта) {
      var re = new RegExp('(https?:)?//[^\\s"\',]+?/vol\\d+/part\\d+/' + nm + '/');
      for (var i = 0; i < все.length && !карта; i++) { var m = re.exec(все[i]); if (m) карта = (m[1] ? '' : 'https:') + m[0] + 'info/ru/card.json'; }
    }
    return { карта: карта || '', отзывы: все.filter(function (u) { return /feedbacks\d*\.wb\.ru\/feedbacks\/v\d+\/\d+/.test(u); })[0] || '' };
  }
  function вбЗагрузить() {
    var nm = вбНомер();
    if (!nm || вб.номер === nm) return;
    вбДеталь(nm);
    var а = вбАдреса(nm);
    if (!а.карта) return;          // картинки ещё не пришли — попробуем при следующем extract()
    вб.номер = nm;
    вбJson(а.карта).then(function (к) {
      if (!к || typeof к !== 'object') return;
      var хар = [];
      (к.grouped_options || []).forEach(function (г) { (г && г.options || []).forEach(function (о) { if (о) хар.push([норм(о.name), норм(о.value)]); }); });
      if (!хар.length) (к.options || []).forEach(function (о) { if (о) хар.push([норм(о.name), норм(о.value)]); });
      вб.хар = хар.filter(function (п) { return п[0] && п[1]; });
      вб.описание = норм(к.description || '');
      var imt = Number(к.imt_id || к.imtId) || 0;
      if (imt && !вб.imt) вб.imt = imt;
      вбОтзывы(а.отзывы ? [а.отзывы] : []);
    });
  }

  var МАКС_ТЕКСТ = 4000, МАКС_ОТЗЫВОВ = 15, МАКС_ОТЗЫВ = 400;
  function extract() {
    if (!document.body) return JSON.stringify({ v: 7, адрес: location.href.slice(0, 500), заголовок: document.title || '', проверка: false, текст: '', длина: 0 });
    var h1 = тихо(главныйH1, null), всё = txt(document.body), t = document.title || '';
    var ld = тихо(лд, null);
    var заголовок = норм(h1 ? txt(h1) || плоско(h1) : '') || ldСтрока(ld && ld.name) || норм(t);
    var ц = тихо(function () { return цены(h1); }, { цена: 0, старая: 0 });
    // 07.12 (живой поиск): у WB блок цены взял «Вы недавно смотрели» (2 279 ₽ вместо 25 952) — сверка с ценой, которую страница
    // говорит о себе сама (schema.org, meta, «купить за N ₽» в заголовке окна): расходится втрое — верим ей.
    var оп = тихо(function () { return опорная(ld, t); }, 0);
    if (оп > 0 && (!ц.цена || ц.цена < оп / 3 || ц.цена > оп * 3)) {
      if (ц.цена && ц.цена > оп * 3) ц.старая = 0;
      ц.цена = оп;
      if (ц.старая && ц.старая <= ц.цена) ц.старая = 0;
    }
    тихо(вбЗагрузить);
    тихо(озЗагрузить);
    var апи = вб.api && вбНомер() ? вб.api : null;
    if (апи && апи.название && !h1) заголовок = апи.название;
    if (апи && апи.цена > 0) { ц.цена = апи.цена; ц.старая = апи.старая > апи.цена ? апи.старая : 0; }
    var пары = сборщикПар();
    if (вб.хар.length) вб.хар.forEach(function (п) { пары.add(п[0], п[1]); });
    [парыDl, парыТаблиц, парыПодЗаголовком, парыМикро].forEach(function (f) { тихо(function () { f(пары.add, h1); }); });
    тихо(function () { ((ld && ld.additionalProperty) || []).forEach(function (p) { if (p) пары.add(ldСтрока(p.name), значениеJson(p.value)); }); });
    тихо(function () { парыJson(пары.add); });
    var хар = пары.список;
    var строкиТекста = тихо(function () { return строкиСтраницы(h1); }, строки(всё));
    // рейтинг и число отзывов — словами в верхней части (у названия), без строк продавца: ниже — «похожие товары» со своими ★
    var верх = строкиТекста.filter(function (l) { return !/продав|магазин|поставщик/i.test(l); }).join('\n').slice(0, 4000);
    var р = тихо(function () { return рейтингТовара(верх, ld); }, { рейтинг: 0, отзывов: 0 });
    var отзывы = тихо(function () { return отзывыDOM(h1); }, []);
    if (!отзывы.length && ld && ld.review) отзывы = тихо(function () {
      return [].concat(ld.review).map(function (о) {
        return о && { звёзды: число(о.reviewRating && первый(о.reviewRating).ratingValue), текст: норм(о.reviewBody || о.description || '').slice(0, МАКС_ОТЗЫВ), к: Date.parse(о.datePublished || '') || 0 };
      }).filter(function (о) { return о && о.текст; }).sort(function (a, b) { return b.к - a.к; });
    }, []);
    // v6: «отзывы», где у большинства цена в ₽ и «оценки», — это лента похожих товаров (WB 08.12), не отзывы
    if (отзывы.length >= 2 && отзывы.filter(function (о) { return /\d\s?₽/.test(о.текст) && /оцен|отзыв|₽\s*\d/i.test(о.текст); }).length * 2 > отзывы.length) отзывы = [];
    if (вб.отзывы.length > отзывы.length) отзывы = вб.отзывы;
    if (оз.отзывы.length > отзывы.length) отзывы = оз.отзывы;
    if (!р.рейтинг && вб.рейтинг) р.рейтинг = вб.рейтинг;
    if (!р.отзывов && вб.отзывов) р.отзывов = вб.отзывов;
    if (!р.отзывов && оз.отзывов) р.отзывов = оз.отзывов;
    if (апи && апи.рейтинг) р.рейтинг = апи.рейтинг;
    if (апи && апи.отзывов) р.отзывов = апи.отзывов;
    отзывы = отзывы.slice(0, МАКС_ОТЗЫВОВ).map(function (о) { return { звёзды: Math.min(5, Math.max(0, о.звёзды || 0)), текст: о.текст }; });
    var пр = тихо(function () { return продавецТовара(строкиТекста, ld); }, { имя: '', рейтинг: 0 });
    // v6: «продавец» — дата доставки или «1 M подписчиков» (WB, Озон 08.12) — не продавец
    if (/^(\d{1,2}\s+(январ|феврал|март|апрел|ма[йя]|июн|июл|август|сентябр|октябр|ноябр|декабр)|завтра|послезавтра|сегодня)|подписчик/i.test(пр.имя || '')) пр = { имя: '', рейтинг: 0 };
    if (апи && апи.продавец) пр = { имя: апи.продавец, рейтинг: апи.рейтингПродавца || 0 };
    var доставка = тихо(function () { return доставкаТовара(строкиТекста); }, '');
    var наличие = тихо(function () { return наличиеТовара(строкиТекста, ld); }, '');
    // остаток из данных WB: есть — в наличии; ноль — «нет», только если регион страницы (её собственный запрос), а не наш запасной
    if (апи && апи.остаток > 0) наличие = 'в наличии';
    else if (апи && апи.свой && апи.остаток === 0) наличие = 'нет в наличии';
    else if (апи && /нет в наличии/i.test(наличие)) наличие = '';
    var описание = тихо(function () { return описаниеТовара(h1, ld); }, '') || вб.описание;
    var ссылки = своиСтраницы(h1);

    // Текст для Claude: название, цена, описание — потом остальное со страницы, без повторов. Характеристики и отзывы —
    // своими полями (v5): в тексте их нет, место — остальному.
    var части = [], было = {};
    function ключ(l) { return l.toLowerCase().replace(/[.…·_:]+/g, ' ').replace(/\s+/g, ' ').trim(); }
    function доб(l) { l = норм(l); var к = ключ(l); if (!к || было[к]) return; было[к] = 1; части.push(l); }
    доб('Название: ' + заголовок);
    if (ц.цена) доб('Цена: ' + руб(ц.цена) + (ц.старая ? ' (старая ' + руб(ц.старая) + ')' : ''));
    if (р.рейтинг || р.отзывов) доб('Рейтинг: ' + (р.рейтинг ? String(р.рейтинг).replace('.', ',') + ' из 5' : '—') + (р.отзывов ? ' · отзывов: ' + р.отзывов : ''));
    if (наличие) доб('Наличие: ' + наличие);
    if (доставка) доб('Доставка: ' + доставка);
    if (пр.имя) доб('Продавец: ' + пр.имя + (пр.рейтинг ? ' (рейтинг ' + String(пр.рейтинг).replace('.', ',') + ')' : ''));
    if (хар.length) доб('Характеристики: ' + хар.length + ' — полем «хар»');
    if (описание) { доб('Описание:'); доб(описание.replace(/\n/g, ' ').slice(0, 1500)); }
    if (отзывы.length) доб('Отзывы: ' + отзывы.length + ' — полем «отзывы»');
    var уже = части.join('\n').toLowerCase() + '\n' + хар.map(function (п) { return п[0] + ' ' + п[1]; }).join('\n').toLowerCase() + '\n' + описание.toLowerCase()
      + '\n' + отзывы.map(function (о) { return о.текст; }).join('\n').toLowerCase();
    var остальное = строкиТекста.filter(function (l) { return !(l.length >= 3 && уже.indexOf(l.toLowerCase()) >= 0) && !было[ключ(l)]; });
    if (остальное.length) { доб('Со страницы:'); остальное.forEach(доб); }
    var полный = части.join('\n');
    return JSON.stringify({
      v: 7, адрес: location.href.slice(0, 500), заголовок: заголовок.slice(0, 200), цена: ц.цена || 0, старая: ц.старая || 0,
      хар: хар, рейтинг: р.рейтинг, отзывов: р.отзывов, отзывы: отзывы, продавец: пр.имя, рейтингПродавца: пр.рейтинг,
      доставка: доставка, наличие: наличие, город: городНа(всё), проверка: этоПроверка(всё, h1, t),
      текст: полный.slice(0, МАКС_ТЕКСТ), длина: полный.length, ссылки: ссылки, меню: window.__podborМеню || undefined
    });
  }

  // v7 (08.12, 🔎 «Найти»): страница поисковика или каталога — видимый текст и ссылки на другие страницы с текстом вокруг. Без меню,
  // шапки и подвала, без рекламы и служебных ссылок поисковика (у Яндекса карточки организаций — оставляем). Сначала ссылки
  // содержания (длинный текст или текст вокруг), потом прочие — до 40.
  var ПОИСКОВИК = /(^|\.)(ya|yandex)\.(ru|com|by|kz|com\.tr)$|(^|\.)google\.[a-z.]+$|(^|\.)bing\.com$|(^|\.)duckduckgo\.com$/i;
  var МУСОР_ССЫЛКИ = /^(войти|вход|регистрация|корзина|меню|ещё|еще|далее|назад|вперёд|вперед|показать ещё|показать еще|все|наверх|закрыть|настройки|помощь|\d{1,3}|[<>«»←→]+)$/i;
  function ссылкаПоисковика(u) {
    var h = u.hostname.toLowerCase();
    if (/(^|\.)google\./.test(h) && u.pathname === '/url') {
      var q = u.searchParams.get('q') || u.searchParams.get('url');
      try { return q && /^https?:/.test(q) ? new URL(q) : null; } catch (e) { return null; }
    }
    if (!ПОИСКОВИК.test(h)) return u;
    if (/(^|\.)(ya|yandex)\./.test(h) && /\/(maps\/org|profile)\//.test(u.pathname)) return u;   // карточка организации: адрес, отзывы
    return null;
  }
  function links() {
    var здесь = location.href.split('#')[0], наПоиске = ПОИСКОВИК.test(location.hostname);
    var было = {}, содерж = [], прочие = [];
    [].forEach.call(document.querySelectorAll('a[href]'), function (a) {
      if (содерж.length >= 60) return;
      var u;
      try { u = new URL(a.getAttribute('href'), location.href); } catch (e) { return; }
      if (!/^https?:$/.test(u.protocol)) return;
      if (наПоиске) { u = ссылкаПоисковика(u); if (!u) return; }
      var href = u.href.split('#')[0];
      if (href === здесь || было[href]) return;
      if (ближ(a, 'nav, header, footer, [role="navigation"], [role="banner"], [role="contentinfo"]', 12)) return;
      if (разметка() && !visible(a)) return;
      var т = норм(txt(a) || a.getAttribute('aria-label') || a.getAttribute('title') || '');
      if (т.length < 3 || т.length > 200 || МУСОР_ССЫЛКИ.test(т)) return;
      if (/yabs\.|\/\/an\.yandex|doubleclick|googleadservices|adfox|\/aclk\?/i.test(href)) return;   // реклама
      было[href] = 1;
      var рядом = '';
      for (var k = 0, e = a.parentElement; e && k < 6; k++, e = e.parentElement) {
        var t = txt(e);
        if (t.length > 400) break;
        if (t.length > т.length + 15) рядом = t;
      }
      var с = { т: т, href: href.slice(0, 600), рядом: рядом.slice(0, 300) };
      (т.length >= 25 || рядом.length >= 40 ? содерж : прочие).push(с);
    });
    var текст = строки(видТекст(document.body)).join('\n');
    var t = txt(document.body);
    return JSON.stringify({ v: 7, адрес: location.href.slice(0, 500), заголовок: норм(document.title || txt(document.querySelector('h1'))).slice(0, 200),
      текст: текст.slice(0, 5000), длина: текст.length, ссылки: содерж.concat(прочие).slice(0, 40),
      проверка: этоПроверка(t, txt(document.querySelector('h1')), document.title) || /showcaptcha|captcha|challenge/i.test(location.href) });
  }

  window.__podbor = {
    v: 7,
    links: function () { return тихо(links, JSON.stringify({ v: 7, нет: 0, ссылки: [], текст: '' })); },
    prepare: function () { тихо(вбЗагрузить); тихо(озЗагрузить); return prepare(); },
    extract: extract,
    reviews: reviews,
    product: product,
    state: function () {
      var b = body(), list = cards();
      return JSON.stringify({
        путь: (location.pathname + location.search).slice(0, 300),
        адрес: location.href.slice(0, 500),
        // 403 без текста (Лемана, Маркет отсюда) — тоже проверка: на телефоне такую страницу человек хотя бы увидит.
        проверка: !list.length && (/xpvnsulc|showcaptcha|captcha|ddos-guard|__qrator|challenge/i.test(location.href)
          || /^\s*(?:HTTP\s*)?(?:403|429)\b|forbidden|access denied|доступ (?:запрещ|ограничен)/i.test(document.title)
          || /(не робот|подтвердите, что вы|проверка браузера|проверяем браузер|checking your browser|доступ ограничен|ddos-guard|пройдите проверку|подозрительн)/i.test(b)),
        пусто: !list.length && /(ничего не найдено|ничего не нашлось|ничего не нашли|по вашему запросу .{0,80}(не найдено|ничего)|нет товаров по запросу|не нашлось товаров|товары не найдены)/i.test(b),
        готово: document.readyState,
        карточки: list
      });
    },
    search: function (q) {
      var inp = searchInput();
      if (!inp) return 'нет поля';
      var set = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set;
      inp.focus();
      set.call(inp, q);
      inp.dispatchEvent(new Event('input', { bubbles: true }));
      inp.dispatchEvent(new Event('change', { bubbles: true }));
      if (inp.form) {
        try { if (inp.form.requestSubmit) inp.form.requestSubmit(); else inp.form.submit(); return 'форма'; } catch (e) { /* дальше кнопка */ }
      }
      var box = inp.parentElement;
      for (var k = 0; k < 4 && box; k++, box = box.parentElement) {
        var b = [].filter.call(box.querySelectorAll('button, [role="button"]'), function (x) {
          return x.type === 'submit' || /(найти|поиск|искать)/i.test(txt(x) + ' ' + (x.getAttribute('aria-label') || ''));
        })[0];
        if (b) { b.click(); return 'кнопка'; }
      }
      ['keydown', 'keypress', 'keyup'].forEach(function (t) {
        inp.dispatchEvent(new KeyboardEvent(t, { key: 'Enter', code: 'Enter', keyCode: 13, which: 13, bubbles: true }));
      });
      return 'enter';
    },
    template: function (q) {
      var u = location.href, вар = [encodeURIComponent(q), encodeURIComponent(q).replace(/%20/g, '+'), q, q.replace(/ /g, '+')];
      for (var i = 0; i < вар.length; i++) {
        var at = u.indexOf(вар[i]);
        if (at > 0 && /[?&=\/]/.test(u.charAt(at - 1))) return u.slice(0, at) + '{q}' + u.slice(at + вар[i].length);
      }
      try {
        var p = new URL(u);
        var найден = '';
        p.searchParams.forEach(function (v, k) { if (!найден && v.toLowerCase() === q.toLowerCase()) найден = k; });
        if (найден) { p.searchParams.set(найден, '__Q__'); return p.href.replace('__Q__', '{q}'); }
      } catch (e) { /* нет */ }
      return '';
    },
    scroll: function () { window.scrollBy(0, Math.max(800, window.innerHeight * 2)); return document.body.scrollHeight; },
    // 17.12 (Ильнур: «агент… опять не может, разберись»): кадастровую карту НСПД рисует видеокарта (canvas / WebGL) — снимок
    // «Помощника» (рисование WebView в картинку) её не видит: лист выходит белым, «🧭 снимок страницы: пусто». Здесь страница
    // сама собирает свои большие canvas в одну картинку: 2D — как есть, WebGL — в кадре сразу после своей перерисовки (её
    // вызывает resize). Итог — в window.__podborКадр: {jpg, w, h, canvas} | {нет} | {ошибка}; забрать — canvasShotResult().
    canvasShot: function (maxW) {
      window.__podborКадр = '';
      var итог = function (r) { if (!window.__podborКадр) window.__podborКадр = JSON.stringify(r); };
      try {
        var W = window.innerWidth || document.documentElement.clientWidth, H = window.innerHeight || document.documentElement.clientHeight;
        var list = [].filter.call(document.querySelectorAll('canvas'), function (c) {
          var r = c.getBoundingClientRect();
          return r.width * r.height > W * H * 0.15 && r.bottom > 0 && r.right > 0 && r.top < H && r.left < W;
        });
        if (!list.length) { итог({ нет: 'на странице нет карты (canvas)' }); return 'нет'; }
        var собрать = function () {
          var к = Math.min(1, (maxW || 1080) / W), out = document.createElement('canvas');
          out.width = Math.max(1, Math.round(W * к)); out.height = Math.max(1, Math.round(H * к));
          var g = out.getContext('2d');
          g.fillStyle = '#fff'; g.fillRect(0, 0, out.width, out.height);
          var взято = 0;
          list.forEach(function (c) {
            var r = c.getBoundingClientRect();
            try { g.drawImage(c, r.left * к, r.top * к, r.width * к, r.height * к); взято++; } catch (e) { /* чужая или пустая */ }
          });
          try {
            var px = g.getImageData(0, 0, out.width, out.height).data, первый = -1, разных = 0;
            for (var y = 0; y < 12; y++) for (var x = 0; x < 12; x++) {
              var i = ((Math.floor((y + 0.5) * out.height / 12) * out.width) + Math.floor((x + 0.5) * out.width / 12)) * 4;
              var цвет = (px[i] << 16) | (px[i + 1] << 8) | px[i + 2];
              if (первый < 0) первый = цвет; else if (цвет !== первый) разных++;
            }
            if (!разных) return { ошибка: 'пусто (карта не нарисовалась)' };
            for (var q = 0.75; q >= 0.35; q -= 0.1) {
              var d = out.toDataURL('image/jpeg', q).split(',')[1] || '';
              if (d.length <= 600000) return { jpg: d, w: out.width, h: out.height, canvas: взято };
            }
            return { ошибка: 'снимок слишком большой' };
          } catch (e) { return { ошибка: 'плитки чужого сайта — страница не даёт снять (' + ((e && e.name) || 'ошибка') + ')' }; }
        };
        // карта перерисовывается в ближайшем кадре (её вызов кадра встал раньше нашего) — снимаем в том же кадре, сразу после неё
        try { window.dispatchEvent(new Event('resize')); } catch (e) { /* старый браузер */ }
        requestAnimationFrame(function () {
          var r = собрать();
          if (r.jpg) итог(r); else requestAnimationFrame(function () { итог(собрать()); });
        });
        setTimeout(function () { итог(собрать()); }, 2500);           // в фоне кадры могут не идти — тогда так
        return 'жду';
      } catch (e) { итог({ ошибка: String((e && e.message) || e).slice(0, 120) }); return 'ошибка'; }
    },
    canvasShotResult: function () { return window.__podborКадр || ''; },
    // Снимок непонятной страницы — сессии разработки: подписи кнопок (без цифр — там бывает адрес), ссылки, сколько цен,
    // кусок вокруг первой цены и начало текста страницы. Куки, адрес доставки и имя сюда не попадают.
    diag: function () {
      var labels = {};
      [].forEach.call(document.querySelectorAll('[aria-label]'), function (b) { var l = String(b.getAttribute('aria-label') || '').trim(); if (l && l.length < 60 && !/\d/.test(l)) labels[l] = 1; });
      [].forEach.call(document.querySelectorAll('button'), function (b) { var t = txt(b); if (t && t.length < 40 && !/\d/.test(t)) labels[t] = 1; });
      var ps = priceEls(), кусок = '';
      if (ps.length) {
        var el = ps[0];
        for (var k = 0; k < 6 && el.parentElement && el.parentElement !== document.body; k++) el = el.parentElement;
        кусок = el.outerHTML.replace(/<script[\s\S]*?<\/script>/gi, '').replace(/<style[\s\S]*?<\/style>/gi, '').replace(/<svg[\s\S]*?<\/svg>/gi, '<svg/>').slice(0, 20000);
      }
      return JSON.stringify({ путь: (location.pathname + location.search).slice(0, 300), заголовок: document.title.slice(0, 200), ua: navigator.userAgent,
        кнопки: Object.keys(labels).slice(0, 80), ссылки: Object.keys(hrefs(document.body)).slice(0, 30), цены: ps.length, карточка: кусок,
        текст: body().slice(0, 3000) });
    }
  };
})();
