import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../ui/body_records.dart';
import '../../ui/photo.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'teacher_shell.dart';

/// 체육·영양 선생님: 의뢰받은 학생 목록
class ReferralListScreen extends StatefulWidget {
  final Profile me;
  const ReferralListScreen({super.key, required this.me});
  @override
  State<ReferralListScreen> createState() => _ReferralListScreenState();
}

class _ReferralListScreenState extends State<ReferralListScreen> {
  late Future<List<Referral>> f = Repo.referrals();
  bool showDone = false;

  bool get pe => widget.me.role == 'pe';

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(28), children: [
      PageHeader(pe ? '맞춤형 운동 상담·지도 의뢰 학생' : '영양 상담·교육 의뢰 학생', sub: widget.me.roleLabel),
      const SizedBox(height: 6),
      const Text('이 화면에는 보건 선생님이 의뢰한 학생만 보여요.', style: TextStyle(color: C.sub)),
      const SizedBox(height: 16),
      Row(children: [
        Pill(label: '진행 중', on: !showDone, onTap: () => setState(() => showDone = false)),
        const SizedBox(width: 8),
        Pill(label: '완료', on: showDone, onTap: () => setState(() => showDone = true)),
      ]),
      const SizedBox(height: 16),
      FutureBuilder<List<Referral>>(
        future: f,
        builder: (c, s) {
          if (s.hasError) return ErrorView(s.error!, onRetry: () => setState(() => f = Repo.referrals()));
          if (!s.hasData) return const Loading();
          final list = s.data!.where((r) => (r.status == 'done') == showDone).toList();
          if (list.isEmpty) {
            return Panel(child: EmptyState(icon: pe ? 'role_pe' : 'role_nutrition', text: showDone ? '완료한 상담이 없어요.' : '지금 의뢰받은 학생이 없어요.'));
          }
          return Column(children: [
            for (final r in list) ...[
              Panel(
                radius: 16,
                child: Row(children: [
                  Initial(r.student?.name ?? '?'),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text.rich(TextSpan(children: [
                        TextSpan(text: r.student?.name ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        TextSpan(text: '  ${r.student?.classLabel ?? ''}', style: const TextStyle(color: C.sub, fontSize: 13)),
                      ])),
                      const SizedBox(height: 4),
                      Text('보건 선생님 메모 · ${mdLabel(r.createdAt)} 의뢰', style: const TextStyle(fontSize: 12, color: C.sub)),
                      Text((r.memo ?? '').isEmpty ? '메모 없음' : r.memo!, style: const TextStyle(height: 1.5)),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  Badge2(r.statusLabel,
                      bg: r.status == 'requested' ? C.warn : (r.status == 'done' ? C.lineSoft : C.mint),
                      fg: r.status == 'requested' ? C.white : (r.status == 'done' ? C.sub : C.primaryDark)),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size(64, 44)),
                    onPressed: () => Navigator.of(context)
                        .push(MaterialPageRoute(builder: (_) => ReferralDetailScreen(me: widget.me, referral: r)))
                        .then((_) => setState(() => f = Repo.referrals())),
                    child: const Text('열기'),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
            ],
          ]);
        },
      ),
      const SizedBox(height: 8),
      const Text("상담이 끝나면 진행 상태를 '완료'로 바꿔 주세요. 완료한 학생은 완료 탭에서 다시 볼 수 있어요.",
          style: TextStyle(fontSize: 13, color: C.sub)),
    ]);
  }
}

/// 체육·영양 선생님: 학생 상세 (관련 기록만)
class ReferralDetailScreen extends StatefulWidget {
  final Profile me;
  final Referral referral;
  const ReferralDetailScreen({super.key, required this.me, required this.referral});
  @override
  State<ReferralDetailScreen> createState() => _ReferralDetailScreenState();
}

class _ReferralDetailScreenState extends State<ReferralDetailScreen> {
  List<DailyLog> logs = [];
  List<CounselNote> notes = [];
  late String status = widget.referral.status;
  bool loading = true;
  Object? error;
  final draft = TextEditingController();

