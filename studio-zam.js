// ✏️ Замечание прямо на сайте студии (2.34, 29.12; Ильнур: «Делай все семь»): нажал «✏️», ткнул в место, сказал — студия получает
// слова, место в разметке и снимок с красной рамкой. Вставляет программа Мастерской при публикации (<script data-p="ид проекта">).
// Работает только на устройстве, где сайт хоть раз открыли из листа Мастерской (#zam=ключ); у всех остальных скрипт сразу выходит.
// Файл лежит на GitHub Pages (репозиторий pokupki). Снимок делает studio-snimok.js (modern-screenshot, MIT) — грузится по нажатию.
(() => {
  'use strict';
  const с = document.currentScript, ПРОЕКТ = (с && с.dataset && с.dataset.p) || '';
  if (!/^p[a-z0-9]{6,12}$/.test(ПРОЕКТ) || window.__studioZam) return;
  const К = 'studio-zam', КУДА = 'https://n8n.ilnur849.ru/webhook/studio-zam', СНИМОК = new URL('studio-snimok.js', с.src).href;
  const память = { дай(к) { try { return localStorage.getItem(к) || ''; } catch (e) { return ''; } }, положи(к, v) { try { v ? localStorage.setItem(к, v) : localStorage.removeItem(к); } catch (e) { /* закрыто */ } } };
  let дальше = '';
  const м = /^#zam=([A-Za-z0-9]{20,64})(?:~(.*))?$/.exec(location.hash);
  if (м) {
    память.положи(К, м[1]);
    try { дальше = м[2] ? decodeURIComponent(м[2]) : ''; } catch (e) { дальше = ''; }
    if (дальше && дальше[0] !== '#') дальше = '';
    history.replaceState(history.state, '', location.pathname + location.search + дальше);
    if (дальше) window.dispatchEvent(new HashChangeEvent('hashchange'));
  }
  const ключ = память.дай(К) || (м ? м[1] : '');
  if (!ключ) return;
  window.__studioZam = true;

  const дом = document.createElement('div');
  дом.id = 'studio-zam';
  дом.style.cssText = 'all:initial;position:fixed;inset:0;z-index:2147483600;pointer-events:none';
  const т = дом.attachShadow({ mode: 'open' });
  т.innerHTML = `<style>
    *{box-sizing:border-box;font:500 15px/1.35 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif}
    [hidden]{display:none!important}
    button{border:0;cursor:pointer;border-radius:12px;min-height:44px;padding:0 14px;color:#1d2330;background:#eef1f6}
    button:focus-visible,textarea:focus-visible{outline:3px solid #3b82f6;outline-offset:2px}
    #кн{position:fixed;left:10px;width:46px;height:46px;padding:0;border-radius:50%;background:#fff;font-size:21px;pointer-events:auto;box-shadow:0 2px 12px #0005;touch-action:none;opacity:.92}
    #подск{position:fixed;left:8px;right:8px;top:8px;margin:auto;max-width:560px;display:flex;gap:8px;align-items:center;padding:8px 8px 8px 14px;background:#1d2330;color:#fff;border-radius:14px;pointer-events:auto;box-shadow:0 4px 20px #0006}
    #подск b{flex:1;font-weight:600}
    #подск button{background:#ffffff22;color:#fff}
    #рамка{position:fixed;border:3px solid #e5262b;border-radius:6px;box-shadow:0 0 0 2px #fff,0 0 0 9999px #0003}
    #лист{position:fixed;left:0;right:0;bottom:0;margin:auto;max-width:620px;background:#fff;color:#1d2330;border-radius:18px 18px 0 0;padding:14px 14px calc(14px + env(safe-area-inset-bottom));pointer-events:auto;box-shadow:0 -6px 30px #0005}
    #где{color:#59627a;font-size:14px;margin:0 0 8px;overflow:hidden;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical}
    textarea{width:100%;min-height:76px;resize:vertical;border:1.5px solid #c9d0dd;border-radius:12px;padding:10px;color:#1d2330;background:#fff;font-size:16px}
    .ряд{display:flex;gap:8px;margin-top:10px;flex-wrap:wrap}
    .ряд button{flex:1 1 auto}
    #слать{background:#1f7a4d;color:#fff;font-weight:700;flex:2 1 120px}
    #слать[disabled]{opacity:.55}
    #голос.идёт{background:#e5262b;color:#fff}
    #итог{margin:10px 0 0;font-weight:600}
    @media print{:host{display:none!important}}
  </style>
  <button id="кн" aria-label="Сделать замечание на этом месте">✏️</button>
  <div id="подск" hidden><b>Ткните в место, которое поправить</b><button id="вся">Вся страница</button><button id="отмена" aria-label="Отмена">✕</button></div>
  <div id="рамка" hidden></div>
  <div id="лист" role="dialog" aria-label="Замечание" hidden>
    <p id="где"></p>
    <textarea id="слова" placeholder="Что поправить? Напишите или нажмите «Сказать»"></textarea>
    <div class="ряд"><button id="голос">🎤 Сказать</button><button id="шире">⬆️ Шире</button><button id="другое">Другое место</button></div>
    <div class="ряд"><button id="закрыть">Закрыть</button><button id="слать">Отправить</button></div>
    <p id="итог" role="status" hidden></p>
    <div class="ряд"><button id="убрать" style="min-height:36px;color:#59627a;background:none">Убрать «✏️» на этом устройстве</button></div>
  </div>`;
  const $ = (id) => т.getElementById(id);
  const есть = (id, да) => { $(id).hidden = !да; };
  (document.body || document.documentElement).appendChild(дом);

  // кнопка: внизу слева, можно передвинуть вверх-вниз
  let низ = Math.min(Math.max(Number(память.дай(К + '-y')) || 90, 8), Math.max(innerHeight - 60, 60));
  const встать = () => { $('кн').style.bottom = низ + 'px'; };
  встать();
  let тяну = null;
  $('кн').addEventListener('pointerdown', (e) => { тяну = { y: e.clientY, низ, сдвиг: 0 }; $('кн').setPointerCapture(e.pointerId); });
  $('кн').addEventListener('pointermove', (e) => { if (!тяну) return; тяну.сдвиг = Math.max(тяну.сдвиг, Math.abs(тяну.y - e.clientY)); if (тяну.сдвиг > 8) { низ = Math.min(Math.max(тяну.низ + тяну.y - e.clientY, 8), innerHeight - 56); встать(); } });
  $('кн').addEventListener('pointerup', () => { const было = тяну; тяну = null; if (было && было.сдвиг > 8) { память.положи(К + '-y', String(Math.round(низ))); $('кн').dataset.тянул = '1'; setTimeout(() => { delete $('кн').dataset.тянул; }, 50); } });
  $('кн').addEventListener('click', () => { if (!$('кн').dataset.тянул) выбирать(); });

  // ── выбор места: страница на это время нажатий не получает, но листается
  let элемент = null, выбор = false, снимок = null, звук = null, запись = null, шлю = false;
  const своё = (e) => e.composedPath().includes(дом);
  const глуши = (e) => {
    if (!выбор || своё(e)) return;
    e.stopImmediatePropagation();
    if (e.type === 'click' || e.type === 'contextmenu' || e.type === 'submit') e.preventDefault();
    if (e.type === 'click') взять(e.target instanceof Element ? (document.elementsFromPoint(e.clientX, e.clientY).find((x) => x !== дом) || e.target) : document.body);
  };
  ['click', 'dblclick', 'contextmenu', 'submit', 'mousedown', 'mouseup', 'pointerdown', 'pointerup', 'touchstart', 'touchend', 'keydown'].forEach((в) => window.addEventListener(в, (e) => {
    if (e.type === 'keydown') { if (e.key === 'Escape' && (выбор || !$('лист').hidden)) { e.stopImmediatePropagation(); закрыть(); } return; }
    глуши(e);
  }, { capture: true, passive: false }));
  function выбирать() { выбор = true; есть('кн', false); есть('лист', false); есть('рамка', false); есть('подск', true); библиотека(); }
  function закрыть() { выбор = false; стопЗапись(); элемент = null; снимок = null; звук = null; $('слова').value = ''; есть('подск', false); есть('рамка', false); есть('лист', false); есть('итог', false); есть('кн', true); }
  function взять(э) {
    выбор = false; элемент = э; есть('подск', false); есть('лист', true); есть('итог', false);
    $('слать').disabled = false; $('слать').textContent = 'Отправить';
    показать(true);
    снять();
  }
  function показать(подвинуть) {
    if (!элемент || $('лист').hidden) return;
    const весь = элемент === document.body, r = весь ? { left: 4, top: 4, width: innerWidth - 8, height: innerHeight - 8 } : элемент.getBoundingClientRect();
    if (подвинуть && !весь && r.top > innerHeight - $('лист').offsetHeight - 40) { элемент.scrollIntoView({ block: 'center', behavior: 'instant' }); return показать(false); }
    есть('рамка', !весь);
    Object.assign($('рамка').style, { left: r.left - 4 + 'px', top: r.top - 4 + 'px', width: r.width + 8 + 'px', height: r.height + 8 + 'px' });
    $('где').textContent = весь ? 'Вся страница' : 'Место: ' + (слово(элемент) || имя(элемент));
    $('шире').disabled = весь;
  }
  const чистый = (s, n) => String(s || '').replace(/\s+/g, ' ').trim().slice(0, n);
  const слово = (э) => { const s = чистый(э.getAttribute('aria-label') || э.innerText || э.alt || э.placeholder || э.title, 90); return s ? '«' + s + '»' : ''; };
  const имя = (э) => э.tagName.toLowerCase() + (э.id ? '#' + э.id : '') + [...э.classList].slice(0, 2).map((x) => '.' + x).join('');
  const путь = (э) => { const п = []; for (let x = э; x && x !== document.body && x.tagName && п.length < 4; x = x.parentElement || (x.getRootNode() || {}).host) п.unshift(имя(x)); return п.join(' > ').slice(0, 220) || 'body'; };
  addEventListener('scroll', () => показать(false), { capture: true, passive: true });
  addEventListener('resize', () => { встать(); показать(false); });
  $('вся').onclick = () => взять(document.body);
  $('отмена').onclick = закрыть;
  $('закрыть').onclick = закрыть;
  $('другое').onclick = () => { const т0 = $('слова').value; выбирать(); $('слова').value = т0; };
  $('шире').onclick = () => { const р = элемент && (элемент.parentElement || (элемент.getRootNode() || {}).host); if (р && р !== document.documentElement) { элемент = р; показать(true); снять(); } };
  $('убрать').onclick = () => { память.положи(К, ''); закрыть(); дом.remove(); window.__studioZam = false; };

  // ── снимок видимой части экрана с красной рамкой
  let грузим = null;
  const библиотека = () => грузим || (грузим = new Promise((да, нет) => {
    if (window.modernScreenshot) return да(window.modernScreenshot);
    const x = document.createElement('script'); x.src = СНИМОК; x.onload = () => да(window.modernScreenshot); x.onerror = () => { грузим = null; нет(new Error('нет связи')); };
    document.head.appendChild(x);
  }));
  function снять() {
    const э = элемент, весь = э === document.body, мера = Math.min(devicePixelRatio || 1, 2), ш = innerWidth, в = innerHeight, x0 = scrollX, y0 = scrollY;
    const r = весь ? null : э.getBoundingClientRect();
    const дело = (async () => {
      const л = await библиотека();
      const холст = await л.domToCanvas(document.documentElement, { width: ш, height: в, scale: мера, timeout: 6000, backgroundColor: getComputedStyle(document.body).backgroundColor === 'rgba(0, 0, 0, 0)' ? '#ffffff' : getComputedStyle(document.body).backgroundColor,
        filter: (n) => n !== дом && !(n.nodeType === 1 && /^(IFRAME|VIDEO|OBJECT|NOSCRIPT)$/.test(n.tagName)),
        style: { transform: `translate(${-x0}px, ${-y0}px)`, transformOrigin: '0 0', width: document.documentElement.scrollWidth + 'px', height: document.documentElement.scrollHeight + 'px', overflow: 'visible' },
        onCloneEachNode: (n) => { if (n.nodeType === 1 && n.style && n.style.position === 'fixed') { const было = n.style.transform && n.style.transform !== 'none' ? ' ' + n.style.transform : ''; n.style.transform = `translate(${x0}px, ${y0}px)` + было; } } });
      if (r) { const c = холст.getContext('2d'); c.setTransform(1, 0, 0, 1, 0, 0); c.strokeStyle = '#ffffff'; c.lineWidth = 7 * мера; const п = [(r.left - 3) * мера, (r.top - 3) * мера, (r.width + 6) * мера, (r.height + 6) * мера]; c.strokeRect(...п); c.strokeStyle = '#e5262b'; c.lineWidth = 4 * мера; c.strokeRect(...п); }
      return холст.toDataURL('image/jpeg', 0.82).split(',')[1] || '';
    })();
    снимок = Promise.race([дело, new Promise((да) => setTimeout(() => да(''), 9000))]).catch(() => '');
  }

  // ── голос
  function стопЗапись() { if (запись && запись.state !== 'inactive') запись.stop(); }
  $('голос').onclick = async () => {
    if (запись && запись.state === 'recording') return стопЗапись();
    let поток;
    try { поток = await navigator.mediaDevices.getUserMedia({ audio: true }); } catch (e) { return сказать('Микрофон не дали — напишите словами или нажмите микрофон на клавиатуре.'); }
    const куски = [], с0 = Date.now();
    запись = new MediaRecorder(поток, { audioBitsPerSecond: 32000 });
    const предел = setTimeout(стопЗапись, 120000), часы = setInterval(() => { $('голос').textContent = '⏹ Готово · ' + Math.round((Date.now() - с0) / 1000) + ' с'; }, 500);
    запись.ondataavailable = (e) => { if (e.data.size) куски.push(e.data); };
    запись.onstop = () => {
      clearTimeout(предел); clearInterval(часы); поток.getTracks().forEach((x) => x.stop());
      $('голос').classList.remove('идёт');
      const сек = Math.round((Date.now() - с0) / 1000), п = new Blob(куски, { type: запись.mimeType });
      звук = сек >= 1 && п.size > 1000 ? п : null;
      $('голос').textContent = звук ? '🎤 Записано ' + сек + ' с · заново' : '🎤 Сказать';
      есть('итог', false);
    };
    запись.start(1000);
    $('голос').classList.add('идёт'); $('голос').textContent = '⏹ Готово · 0 с';
  };
  const вТекст = (п) => new Promise((да, нет) => { const r = new FileReader(); r.onload = () => да(String(r.result).split(',')[1] || ''); r.onerror = нет; r.readAsDataURL(п); });
  const сказать = (s) => { $('итог').textContent = s; есть('итог', true); };

  // ── отправить
  let метка = '';
  $('слать').onclick = async () => {
    if (шлю) return;
    if (запись && запись.state === 'recording') { const ждём = new Promise((да) => запись.addEventListener('stop', () => setTimeout(да, 0))); стопЗапись(); await ждём; }
    const слова = $('слова').value.trim();
    if (!слова && !звук) return сказать('Сначала напишите или скажите, что поправить.');
    шлю = true; $('слать').disabled = true; $('слать').textContent = 'Отправляю…'; есть('итог', false);
    метка = метка || 'z' + Date.now().toString(36) + Math.random().toString(36).slice(2, 8);
    const э = элемент || document.body, весь = э === document.body, r = э.getBoundingClientRect();
    const тело = { ключ, проект: ПРОЕКТ, метка, слова: слова.slice(0, 1500), сайт: location.pathname, экран: location.hash.slice(0, 120), заголовок: чистый(document.title, 80),
      место: весь ? 'вся страница' : [слово(э), путь(э), `рамка ${Math.round(r.left)},${Math.round(r.top)} ${Math.round(r.width)}×${Math.round(r.height)}`].filter(Boolean).join(' · '),
      окно: innerWidth + '×' + innerHeight + (devicePixelRatio > 1 ? ' @' + Math.round(devicePixelRatio * 100) / 100 : '') };
    try {
      тело.снимок = (await снимок) || '';
      if (звук) { тело.звук = await вТекст(звук); тело.звук_тип = звук.type; }
      const о = await fetch(КУДА, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(тело) }), j = await о.json().catch(() => ({}));
      if (о.status === 403) throw new Error('ключ устарел — откройте сайт из Мастерской ещё раз');
      if (!j.ок) throw new Error(j.ошибка || 'сервер не принял (' + о.status + ')');
      метка = ''; звук = null; $('слова').value = ''; $('голос').textContent = '🎤 Сказать'; $('слать').textContent = 'Отправлено';
      сказать('✅ Ушло: ' + (j.тема || 'студии') + (j.слова ? ' — «' + чистый(j.слова, 140) + '»' : ''));
      setTimeout(() => { if (!$('лист').hidden && $('слать').textContent === 'Отправлено') закрыть(); }, 3500);
    } catch (e) {
      $('слать').disabled = false; $('слать').textContent = 'Отправить ещё раз';
      сказать('Не ушло: ' + (/fetch|network|load failed/i.test(e.message) ? 'нет связи' : e.message) + '. Слова и запись целы.');
    } finally { шлю = false; }
  };
})();
