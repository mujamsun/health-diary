import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../data/missions.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../ui/stars.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'teacher_shell.dart';

/// 보건 선생님: 미션 목록과 학생별 별점
class MissionListScreen extends StatefulWidget {
  const MissionListScreen({super.key});
  @override
  State<MissionListScreen> createState() => _MissionListScreenState();
}

class _MissionListScreenState extends State<MissionListScreen> {
  late Future<(MissionList, List<StarTotal>)> f = _load();
  int view = 0; // 0: 미션, 1: 학생별 별점

  Future<(MissionList, List<StarTotal>)> _load() async {
    final r = await Future.wait([MissionRepo.all(), MissionRepo.starTotals()]);
    return (r[0] as MissionList, r[1] as List<StarTotal>);
  }

  void _reload() => setState(() => f = _load());

  Future<void> _push(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(28), children: [
        PageHeader('오늘의 미션', sub: '목표를 정해 보내면 학생이 매일 다 했다고 표시해요', actions: [
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(64, 44)),
            onPressed: () => _push(const MissionCreateScreen()),
            icon: const Icon(LucideIcons.plus, size: 18),
            label: const Text('새 미션'),
          ),
        ]),
        const SizedBox(height: 18),
        Wrap(spacing: 8, children: [
          Pill(label: '미션', on: view == 0, onTap: () => setState(() => view = 0)),
          Pill(label: '학생별 별점', on: view == 1, onTap: () => setState(() => view = 1)),
        ]),
        const SizedBox(height: 16),
        FutureBuilder<(MissionList, List<StarTotal>)>(
          future: f,
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) return const Loading();
            if (s.hasError) {
              final e = s.error!;
              return ErrorView(
                  MissionRepo.notInstalled(e) ? '서버에 미션 기능이 아직 설치되지 않았어요. Supabase에서 미션 SQL을 실행해 주세요.' : e,
                  onRetry: _reload);
            }
            final (list, totals) = s.data!;
            return view == 0 ? _missions(list) : _totals(totals);
          },
        ),
      ]);

  Widget _missions(MissionList d) {
    if (d.missions.isEmpty) {
      return const Panel(child: EmptyState(icon: 'empty_record', text: '아직 보낸 미션이 없어요.\n새 미션을 눌러 목표를 정해 보세요.'));
    }
    return Column(children: [
      for (final m in d.missions)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Material(
            color: C.white,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _push(MissionProgressScreen(mission: m, today: d.today)),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        Text(m.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                        if (m.isActive(d.today))
                          const Badge2('진행 중', bg: C.mint, fg: C.primaryDark)
                        else
                          Badge2(m.isOver(d.today) ? '끝남' : '예정', bg: C.lineSoft, fg: C.sub),
                        StarCount(m.stars, size: 14),
                      ]),
                      const SizedBox(height: 4),
                      Text(m.amount),
                      Text('${m.goalText} · ${m.rangeText}', style: const TextStyle(fontSize: 13, color: C.sub)),
                      const SizedBox(height: 8),
                      Text(
                        [
                          if (m.isActive(d.today)) '오늘 표시 ${m.checkedToday}명',
                          '완수 ${m.completedCount}명',
                          '받은 학생 ${m.members}명',
                        ].join(' · '),
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                      ),
                    ]),
                  ),
                  const Icon(LucideIcons.chevronRight, color: C.sub),
                ]),
              ),
            ),
          ),
        ),
    ]);
  }

  Widget _totals(List<StarTotal> list) => Panel(
        radius: 16,
        child: list.isEmpty
            ? const Text('아직 별을 받은 학생이 없어요.', style: TextStyle(color: C.sub))
            : Column(children: [
                for (final (i, t) in list.indexed)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                        border: i == 0 ? null : const Border(top: BorderSide(color: C.lineSoft))),
                    child: Row(children: [
                      Initial(t.name),
                      const SizedBox(width: 12),
                      Expanded(child: _nameText(t.name, t.loginId)),
                      Text('미션 ${t.missions}개 완수', style: const TextStyle(fontSize: 13, color: C.sub)),
                      const SizedBox(width: 12),
                      StarCount(t.stars),
                    ]),
                  ),
              ]),
      );
}

Widget _nameText(String name, String loginId) => Text.rich(TextSpan(children: [
      TextSpan(text: name, style: const TextStyle(fontWeight: FontWeight.w700)),
      TextSpan(text: '  $loginId', style: const TextStyle(color: C.sub, fontSize: 13)),
    ]));

/// 미션 하나의 학생별 진행
class MissionProgressScreen extends StatefulWidget {
  final Mission mission;
  final DateTime today;
  const MissionProgressScreen({super.key, required this.mission, required this.today});
  @override
  State<MissionProgressScreen> createState() => _MissionProgressScreenState();
}

class _MissionProgressScreenState extends State<MissionProgressScreen> {
  late Future<List<MemberProgress>> f = MissionRepo.progress(widget.mission.id);

