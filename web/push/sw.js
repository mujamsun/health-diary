// 푸시 알림을 받아서 보여 주는 서비스 워커.
// 앱 파일을 캐시하지 않도록 이 폴더(push/) 범위로만 등록해요.
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil(self.clients.claim()));

self.addEventListener('push', (e) => {
  let d = {};
  try {
    d = e.data.json();
  } catch (_) {}
  e.waitUntil(self.registration.showNotification(d.title || 'SDH 건강교실', {
    body: d.body || '새 알림이 있어요.',
    icon: '../icons/Icon-192.png',
  }));
});

self.addEventListener('notificationclick', (e) => {
  e.notification.close();
  const app = new URL('../', self.registration.scope).href;
  e.waitUntil((async () => {
    const wins = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    const open = wins.find((w) => w.url.startsWith(app));
    if (open) return open.focus();
    return self.clients.openWindow(app);
  })());
});