  bool get pe => widget.me.role == 'pe';
  Referral get r => widget.referral;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      final res = await Future.wait([
        Repo.referralLogs(r.studentId, today().subtract(const Duration(days: 6)), today()),
        Repo.notes(r.id),
      ]);
      setState(() {
        logs = res[0] as List<DailyLog>;
        notes = res[1] as List<CounselNote>;
        error = null;
      });
    } catch (e) {
      setState(() => error = e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = r.student;
    return Scaffold(
      body: ListView(padding: const EdgeInsets.all(28), children: [
        PageHeader(st?.name ?? '', sub: st?.classLabel, back: true),
        const SizedBox(height: 16),
        Panel(
          radius: 16,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Dot('role_nurse', size: 36),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('보건 선생님 의뢰 · ${mdLabel(r.createdAt)}', style: const TextStyle(fontSize: 13, color: C.sub)),
                const SizedBox(height: 4),
                Text('${r.kindLabel}이 필요해요. ${r.memo ?? ''}', style: const TextStyle(height: 1.5)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        if (error != null)
          ErrorView(error!, onRetry: _load)
        else if (loading)
          const Loading()
        else ...[
          _stats(),
          const SizedBox(height: 16),
          BodyRecordsPanel(studentId: widget.referral.studentId, viewer: BodyViewer.referral),
          const SizedBox(height: 16),
          LayoutBuilder(builder: (c, cons) {
            final table = _table();
            final counsel = _counsel();
            if (cons.maxWidth < 900) return Column(children: [table, const SizedBox(height: 16), counsel]);
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(flex: 3, child: table),
              const SizedBox(width: 16),
              Expanded(flex: 2, child: counsel),
            ]);
          }),
        ],
      ]),
    );
  }

  Widget _stats() {
    final n = logs.length;
    List<(String, String)> items;
    if (pe) {
      final exDays = logs.where((l) => l.doneExercise).length;
      final avgEx = n == 0 ? 0 : (logs.fold(0, (a, l) => a + l.exerciseMinutes) / n).round();
      final sl = logs.where((l) => l.sleepHours != null).toList();
      final avgSleep = sl.isEmpty ? null : sl.fold(0.0, (a, l) => a + l.sleepHours!) / sl.length;
      items = [
        ('평균 운동', '$avgEx분/일'),
        ('운동한 날', '$exDays일 / $n일'),
        ('평균 수면', avgSleep == null ? '-' : sleepText((avgSleep * 6).round() / 6)),
      ];
    } else {
      final skip = logs.where((l) => !l.meals['아침']!.hasContent).length;
      final avgW = n == 0 ? 0.0 : logs.fold(0.0, (a, l) => a + l.waterCups) / n;
      final caf = logs.where((l) => (l.drinks['카페인 음료'] ?? 0) > 0).length;
      items = [
        ('아침 거른 날', '$skip일 / $n일'),
        ('평균 물', '${fmt((avgW * 2).round() / 2)}컵'),
        ('카페인 음료', '$n일 중 $caf일'),
      ];
    }
    return Wrap(spacing: 12, runSpacing: 12, children: [
      for (final i in items)
        SizedBox(
          width: 220,
          child: Panel(
            radius: 16,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(i.$1, style: const TextStyle(color: C.sub, fontSize: 14)),
              Text(i.$2, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
    ]);
  }

  Widget _table() {
    final heads = pe ? ['날짜', '운동', '시간', '강도', '수면'] : ['날짜', '아침', '점심', '저녁', '간식', '물', '음료'];
    final flex = pe ? [1, 3, 1, 1, 1] : [1, 2, 2, 2, 2, 1, 2];
    List<Widget> cells(DailyLog l) {
      final d = '${l.date.month}/${l.date.day} (${weekdayShort[l.date.weekday - 1]})';
      if (pe) {
        final ex = l.exercises.values.where((e) => e.hasContent).toList();
        return [
          Text(d),
          Text(ex.isEmpty ? '안 함' : ex.map((e) => '${e.timeSlot} ${e.kindText}').join(', ')),
          Text(ex.isEmpty ? '-' : '${l.exerciseMinutes}분'),
          Text(ex.isEmpty ? '-' : ex.map((e) => e.intensity ?? '-').join('/')),
          Text(sleepText(l.sleepHours), style: TextStyle(color: (l.sleepHours ?? 99) < 6 ? C.warn : C.ink)),
        ];
      }
      Widget meal(List<String> slots) {
        final ms = slots.map((s) => l.meals[s]!).where((m) => m.hasContent).toList();
        if (ms.isEmpty) return Text(slots.first == '아침' ? '안 먹음' : '-', style: const TextStyle(color: C.sub));
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(ms.map((m) => m.foodText.isEmpty ? '(사진)' : m.foodText).join(' / '), style: const TextStyle(fontSize: 13)),
          if (ms.any((m) => m.photos.isNotEmpty))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Wrap(spacing: 4, runSpacing: 4, children: [
                for (final m in ms) for (final p in m.photos) PhotoThumb(p, size: 40),
              ]),
            ),
        ]);
      }

      return [
        Text(d),
        meal(['아침']),
        meal(['점심']),
        meal(['저녁']),
        meal(['간식1', '간식2', '간식3']),
        Text('${fmt(l.waterCups)}컵'),
        Text(l.drinksText.isEmpty ? '-' : l.drinksText, style: const TextStyle(fontSize: 13)),
      ];
    }

    return Panel(
      radius: 16,
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(pe ? '운동 · 수면 기록 (최근 7일)' : '식사 · 물 · 음료 기록 (최근 7일)',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: pe ? 520 : 760, maxWidth: pe ? 900 : 1100),
            child: IntrinsicWidth(
              child: Column(children: [
                Row(children: [
                  for (final (i, h) in heads.indexed)
                    Expanded(
                        flex: flex[i],
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(h, style: const TextStyle(color: C.sub, fontWeight: FontWeight.w700, fontSize: 13)),
                        )),
                ]),
                if (logs.isEmpty)
                  const Padding(padding: EdgeInsets.all(20), child: Text('최근 7일 동안 기록이 없어요.', style: TextStyle(color: C.sub))),
                for (final l in logs)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.lineSoft))),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      for (final (i, w) in cells(l).indexed)
                        Expanded(flex: flex[i], child: Padding(padding: const EdgeInsets.only(right: 8), child: w)),
                    ]),
                  ),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(children: [
          const Icon(LucideIcons.info, size: 16, color: C.sub),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
                '${widget.me.roleLabel}은 이 학생의 ${pe ? '운동 · 수면' : '식사 · 물 · 음료'} 기록만 볼 수 있어요. 스트레스, 몸 상태, 학생이 보건 선생님께 남긴 말은 보이지 않아요.',
                style: const TextStyle(fontSize: 12, color: C.sub)),
          ),
        ]),
      ]),
    );
  }

  Widget _counsel() => Panel(
        radius: 16,
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('상담 기록', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          const Text('진행 상태', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [
            for (final e in statusLabels.entries)
              Pill(
                label: e.value,
                on: status == e.key,
                onTap: () async {
                  try {
                    await Repo.setReferralStatus(r.id, e.key);
                    setState(() => status = e.key);
                  } catch (err) {
                    if (mounted) toast(context, friendlyError(err));
                  }
                },
              ),
          ]),
          const SizedBox(height: 14),
          if (notes.isEmpty) const Text('아직 상담 기록이 없어요.', style: TextStyle(color: C.sub)),
          for (final n in notes)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: C.mint, borderRadius: BorderRadius.circular(10)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(n.body, style: const TextStyle(height: 1.5)),
                Text('${n.authorName ?? ''} · ${whenLabel(n.createdAt)}', style: const TextStyle(fontSize: 12, color: C.sub)),
              ]),
            ),
          const SizedBox(height: 8),
          LabeledField(
            '상담 내용',
            TextField(
              controller: draft,
              minLines: 3,
              maxLines: 6,
              decoration: InputDecoration(
                  hintText: pe ? '예: 점심시간 걷기 15분부터 시작하기로 함' : '예: 아침에 우유와 바나나라도 먹기로 약속함'),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: () async {
              if (draft.text.trim().isEmpty) return;
              try {
                await Repo.addNote(r.id, draft.text.trim());
                if (status == 'requested') {
                  await Repo.setReferralStatus(r.id, 'in_progress');
                  status = 'in_progress';
                }
                draft.clear();
                _load();
              } catch (e) {
                if (mounted) toast(context, friendlyError(e));
              }
            },
            child: const Text('저장 (보건 선생님도 볼 수 있어요)'),
          ),
        ]),
      );
}
