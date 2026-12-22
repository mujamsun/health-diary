/// 웹이 아닌 앱(APK, 윈도우, 맥)에서는 푸시 알림을 직접 받지 않아요.
class PushDevice {
  static String get state => 'native';
  static Future<String> ask() async => 'denied';
  static Future<String> subscribe(String key) async => '';
  static Future<String> unsubscribe() async => '';
}
