import 'dart:js_interop';

@JS('sdhPush')
external _SdhPush? get _push;

extension type _SdhPush._(JSObject _) implements JSObject {
  external String state();
  external JSPromise<JSString> ask();
  external JSPromise<JSString> subscribe(String key);
  external JSPromise<JSString> unsubscribe();
}

/// 웹앱의 푸시 알림 (web/push/push.js)
class PushDevice {
  static String get state => _push?.state() ?? 'unsupported';
  static Future<String> ask() async => (await _push!.ask().toDart).toDart;
  static Future<String> subscribe(String key) async => (await _push!.subscribe(key).toDart).toDart;
  static Future<String> unsubscribe() async => _push == null ? '' : (await _push!.unsubscribe().toDart).toDart;
}
