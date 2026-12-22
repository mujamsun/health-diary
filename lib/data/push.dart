import 'dart:convert';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../push_stub.dart' if (dart.library.js_interop) '../push_web.dart';
import 'models.dart';
import 'repo.dart';

/// 푸시 알림: 앱을 닫아 두어도 뜨는 알림. 발송은 Edge Function(push)이 해요.
class PushRepo {
  static Future<Map<String, dynamic>> _call(Map<String, dynamic> body) async {
    try {
      final r = await sb.functions.invoke('push', body: body);
      return Map<String, dynamic>.from(r.data as Map);
    } on FunctionException catch (e) {
      final d = e.details;
      if (d is Map && d['message'] != null && e.status != 404) throw PushError(d['message'].toString());
      throw PushError(e.status == 404 ? '알림 서버(push 함수)가 아직 배포되지 않았어요.' : '알림 서버에 문제가 있어요. (${e.status})');
    }
  }

  static Future<String> serverKey() async => (await _call({'action': 'key'}))['key'] as String;

  /// 이 기기를 로그인한 사람의 기기로 등록
  static Future<void> register(String serverKey) async {
    final j = jsonDecode(await PushDevice.subscribe(serverKey)) as Map<String, dynamic>;
    await sb.rpc('save_push_subscription',
        params: {'p_endpoint': j['endpoint'], 'p_p256dh': j['p256dh'], 'p_auth': j['auth']});
  }

  /// 로그아웃할 때: 다음에 이 기기를 쓰는 사람에게 알림이 가지 않게 등록을 풀어요.
  static Future<void> unregister() async {
    final endpoint = await PushDevice.unsubscribe();
    if (endpoint.isNotEmpty) await sb.rpc('remove_push_subscription', params: {'p_endpoint': endpoint});
  }

  /// 알림을 켠 학생 id (보건 선생님)
  static Future<Set<String>> enabledStudents() async {
    final r = await sb.from('push_subscriptions').select('user_id');
    return {for (final j in r) j['user_id'] as String};
  }

  /// 미작성 학생에게 보내기 → (휴대폰 알림 수, 앱 안 알림만 간 수)
  static Future<(int, int)> sendMissing(DateTime date, String text, List<String> studentIds) async {
    final r = await _call({'action': 'send', 'date': ymd(date), 'text': text, 'students': studentIds});
    return (r['pushed'] as int, r['appOnly'] as int);
  }
}

class PushError implements Exception {
  final String message;
  PushError(this.message);
  @override
  String toString() => message;
}
