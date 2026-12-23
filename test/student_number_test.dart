import 'package:flutter_test/flutter_test.dart';
import 'package:health_diary/data/models.dart';
import 'package:health_diary/data/student_number.dart';

Profile student(String id, String login, String name) =>
    Profile.fromJson({'id': id, 'role': 'student', 'login_id': login, 'name': name});

void main() {
  final all = [
    student('a', '10101', '가나다'),
    student('b', '20101', '라마바'),
    student('c', '30101', '사아자'),
    student('d', '20102', '차카타'),
  ];

  test('한 학년씩 올라가고 졸업', () {
    final r = NumberCsv.parse('\uFEFF현재 학번,이름,새 학번\r\n10101,가나다,20101\r\n20101,라마바,30101\r\n30101,사아자,졸업\r\n20102,차카타,\r\n', all);
    expect(r.problems, isEmpty);
    expect([for (final c in r.changes) c.label], ['20101', '30101', '졸업']);
    expect(r.changes.first.toJson(), {'id': 'a', 'from': '10101', 'grade': 2, 'class': 1, 'number': 1});
    expect(r.changes.last.toJson(), {'id': 'c', 'from': '30101', 'graduate': true});
  });

  test('같은 파일을 두 번 올리면 이름이 달라 막혀요', () {
    final after = [student('a', '20101', '가나다'), student('b', '30101', '라마바')];
    final r = NumberCsv.parse('10101,가나다,20101\n20101,라마바,30101', after);
    expect(r.changes, isEmpty);
    expect(r.problems, hasLength(2));
  });

  test('겹치는 학번과 잘못된 학번', () {
    expect(NumberCsv.parse('10101,가나다,20102', all).problems.single, contains('차카타'));
    expect(NumberCsv.parse('10101,가나다,20205\n20101,라마바,20205', all).problems, hasLength(1));
    expect(NumberCsv.parse('10101,가나다,2315', all).problems, hasLength(1));
    expect(NumberCsv.parse('10101,가나다,20015', all).problems, hasLength(1));
    expect(NumberCsv.parse('10101,가나다,20205\n10101,가나다,20206', all).problems, hasLength(1));
  });

  test('복사한 명단을 그대로 다시 읽어요', () {
    final r = NumberCsv.parse(numberSheet(all).replaceFirst('10101\t가나다\t', '10101\t가나다\t20205'), all);
    expect(r.problems, isEmpty);
    expect(r.changes.single.label, '20205');
  });
}
