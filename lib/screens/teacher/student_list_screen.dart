import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'student_detail_screen.dart';
import 'teacher_shell.dart';

class StudentListScreen extends StatefulWidget {
  final Profile me;
  const StudentListScreen({super.key, required this.me});
  @override
  State<StudentListScreen> createState() => _StudentListScreenState();
}

class _StudentListScreenState extends State<StudentListScreen> {
  List<Profile> students = [];
  Map<String, DailyLog> logs = {};
  Map<String, DateTime> lastComment = {};
  bool loading = true;
  Object? error;
  String q = '';
  int? grade, cls;
  String filter = '전체';
  String sort = '학번';
  bool asc = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      final r = await Future.wait([Repo.students(), Repo.logsOn(today()), Repo.lastCommentTimes()]);
      setState(() {
        students = r[0] as List<Profile>;
        logs = r[1] as Map<String, DailyLog>;
        lastComment = r[2] as Map<String, DateTime>;
        error = null;
      });
    } catch (e) {
      setState(() => error = e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  List<Profile> get rows {
    var l = students.where((s) {
      if (q.isNotEmpty && !s.name.contains(q) && !s.loginId.contains(q)) return false;
      if (grade != null && s.grade != grade) return false;
      if (cls != null && s.classNo != cls) return false;
      final log = logs[s.id];
      return switch (filter) {
        '입력함' => log != null,
        '미입력' => log == null,
        '주의' => log?.needsAttention ?? false,
        _ => true,
      };
    }).toList();
    int cmp(Profile a, Profile b) => switch (sort) {
          '이름' => a.name.compareTo(b.name),
          '수면' => (logs[a.id]?.sleepHours ?? 99).compareTo(logs[b.id]?.sleepHours ?? 99),
          _ => a.loginId.compareTo(b.loginId),
        };
    l.sort((a, b) => asc ? cmp(a, b) : cmp(b, a));
    return l;
  }

  void _open(Profile p) => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => StudentDetailScreen(me: widget.me, student: p, initialDate: today())))
      .then((_) => _load());

  @override
  Widget build(BuildContext context) {
    final grades = students.map((s) => s.grade).whereType<int>().toSet().toList()..sort();
    final classes = students.where((s) => grade == null || s.grade == grade).map((s) => s.classNo).whereType<int>().toSet().toList()..sort();
    final r = rows;
    return ListView(padding: const EdgeInsets.all(28), children: [
      PageHeader('학생 목록', sub: '전체 ${students.length}명 · ${mdLabel(today())} 기준'),
      const SizedBox(height: 18),
      Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
        SizedBox(
          width: 260,
          child: TextField(
            decoration: const InputDecoration(prefixIcon: Icon(LucideIcons.search, size: 18), hintText: '이름 또는 학번 검색'),
            onChanged: (v) => setState(() => q = v.trim()),
          ),
        ),
        _drop<int?>('학년', grade, [null, ...grades], (v) => v == null ? '전체 학년' : '$v학년', (v) => setState(() {
              grade = v;
              cls = null;
            })),
        _drop<int?>('반', cls, [null, ...classes], (v) => v == null ? '전체 반' : '$v반', (v) => setState(() => cls = v)),
        for (final f in ['전체', '입력함', '미입력', '주의'])
          Pill(label: f, on: filter == f, onTap: () => setState(() => filter = f)),
      ]),
      const SizedBox(height: 16),
      if (error != null)
        ErrorView(error!, onRetry: _load)
      else if (loading)
        const Loading()
      else
        Panel(
          padding: EdgeInsets.zero,
          radius: 16,
          child: LayoutBuilder(builder: (c, cons) {
            if (cons.maxWidth < 760) return _cards(r);
            return _table(r);
          }),
        ),
    ]);
  }

  Widget _drop<T>(String label, T value, List<T> items, String Function(T) text, ValueChanged<T> onChanged) => Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: C.white, border: Border.all(color: C.border), borderRadius: BorderRadius.circular(10)),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            value: value,
            hint: Text(label),
            items: [for (final i in items) DropdownMenuItem(value: i, child: Text(text(i)))],
            onChanged: (v) => onChanged(v as T),
          ),
        ),
      );

  Widget _head(String t, {String? sortKey, int flex = 1}) => Expanded(
        flex: flex,
        child: InkWell(
          onTap: sortKey == null
              ? null
              : () => setState(() {
                    if (sort == sortKey) {
                      asc = !asc;
                    } else {
                      sort = sortKey;
                      asc = true;
                    }
                  }),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(sort == sortKey ? '$t ${asc ? '▲' : '▼'}' : t,
                style: const TextStyle(fontSize: 13, color: C.sub, fontWeight: FontWeight.w700)),
          ),
        ),
      );

  Widget _table(List<Profile> r) => Column(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
          child: Row(children: [
            _head('학번', sortKey: '학번'),
            _head('이름', sortKey: '이름'),
            _head('오늘 입력'),
            _head('수면', sortKey: '수면'),
            _head('스트레스'),
            _head('몸 상태', flex: 2),
            _head('최근 코멘트'),
            const SizedBox(width: 90),
          ]),
        ),
        if (r.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Text('조건에 맞는 학생이 없어요.', style: TextStyle(color: C.sub))),
        for (final s in r) _row(s),
      ]);

  Widget _row(Profile s) {
    final l = logs[s.id];
    final lc = lastComment[s.id];
    Widget cell(Widget w, [int flex = 1]) => Expanded(flex: flex, child: w);
    return InkWell(
      onTap: () => _open(s),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: (l?.needsAttention ?? false) ? const Color(0xFFFFF8F4) : null,
          border: const Border(bottom: BorderSide(color: C.lineSoft)),
        ),
        child: Row(children: [
          cell(Text(s.loginId)),
          cell(Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700))),
          cell(l == null
              ? const Text('미입력', style: TextStyle(color: C.sub))
              : Text('${l.doneCount}/5', style: const TextStyle(color: C.primary, fontWeight: FontWeight.w700))),
          cell(Text(sleepText(l?.sleepHours),
              style: TextStyle(color: (l?.sleepHours ?? 99) < 6 ? C.warn : C.ink))),
          cell(Text(l?.stress ?? '-',
              style: TextStyle(color: l?.stress == '높음' ? C.warn : C.ink, fontWeight: l?.stress == '높음' ? FontWeight.w700 : null))),
          cell(Text((l?.symptoms.isEmpty ?? true) ? '-' : l!.symptomTexts.join(', '),
              style: TextStyle(color: (l?.symptoms.isNotEmpty ?? false) ? C.warn : C.ink)), 2),
          cell(Text(lc == null ? '-' : mdLabel(lc), style: const TextStyle(color: C.sub))),
          SizedBox(width: 90, child: TextButton(onPressed: () => _open(s), child: const Text('기록 보기'))),
        ]),
      ),
    );
  }

  Widget _cards(List<Profile> r) => Column(children: [
        if (r.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Text('조건에 맞는 학생이 없어요.', style: TextStyle(color: C.sub))),
        for (final s in r)
          ListTile(
            onTap: () => _open(s),
            leading: Initial(s.name, warn: logs[s.id]?.needsAttention ?? false),
            title: Text('${s.name}  ${s.loginId}'),
            subtitle: Text(logs[s.id] == null
                ? '오늘 미입력'
                : '수면 ${sleepText(logs[s.id]!.sleepHours)} · 스트레스 ${logs[s.id]!.stress ?? '-'}'
                    '${logs[s.id]!.symptoms.isEmpty ? '' : ' · ${logs[s.id]!.symptoms.join(', ')}'}'),
            trailing: const Icon(LucideIcons.chevronRight),
          ),
      ]);
}