  Mission get m => widget.mission;

  Future<void> _delete() async {
    if (!await confirm(context, '미션 지우기', '학생들이 보낸 표시도 함께 지워져요. 이미 받은 별점은 남아요.', ok: '지우기', danger: true)) return;
    try {
      await MissionRepo.delete(m.id);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: ListView(padding: const EdgeInsets.all(28), children: [
          PageHeader(m.title, sub: '${m.goalText} · ${m.rangeText}', back: true, actions: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: C.warn),
              onPressed: _delete,
              icon: const Icon(LucideIcons.trash2, size: 18),
              label: const Text('미션 지우기'),
            ),
          ]),
          const SizedBox(height: 18),
          Panel(
            radius: 16,
            child: Row(children: [
              Expanded(child: Text('하루 목표: ${m.amount}')),
              const Text('완수하면 ', style: TextStyle(color: C.sub)),
              StarCount(m.stars),
            ]),
          ),
          const SizedBox(height: 12),
          FutureBuilder<List<MemberProgress>>(
            future: f,
            builder: (c, s) {
              if (s.hasError) {
                return ErrorView(s.error!, onRetry: () => setState(() => f = MissionRepo.progress(m.id)));
              }
              if (!s.hasData) return const Loading();
              return Panel(
                radius: 16,
                child: Column(children: [for (final (i, p) in s.data!.indexed) _row(p, first: i == 0)]),
              );
            },
          ),
        ]),
      );

  Widget _row(MemberProgress p, {required bool first}) => Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(border: first ? null : const Border(top: BorderSide(color: C.lineSoft))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: _nameText(p.name, p.loginId)),
            if (p.completed)
              const Badge2('완수', bg: C.mint, fg: C.primaryDark)
            else if (m.isActive(widget.today))
              Text(p.dates.contains(ymd(widget.today)) ? '오늘 다 했어요' : '오늘 아직',
                  style: TextStyle(
                      fontSize: 13, color: p.dates.contains(ymd(widget.today)) ? C.primaryDark : C.sub)),
            const SizedBox(width: 12),
            Text('${p.dates.length} / ${m.goalDays}일',
                style: const TextStyle(fontSize: 14, color: C.primary, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
                value: p.dates.length / m.goalDays, minHeight: 6, backgroundColor: C.track, color: C.primary),
          ),
        ]),
      );
}

/// 새 미션 만들기
class MissionCreateScreen extends StatefulWidget {
  const MissionCreateScreen({super.key});
  @override
  State<MissionCreateScreen> createState() => _MissionCreateScreenState();
}

class _MissionCreateScreenState extends State<MissionCreateScreen> {
  final title = TextEditingController();
  final amount = TextEditingController();
  int weeks = 2, days = 0, stars = 1;
  int? goal; // null: 매일
  DateTime start = today();
  List<Profile>? students;
  Object? error;
  final picked = <String>{};
  int? grade, cls;
  bool saving = false;

