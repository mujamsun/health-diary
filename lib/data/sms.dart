import 'package:flutter/foundation.dart';
import 'models.dart';
import 'repo.dart';

/// 미작성 학생 문자와 알림 기록 (코멘트와 별개). 푸시 알림 발송은 push.dart

class SmsMessage {
  final String id;
  final String studentId;
  final String body;
  final String channel; // sms 문자 | push 휴대폰 알림 | app 앱 안 알림만
  final DateTime createdAt;
  SmsMessage.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        studentId = j['student_id'],
        body = j['body'],
        channel = j['channel'],
        createdAt = DateTime.parse(j['created_at']).toLocal();
  String get channelLabel => switch (channel) { 'push' => '휴대폰 알림', 'app' => '앱 안 알림만', _ => '문자' };
}

/// 입력한 번호를 숫자만 남긴 휴대폰 번호로 바꿔요. 휴대폰 번호가 아니면 null.
/// 엑셀은 010의 맨 앞 0을 지우는 일이 많아서 다시 붙여요.
String? normalizePhone(String input) {
  var d = input.replaceAll(RegExp(r'[^0-9]'), '');
  if (d.startsWith('82')) d = d.substring(2);
  if (d.startsWith('1')) d = '0$d';
  return RegExp(r'^(010\d{8}|01[16789]\d{7,8})$').hasMatch(d) ? d : null;
}

String phoneLabel(String p) => '${p.substring(0, 3)}-${p.substring(3, p.length - 4)}-${p.substring(p.length - 4)}';

/// 문구의 {이름}, {날짜}를 학생에 맞게 바꿔요.
String fillSms(String template, Profile s, DateTime date) =>
    template.replaceAll('{이름}', s.name).replaceAll('{날짜}', mdLabel(date)).trim();

/// 문자 앱을 여는 주소. 아이폰·맥은 &body=, 나머지는 ?body= 를 써요.
Uri smsUri(String phone, String body, {TargetPlatform? platform}) {
  final p = platform ?? defaultTargetPlatform;
  final sep = p == TargetPlatform.iOS || p == TargetPlatform.macOS ? '&' : '?';
  return Uri.parse('sms:$phone${sep}body=${Uri.encodeComponent(body)}');
}

/// CSV(학번, 전화번호)를 읽은 결과
class PhoneCsv {
  final Map<String, String> phones = {}; // 학생 id → 번호
  final List<String> problems = [];

  PhoneCsv.parse(String text, List<Profile> students) {
    final byLogin = {for (final s in students) s.loginId: s};
    for (final line in text.replaceAll('\uFEFF', '').split(RegExp(r'\r\n?|\n'))) {
      final cols = line.split(RegExp(r'[,;\t]')).map((e) => e.replaceAll('"', '').trim()).toList();
      if (cols.length < 2 || int.tryParse(cols[0]) == null) continue; // 머리글, 빈 줄
      if (cols[1].isEmpty) continue;
      final s = byLogin[cols[0]];
      final phone = normalizePhone(cols[1]);
      if (s == null) {
        problems.add('${cols[0]}: 등록된 학생이 아니에요.');
      } else if (phone == null) {
        problems.add('${cols[0]} ${s.name}: 휴대폰 번호가 아니에요. (${cols[1]})');
      } else {
        phones[s.id] = phone;
      }
    }
  }
}

class SmsRepo {
  /// 학생 id → 전화번호
  static Future<Map<String, String>> phones() async {
    final r = await sb.from('student_contacts').select('student_id, phone');
    return {for (final j in r) j['student_id'] as String: j['phone'] as String};
  }

  static Future<void> savePhones(Map<String, String> phones) => sb.from('student_contacts').upsert(
      [for (final e in phones.entries) {'student_id': e.key, 'phone': e.value}],
      onConflict: 'student_id');

  static Future<void> deletePhone(String studentId) =>
      sb.from('student_contacts').delete().eq('student_id', studentId);

  /// 그 날짜의 일기 때문에 보낸 문자·알림 (학생 id → 가장 최근 것)
  static Future<Map<String, SmsMessage>> sentFor(DateTime logDate) async {
    final r = await sb.from('sms_messages').select().eq('log_date', ymd(logDate)).order('created_at');
    return {for (final j in r) j['student_id'] as String: SmsMessage.fromJson(j)};
  }

  static Future<void> recordSent(String studentId, DateTime logDate, String body) =>
      sb.from('sms_messages').insert({'student_id': studentId, 'log_date': ymd(logDate), 'body': body});

  static Future<void> deleteSent(String id) => sb.from('sms_messages').delete().eq('id', id);
}
