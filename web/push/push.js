// 앱(Dart)에서 부르는 푸시 알림 도우미. lib/push_web.dart 에서 써요.
window.sdhPush = (() => {
  const supported = 'serviceWorker' in navigator && 'PushManager' in window && 'Notification' in window;
  const iphone = /iPhone|iPad|iPod/.test(navigator.userAgent) ||
    (navigator.userAgent.includes('Macintosh') && navigator.maxTouchPoints > 1);
  const bytes = (s) => Uint8Array.from(atob(s.replace(/-/g, '+').replace(/_/g, '/')), (c) => c.charCodeAt(0));
  const text = (b) => btoa(String.fromCharCode(...new Uint8Array(b)))
    .replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');

  async function registration() {
    const reg = await navigator.serviceWorker.register('push/sw.js');
    const w = reg.installing || reg.waiting;
    if (!reg.active && w) {
      await new Promise((ok, no) => w.addEventListener('statechange', () => {
        if (w.state === 'activated') ok();
        if (w.state === 'redundant') no(new Error('service worker'));
      }));
    }
    return reg;
  }

  async function subscribe(key) {
    const reg = await registration();
    let sub = await reg.pushManager.getSubscription();
    // 서버의 서명 키가 바뀌었으면 다시 등록
    if (sub && text(sub.options.applicationServerKey) !== key) {
      await sub.unsubscribe();
      sub = null;
    }
    sub ??= await reg.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: bytes(key) });
    const j = sub.toJSON();
    return JSON.stringify({ endpoint: j.endpoint, p256dh: j.keys.p256dh, auth: j.keys.auth });
  }

  return {
    // default(아직 안 켬) | granted | denied | install(아이폰: 홈 화면에 추가 필요) | unsupported
    state: () => (supported ? Notification.permission : iphone ? 'install' : 'unsupported'),
    // 버튼을 누른 바로 그 순간에 불러야 허용 창이 떠요.
    ask: () => Notification.requestPermission(),
    subscribe,
    // 로그아웃: 이 기기의 등록을 풀고 주소를 돌려줌 (없으면 빈 글자)
    unsubscribe: async () => {
      if (!supported) return '';
      const reg = await navigator.serviceWorker.getRegistration('push/');
      const sub = reg && await reg.pushManager.getSubscription();
      if (!sub) return '';
      await sub.unsubscribe();
      return sub.endpoint;
    },
  };
})();
