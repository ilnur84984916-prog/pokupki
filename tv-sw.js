// 📺 Экраны зала: страница tv.html открывается и без интернета. Сначала сеть (до 5 секунд), нет её — сохранённая копия. Область — только ./tv.
'use strict';
var ИМЯ = 'ekran-1';
self.addEventListener('install', function (e) { e.waitUntil(caches.open(ИМЯ).then(function (к) { return к.add('tv.html'); }).then(function () { return self.skipWaiting(); })); });
self.addEventListener('activate', function (e) { e.waitUntil(self.clients.claim()); });
self.addEventListener('fetch', function (e) {
  if (e.request.method !== 'GET' || !/\/tv\.html(\?|$)/.test(e.request.url)) return;
  e.respondWith(new Promise(function (ок) {
    var решено = false;
    function дать(о) { if (!решено && о) { решено = true; ок(о); } }
    function память() { return caches.match('tv.html').then(function (о) { if (о) дать(о); return о; }); }
    var т = setTimeout(память, 5000);
    fetch(e.request).then(function (о) {
      clearTimeout(т);
      if (о && о.ok) { var копия = о.clone(); caches.open(ИМЯ).then(function (к) { к.put('tv.html', копия); }); дать(о); } else память().then(function (п) { if (!п) дать(о); });
    }, function () { clearTimeout(т); память().then(function (п) { if (!п) дать(new Response('Нет интернета', { status: 503, headers: { 'Content-Type': 'text/plain; charset=utf-8' } })); }); });
  }));
});
