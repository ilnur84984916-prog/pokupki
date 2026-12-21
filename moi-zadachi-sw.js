// 🔔 «Мои задачи»: служебный скрипт уведомлений (21.12, Ильнур: «сделай, чтобы уведомления прямо от значка на айфоне, как у
// обычного приложения»). n8n («🙋 Просьбы», «лч: пуш») шлёт пустой толчок с подписью VAPID; здесь — спросить у сервера текст
// напоминания (вид «пуш», оп «текст») и показать уведомление. Айфон требует показать уведомление на каждый толчок — поэтому,
// если сервер не ответил, всё равно «⏰ Напоминание — откройте «Мои задачи»».
// Имя и ключ человека — в адресе этого файла (страница регистрирует moi-zadachi-sw.js?w=…&k=…), адрес n8n — сборщик
// (build_moi_zadachi.py --pages). Область — только «Мои задачи» (scope ./moi-zadachi), остальные страницы Pages не трогает.
'use strict';
const N8N = "https://n8n.ilnur849.ru";
const П = new URLSearchParams(self.location.search);
const СТРАНИЦА = new URL('moi-zadachi.html', self.location.href).href;
const ВХОД = СТРАНИЦА + '#w=' + encodeURIComponent(П.get('w') || '') + '&k=' + encodeURIComponent(П.get('k') || '');

self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil(self.clients.claim()));

async function напоминания() {
  // сервер дописывает текст в память чуть позже толчка — второй раз спросим через 2,5 с
  for (let i = 0; i < 2; i++) {
    try {
      const r = await fetch(N8N + '/webhook/my/ask?w=' + encodeURIComponent(П.get('w') || '') + '&k=' + encodeURIComponent(П.get('k') || ''),
        { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ вид: 'пуш', оп: 'текст' }) });
      const j = await r.json();
      if (j && j.ок && Array.isArray(j.напоминания) && j.напоминания.length) return j.напоминания;
    } catch (e) { /* ещё раз */ }
    if (i === 0) await new Promise((ok) => setTimeout(ok, 2500));
  }
  return [];
}

self.addEventListener('push', (e) => {
  e.waitUntil((async () => {
    const сп = await напоминания();
    const п = сп[0];
    const тело = п ? (п.когда ? '📅 ' + п.когда : '') + (сп.length > 1 ? (п.когда ? ' · ' : '') + 'и ещё ' + (сп.length - 1) : '')
      : 'Откройте «Мои задачи» — там ваше дело';
    await self.registration.showNotification(п ? '⏰ ' + п.т : '⏰ Напоминание', {
      body: тело || 'Ваше дело из «Моих задач»', tag: 'mz-' + (п ? п.д : Date.now()), icon: 'moi-zadachi-180.png', badge: 'moi-zadachi-180.png',
      data: { url: ВХОД },
    });
  })());
});

self.addEventListener('notificationclick', (e) => {
  e.notification.close();
  const url = (e.notification.data || {}).url || ВХОД;
  e.waitUntil(self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then((окна) => {
    const есть = окна.find((о) => о.url.split('#')[0] === СТРАНИЦА && 'focus' in о);
    return есть ? есть.focus() : self.clients.openWindow(url);
  }));
});
