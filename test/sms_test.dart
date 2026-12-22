import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_diary/data/models.dart';
import 'package:health_diary/data/sms.dart';

Profile student(String id, String login, String name) =>
    Profile.fromJson({'id': id, 'role': 'student', 'login_id': login, 'name': name});

void main() {
  test('전화번호 정리', () {
    expect(normalizePhone('010-0000-1234'), '01000001234');
    expect(normalizePhone('1000001234'), '01000001234'); // 엑셀이 앞의 0을 지운 경우
    expect(normalizePhone('+82 10-0000-1234'), '01000001234');
    expect(normalizePhone('011-000-1234'), '0110001234');
    expect(normalizePhone('02-000-1234'), isNull);
    expect(normalizePhone('010-0000-123'), isNull);
    expect(normalizePhone(''), isNull);
    expect(phoneLabel('01000001234'), '010-0000-1234');
    expect(phoneLabel('0110001234'), '011-000-1234');
  });

  test('문구에 이름과 날짜 넣기', () {
    expect(fillSms('{이름} 학생, {날짜} 일기 써 주세요. ', student('a', '20315', '홍길동'), DateTime(2026, 12, 22)),
        '홍길동 학생, 12월 22일 일기 써 주세요.');
  });

  test('문자 앱 주소는 기기마다 맞는 형식', () {
    const body = '일기 & 물?\n50% 1+1';
    final a = smsUri('01000001234', body, platform: TargetPlatform.android).toString();
    final i = smsUri('01000001234', body, platform: TargetPlatform.iOS).toString();
    expect(a, startsWith('sms:01000001234?body='));
    expect(i, startsWith('sms:01000001234&body='));
    for (final u in [a, i]) {
      expect(Uri.decodeComponent(u.split('body=')[1]), body);
      expect(u.split('body=')[1], isNot(contains('+')));
    }
  });

  test('전화번호 CSV', () {
    final csv = PhoneCsv.parse('\uFEFF학번,전화번호\r\n20315,1000001234\r\n20316,02-000-0000\r\n29999,01000001234\r\n20317,\r\n',
        [student('a', '20315', '홍길동'), student('b', '20316', '김영희'), student('c', '20317', '이철수')]);
    expect(csv.phones, {'a': '01000001234'});
    expect(csv.problems, hasLength(2));
  });
}
