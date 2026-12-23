// Online-App: keine Speicherung von Anmeldungen, API-Antworten oder Admin-Daten.
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', event => event.waitUntil(self.clients.claim()));
self.addEventListener('fetch', event => {
  const request = event.request;
  if (request.mode !== 'navigate' || request.method !== 'GET') return;
  if (new URL(request.url).origin !== self.location.origin) return;
  event.respondWith(fetch(request).catch(() => new Response(
    '<!doctype html><html lang="de"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>FC Naters – Offline</title><body style="font-family:system-ui;padding:32px;color:#202124"><h1 style="color:#d51718">FC Naters</h1><p>Keine Internetverbindung. Bitte verbinde dich mit dem Internet, um Anmeldungen oder Events zu verwalten.</p><button onclick="location.reload()">Erneut versuchen</button></body></html>',
    { status: 503, headers: { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store' } }
  )));
});
