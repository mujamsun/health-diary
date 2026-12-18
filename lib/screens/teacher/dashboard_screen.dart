import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../ui/log_detail.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'student_detail_screen.dart';
import 'teacher_shell.dart';

class DashboardScreen extends StatefulWidget {
  final Profile me;
  const DashboardScreen({super.key, required this.me});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  DateTime date = today();
  bool showCal = false;
  DateTime calMonth = DateTime(today().year, today().month, 1);
  Map<DateTime, int> counts = {};
  List<Profile> students = [];
  Map<String, DailyLog> logs = {};
  List<Referral> refs = [];
  bool loading = true;
  Object? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      final r = await Future.wait([Repo.students(), Repo.logsOn(date), Repo.referrals()]);
      setState(() {
        students = r[0] as List<Profile>;
        logs = r[1] as Map<String, DailyLog>;
        refs = r[2] as List<Referral>;
        error = null;
      });
    } catch (e) {
      setState(() => error = e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _loadCounts() async {
    try {
      final c = await Repo.inputCounts(calMonth, DateTime(calMonth.year, calMonth.month + 1, 0));
      setState(() => counts = c);
    } catch (_) {}
  }

  void _open(Profile p) => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => StudentDetailScreen(me: widget.me, student: p, initialDate: date)))
      .then((_) => _load());

  @override
  Widget build(BuildContext context) {
    final isToday = ymd(date) == ymd(today());
    final total = students.length;
    final done = students.where((s) => logs.containsKey(s.id)).length;
    final pct = total == 0 ? 0 : (done * 100 / total).round();
    final alerts = students.where((s) => logs[s.id]?.needsAttention ?? false).toList();
    final missing = students.where((s) => !logs.containsKey(s.id)).toList();
    final activeRefs = refs.where((r) => r.status != 'done').toList();

    return ListView(padding: const EdgeInsets.fromLTRB(28, 28, 28, 28), children: [
      PageHeader(
        isToday ? '오늘 현황' : '${mdLabel(date)} 현황',
        sub: mdwLabel(date),
        actions: [
          IconButton.outlined(
            tooltip: '달력에서 날짜 고르기',
            isSelected: showCal,
            onPressed: () {
              setState(() => showCal = !showCal);
              if (showCal) _loadCounts();
            },
            icon: const Icon(LucideIcons.calendar),
            style: IconButton.styleFrom(minimumSize: const Size(44, 44)),
          ),
          if (!isToday)
            OutlinedButton(
                onPressed: () {
                  setState(() => date = today());
                  _load();
                },
                child: const Text('오늘로 돌아가기')),
          if (isToday)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(side: const BorderSide(color: C.primary), foregroundColor: C.primaryDark),
              onPressed: missing.isEmpty
                  ? null
                  : () async {
                      if (!await confirm(context, '미입력 학생에게 알림',
                          '오늘 기록을 아직 안 한 학생 ${missing.length}명에게 앱 알림을 보낼까요?', ok: '보내기')) {
                        return;
                      }
                      try {
                        final n = await Repo.notifyMissing(date);
                        if (context.mounted) toast(context, '$n명에게 알림을 보냈어요.');
                      } catch (e) {
                        if (context.mounted) toast(context, friendlyError(e));
                      }
                    },
              icon: const Icon(LucideIcons.bell, size: 18),
              label: const Text('미입력 학생에게 알림 보내기'),
            ),
        ],
      ),
      const SizedBox(height: 20),
      if (showCal) ...[
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('날짜를 누르면 그날의 현황을 볼 수 있어요. 칸 안 숫자는 입력률이에요.',
                style: TextStyle(fontSize: 13, color: C.sub)),
            const SizedBox(height: 8),
            MonthCalendar(
              month: calMonth,
              selected: date,
              cellHeight: 64,
              onMonth: (m) {
                setState(() => calMonth = m);
                _loadCounts();
              },
              onSelect: (d) {
                setState(() {
                  date = d;
                  showCal = false;
                });
                _load();
              },
              cell: (d, s) {
                final c = counts[d];
                return Padding(
                  padding: const EdgeInsets.all(6),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${d.day}', style: TextStyle(fontWeight: FontWeight.w700, color: s ? C.white : C.ink)),
                    const Spacer(),
                    if (c != null && total > 0)
                      Text('${(c * 100 / total).round()}%',
                          style: TextStyle(fontSize: 12, color: s ? C.white : C.primaryDark)),
                  ]),
                );
              },
            ),
          ]),
        ),
        const SizedBox(height: 20),
      ],
      if (error != null)
        ErrorView(error!, onRetry: _load)
      else if (loading)
        const Loading()
      else ...[
        LayoutBuilder(builder: (c, cons) {
          final cards = [
            _statCard('입력한 학생', '$done', ' / $total명 · $pct%', child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: total == 0 ? 0 : done / total, minHeight: 8, backgroundColor: C.track, color: C.primary),
            )),
            _statCard('주의가 필요한 학생', '${alerts.length}', '명', sub: '스트레스 높음 또는 증상 체크', warn: alerts.isNotEmpty),
            _statCard('체육·영양 선생님께 보낸 의뢰', '${activeRefs.length}', '건 진행 중',
                sub: '운동 ${activeRefs.where((r) => r.kind == 'exercise').length}건 · 영양 ${activeRefs.where((r) => r.kind == 'nutrition').length}건'),
          ];
          if (cons.maxWidth < 700) {
            return Column(children: [for (final w in cards) Padding(padding: const EdgeInsets.only(bottom: 12), child: w)]);
          }
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final (i, w) in cards.indexed) ...[Expanded(child: w), if (i < 2) const SizedBox(width: 16)],
          ]);
        }),
        const SizedBox(height: 20),
        LayoutBuilder(builder: (c, cons) {
          final a = _alertsPanel(alerts);
          final m = _missingPanel(missing);
          if (cons.maxWidth < 900) return Column(children: [a, const SizedBox(height: 16), m]);
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 3, child: a),
            const SizedBox(width: 16),
            Expanded(flex: 2, child: m),
          ]);
        }),
      ],
    ]);
  }

  Widget _statCard(String title, String big, String unit, {String? sub, bool warn = false, Widget? child}) => Panel(
        radius: 16,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 14, color: C.sub, fontWeight: FontWeight.w500)),
          const SizedBox(height: 6),
          Text.rich(TextSpan(children: [
            TextSpan(
                text: big, style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700, color: warn ? C.warn : C.ink)),
            TextSpan(text: unit, style: const TextStyle(fontSize: 15, color: C.sub)),
          ])),
          if (sub != null) Text(sub, style: const TextStyle(fontSize: 13, color: C.sub)),
          if (child != null) ...[const SizedBox(height: 10), child],
        ]),
      );

  Widget _alertsPanel(List<Profile> alerts) => Panel(
        radius: 16,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(LucideIcons.triangleAlert, color: C.warn, size: 20),
            const SizedBox(width: 8),
            const Text('주의가 필요한 학생', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 8),
          if (alerts.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('주의가 필요한 학생이 없어요.', style: TextStyle(color: C.sub))),
          for (final s in alerts) _alertRow(s, logs[s.id]!),
        ]),
      );

  Widget _alertRow(Profile s, DailyLog l) {
    final tags = <String>[
      if (l.stress == '높음') '스트레스 높음',
      ...l.symptomTexts,
      if ((l.sleepHours ?? 99) < 6) '수면 ${sleepText(l.sleepHours)}',
    ];
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.lineSoft))),
      child: Row(children: [
        Initial(s.name, warn: true),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(children: [
              TextSpan(text: s.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              TextSpan(text: '  ${s.loginId}', style: const TextStyle(color: C.sub, fontSize: 13)),
            ])),
            const SizedBox(height: 4),
            Wrap(spacing: 6, runSpacing: 4, children: [
              for (final t in tags) Badge2(t, bg: C.warnBg, fg: C.warn),
            ]),
          ]),
        ),
        TextButton(onPressed: () => _open(s), child: const Text('기록 보기')),
      ]),
    );
  }

  Widget _missingPanel(List<Profile> missing) => Panel(
        radius: 16,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('입력 안 한 학생 (${missing.length}명)', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (missing.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('모두 입력했어요.', style: TextStyle(color: C.sub))),
          for (final s in missing.take(40))
            InkWell(
              onTap: () => _open(s),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.lineSoft))),
                child: Row(children: [
                  Expanded(child: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w500))),
                  Text(s.loginId, style: const TextStyle(color: C.sub)),
                ]),
              ),
            ),
          if (missing.length > 40)
            Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('외 ${missing.length - 40}명은 학생 목록에서 볼 수 있어요.', style: const TextStyle(color: C.sub))),
        ]),
      );
}
