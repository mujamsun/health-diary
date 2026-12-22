import 'dart:js_interop';
import 'package:web/web.dart' as web;

/// 웹앱 업데이트: 브라우저에 남아 있는 예전 앱 파일을 버리고 새로 받은 뒤 다시 불러와요.
/// (그냥 새로고침하면 브라우저가 캐시에 있는 예전 main.dart.js 를 다시 쓸 수 있어요.)
Future<void> reloadPage() async {
  try {
    final regs = (await web.window.navigator.serviceWorker.getRegistrations().toDart).toDart;
    for (final r in regs) {
      if (r.scope.endsWith('/push/')) continue; // 푸시 알림 등록은 그대로 둠
      await r.unregister().toDart;
    }
  } catch (_) {}
  try {
    final keys = (await web.window.caches.keys().toDart).toDart;
    for (final k in keys) {
      await web.window.caches.delete(k.toDart).toDart;
    }
  } catch (_) {}
  // 캐시를 건너뛰고 서버에서 새로 받아 브라우저 캐시를 새 파일로 바꿔 둠
  for (final f in ['./', 'index.html', 'flutter_bootstrap.js', 'flutter.js', 'main.dart.js', 'manifest.json', 'push/push.js']) {
    try {
      await web.window.fetch(f.toJS, web.RequestInit(cache: 'reload')).toDart;
    } catch (_) {}
  }
  web.window.location.reload();
}