  int get total => weeks * 7 + days;
  int get goalDays => (goal ?? total).clamp(1, total < 1 ? 1 : total);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    title.dispose();
    amount.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Repo.students();
      if (mounted) setState(() => students = r);
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
  }

  Future<void> _save() async {
    final problem = title.text.trim().isEmpty
        ? '미션 이름을 적어 주세요.'
        : amount.text.trim().isEmpty
            ? '하루에 얼만큼 할지 적어 주세요.'
            : total < 1
                ? '기간을 하루 이상으로 정해 주세요.'
                : picked.isEmpty
                    ? '미션을 받을 학생을 골라 주세요.'
                    : null;
    if (problem != null) return toast(context, problem);
    setState(() => saving = true);
    try {
      await MissionRepo.create(
        title: title.text.trim(),
        amount: amount.text.trim(),
        start: start,
        weeks: weeks,
        days: days,
        goalDays: goalDays,
        stars: stars,
        studentIds: picked.toList(),
      );
      if (!mounted) return;
      toast(context, '${picked.length}명에게 미션을 보냈어요.');
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        toast(context, friendlyError(e));
        setState(() => saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: ListView(padding: const EdgeInsets.all(28), children: [
          const PageHeader('새 미션', sub: '오늘의 미션', back: true),
          const SizedBox(height: 18),
          MaxWidth(
            width: 720,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Panel(
                radius: 16,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  LabeledField('미션 이름',
                      TextField(controller: title, decoration: const InputDecoration(hintText: '예: 물 많이 마시기'))),
                  const SizedBox(height: 16),
                  LabeledField('하루에 얼만큼',
                      TextField(controller: amount, decoration: const InputDecoration(hintText: '예: 물 8컵'))),
                  const SizedBox(height: 16),
                  LabeledField(
                    '기간',
                    Wrap(spacing: 20, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      _Stepper(value: weeks, unit: '주', max: 52, onChanged: (v) => setState(() => weeks = v)),
                      _Stepper(value: days, unit: '일', max: 6, onChanged: (v) => setState(() => days = v)),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final d = await showDatePicker(
                            context: context,
                            initialDate: start,
                            firstDate: today(),
                            lastDate: today().add(const Duration(days: 365)),
                          );
                          if (d != null) setState(() => start = d);
                        },
                        icon: const Icon(LucideIcons.calendar, size: 18),
                        label: Text('${mdLabel(start)}부터'),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  if (total > 0) ...[
                    LabeledField(
                      '며칠 해내면 완수인가요?',
                      Wrap(spacing: 12, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        _Stepper(
                            value: goalDays,
                            unit: '일',
                            min: 1,
                            max: total,
                            onChanged: (v) => setState(() => goal = v == total ? null : v)),
                        Text(
                            goalDays == total
                                ? '$total일 동안 하루도 빠짐없이'
                                : '$total일 중 $goalDays일 (${total - goalDays}일은 빠져도 괜찮아요)',
                            style: const TextStyle(color: C.sub, fontSize: 14)),
                      ]),
                    ),
                    const SizedBox(height: 16),
                  ],
                  LabeledField(
                    '완수하면 받는 별점',
                    Row(children: [
                      for (var i = 1; i <= 5; i++)
                        IconButton(
                          tooltip: '별 $i개',
                          onPressed: () => setState(() => stars = i),
                          icon: Icon(i <= stars ? Icons.star_rounded : Icons.star_outline_rounded,
                              color: i <= stars ? starColor : C.border, size: 30),
                        ),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              _studentPanel(),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: saving ? null : _save,
                child: Text(picked.isEmpty ? '미션 보내기' : '${picked.length}명에게 미션 보내기'),
              ),
            ]),
          ),
        ]),
      );

  Widget _studentPanel() {
    final all = students;
    if (all == null) {
      return Panel(
        radius: 16,
        child: error == null
            ? const Loading()
            : ErrorView(error!, onRetry: () {
                setState(() => error = null);
                _load();
              }),
      );
    }
    final grades = all.map((s) => s.grade).whereType<int>().toSet().toList()..sort();
    final classes =
        all.where((s) => s.grade == grade).map((s) => s.classNo).whereType<int>().toSet().toList()..sort();
    final shown =
        all.where((s) => (grade == null || s.grade == grade) && (cls == null || s.classNo == cls)).toList();
    final allOn = shown.isNotEmpty && shown.every((s) => picked.contains(s.id));
    return Panel(
      radius: 16,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionTitle('받을 학생',
            trailing: Text('${picked.length}명 고름', style: const TextStyle(color: C.primary, fontWeight: FontWeight.w700))),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final g in <int?>[null, ...grades])
            Pill(
              label: g == null ? '전체 학년' : '$g학년',
              on: grade == g,
              onTap: () => setState(() {
                grade = g;
                cls = null;
              }),
            ),
        ]),
        if (grade != null) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final k in <int?>[null, ...classes])
              Pill(label: k == null ? '전체 반' : '$k반', on: cls == k, onTap: () => setState(() => cls = k)),
          ]),
        ],
        const SizedBox(height: 8),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          activeColor: C.primary,
          value: allOn,
          title: Text('보이는 학생 ${shown.length}명 모두', style: const TextStyle(fontWeight: FontWeight.w700)),
          onChanged: shown.isEmpty
              ? null
              : (v) => setState(() {
                    final ids = shown.map((s) => s.id);
                    v == true ? picked.addAll(ids) : picked.removeAll(ids);
                  }),
        ),
        const Divider(height: 1, color: C.lineSoft),
        SizedBox(
          height: (shown.length * 48.0).clamp(0, 336),
          child: ListView.builder(
            itemCount: shown.length,
            itemExtent: 48,
            itemBuilder: (c, i) {
              final s = shown[i];
              return Material(
                color: C.white,
                child: CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: C.primary,
                  value: picked.contains(s.id),
                  title: _nameText(s.name, s.loginId),
                  onChanged: (v) => setState(() => v == true ? picked.add(s.id) : picked.remove(s.id)),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}

/// − 2주 + 조절기
class _Stepper extends StatelessWidget {
  final int value;
  final String unit;
  final int min, max;
  final ValueChanged<int> onChanged;
  const _Stepper({required this.value, required this.unit, this.min = 0, required this.max, required this.onChanged});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton.outlined(
          tooltip: '$unit 줄이기',
          onPressed: value <= min ? null : () => onChanged(value - 1),
          icon: const Icon(LucideIcons.minus, size: 18),
        ),
        SizedBox(
          width: 56,
          child: Text('$value$unit',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ),
        IconButton.outlined(
          tooltip: '$unit 늘리기',
          onPressed: value >= max ? null : () => onChanged(value + 1),
          icon: const Icon(LucideIcons.plus, size: 18),
        ),
      ]);
}
