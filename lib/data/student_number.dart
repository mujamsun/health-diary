import 'models.dart';
import 'repo.dart';

/// 학번 바꾸기. 기록은 학번이 아니라 계정 id 에 연결돼 있어서 그대로 이어져요.

String makeStudentNo(int grade, int cls, int no) =>
    '$grade${cls.toString().padLeft(2, '0')}${no.toString().padLeft(2, '0')}';

class NumberChange {
  final Profile student;
  final int? grade, classNo, number; // 졸업이면 모두 null
  const NumberChange(this.student, int this.grade, int this.classNo, int this.number);
  const NumberChange.graduate(this.student)
      : grade = null,
        classNo = null,
        number = null;

  bool get graduate => grade == null;
  String get label => graduate ? '졸업' : makeStudentNo(grade!, classNo!, number!);

  Map<String, dynamic> toJson() => {
        'id': student.id,
        'from': student.loginId,
        if (graduate) 'graduate': true else ...{'grade': grade, 'class': classNo, 'number': number},
      };
}

/// 표(현재 학번, 이름, 새 학번 또는 "졸업")를 읽은 결과.
/// 이름도 맞춰 봐서, 같은 파일을 두 번 올려 두 학년이 올라가는 일을 막아요.
class NumberCsv {
  final List<NumberChange> changes = [];
  final List<String> problems = [];

  NumberCsv.parse(String text, List<Profile> students) {
    final byLogin = {for (final s in students) s.loginId: s};
    final seen = <String>{};
    for (final line in text.replaceAll('\uFEFF', '').split(RegExp(r'\r\n?|\n'))) {
      final cols = line.split(RegExp(r'[,;\t]')).map((e) => e.replaceAll('"', '').trim()).toList();
      if (int.tryParse(cols[0]) == null) continue; // 머리글, 빈 줄
      final from = cols[0];
      final name = cols.length > 1 ? cols[1] : '';
      final to = cols.length > 2 ? cols[2] : '';
      if (to.isEmpty || to == from) continue; // 바꾸지 않는 학생
      final s = byLogin[from];
      if (s == null) {
        problems.add('$from $name: 등록된 학번이 아니에요.');
        continue;
      }
      if (s.name != name) {
        problems.add('$from: 파일의 이름($name)과 등록된 이름(${s.name})이 달라요.');
        continue;
      }
      if (!seen.add(from)) {
        problems.add('$from $name: 파일에 두 번 있어요.');
        continue;
      }
      if (to == '졸업') {
        changes.add(NumberChange.graduate(s));
        continue;
      }
      final m = RegExp(r'^([1-9])(\d\d)(\d\d)$').firstMatch(to);
      if (m == null || m[2] == '00' || m[3] == '00') {
        problems.add('$from $name: 새 학번($to)이 올바르지 않아요. 20315처럼 다섯 자리로 적어 주세요.');
        continue;
      }
      changes.add(NumberChange(s, int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!)));
    }

    // 새 학번이 겹치는지: 파일 안에서, 그리고 학번이 그대로인 학생과
    final moving = {for (final c in changes) c.student.id};
    final owner = {
      for (final s in students)
        if (!moving.contains(s.id)) s.loginId: s
    };
    for (final c in changes) {
      if (c.graduate) continue;
      final o = owner[c.label];
      if (o != null) {
        problems.add('${c.student.loginId} ${c.student.name}: 새 학번 ${c.label}은 ${o.name}(${o.loginId}) 학생과 겹쳐요.');
      } else {
        owner[c.label] = c.student;
      }
    }
  }
}

/// 엑셀에 붙여넣을 명단. 새 학번 칸만 채우면 돼요.
String numberSheet(List<Profile> students) {
  final sorted = [...students]..sort((a, b) => a.loginId.compareTo(b.loginId));
  return ['현재 학번\t이름\t새 학번', for (final s in sorted) '${s.loginId}\t${s.name}\t'].join('\n');
}

class StudentNumberRepo {
  static Future<int> change(List<NumberChange> changes) async => await sb
      .rpc('admin_change_student_numbers', params: {'p_changes': [for (final c in changes) c.toJson()]}) as int;
}
