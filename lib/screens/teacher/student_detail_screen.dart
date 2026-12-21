import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../data/models.dart';
import '../../data/repo.dart';
import '../../ui/body_records.dart';
import '../../ui/log_detail.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'teacher_shell.dart';

class StudentDetailScreen extends StatefulWidget {
  final Profile me;
  final Profile student;
  final DateTime initialDate;
  const StudentDetailScreen({super.key, required this.me, required this.student, required this.initialDate});
  @override
  State<StudentDetailScreen> createState() => _StudentDetailScreenState();
}

class _StudentDetailScreenState extends State<StudentDetailScreen> {
  late DateTime date = widget.initialDate;
  Map<String, DailyLog> week = {};
  List<CommentItem> comments = [];
  List<Referral> refs = [];
  Map<String, List<CounselNote>> notes = {};
  bool loading = true;
  Object? error;
  final draft = TextEditingController();
  bool sending = false;
  int view = 0; // 0: 건강일기, 1: 신체·인바디

  Profile get s => widget.student;

  @override
  void initState() {
    super.initState();
    _load();
  }

  DateTime get weekEnd {
    final e = date.add(const Duration(days: 3));
    return e.isAfter(today()) ? today() : e;
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      final end = weekEnd;
      final start = end.subtract(const Duration(days: 6));
      final r = await Future.wait([
        Repo.logsBetween(s.id, start, end),
        Repo.commentsForStudent(s.id),
        Repo.referrals(studentId: s.id),
      ]);
      final rf = r[2] as List<Referral>;
      final ns = {for (final x in rf) x.id: await Repo.notes(x.id)};
      setState(() {
        week = {for (final l in r[0] as List<DailyLog>) ymd(l.date): l};
        comments = r[1] as List<CommentItem>;
        refs = rf;
        notes = ns;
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
    final log = week[ymd(date)];
    final end = weekEnd;
    final days = [for (var i = 6; i >= 0; i--) end.subtract(Duration(days: i))];
    final dayComments = log == null ? <CommentItem>[] : comments.where((c) => c.logId == log.id).toList();
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(28),
        children: [
          PageHeader(
            s.name,
            sub: '${s.classLabel} · 학번 ${s.loginId}',
            back: true,
            actions: [if (log?.needsAttention ?? false) const Badge2('주의')],
          ),
          const SizedBox(height: 18),
          Align(
            alignment: Alignment.centerLeft,
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('건강일기'), icon: Icon(LucideIcons.notebookPen, size: 18)),
                ButtonSegment(value: 1, label: Text('신체·인바디'), icon: Icon(LucideIcons.activity, size: 18)),
              ],
              selected: {view},
              onSelectionChanged: (v) => setState(() => view = v.first),
            ),
          ),
          const SizedBox(height: 18),
          if (view == 1)
            MaxWidth(
              width: 820,
              child: BodyRecordsPanel(studentId: s.id, viewer: BodyViewer.nurse),
            )
          else ...[
            // 날짜 고르기
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final d in days)
                  Semantics(
                    button: true,
                    selected: ymd(d) == ymd(date),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() => date = d),
                      child: Container(
                        width: 56,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: ymd(d) == ymd(date) ? C.primary : C.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: ymd(d) == ymd(date) ? C.primary : C.line),
                        ),
                        child: Column(
                          children: [
                            Text(
                              weekdayShort[d.weekday - 1],
                              style: TextStyle(fontSize: 12, color: ymd(d) == ymd(date) ? C.white : C.sub),
                            ),
                            Text(
                              '${d.day}',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: ymd(d) == ymd(date) ? C.white : C.ink,
                              ),
                            ),
                            Container(
                              width: 6,
                              height: 6,
                              margin: const EdgeInsets.only(top: 2),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: week[ymd(d)] == null
                                    ? Colors.transparent
                                    : (week[ymd(d)]!.needsAttention
                                          ? C.warn
                                          : (ymd(d) == ymd(date) ? C.white : C.primary)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                const SizedBox(width: 6),
                OutlinedButton.icon(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime(2025),
                      lastDate: today(),
                    );
                    if (d != null) {
                      setState(() => date = d);
                      _load();
                    }
                  },
                  icon: const Icon(LucideIcons.calendar, size: 18),
                  label: const Text('달력에서 고르기'),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (error != null)
              ErrorView(error!, onRetry: _load)
            else if (loading)
              const Loading()
            else
              LayoutBuilder(
                builder: (c, cons) {
                  final wide = cons.maxWidth >= 940;
                  final detail = log == null
                      ? Panel(
                          child: EmptyState(icon: 'empty_record', text: '${mdLabel(date)}에는 기록이 없어요.'),
                        )
                      : LogDetailView(log: log, wide: cons.maxWidth >= 700 && !wide);
                  final side = Column(
                    children: [_referralPanel(), const SizedBox(height: 12), _commentPanel(log, dayComments)],
                  );
                  if (!wide) return Column(children: [detail, const SizedBox(height: 12), side]);
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: detail),
                      const SizedBox(width: 16),
                      Expanded(flex: 2, child: side),
                    ],
                  );
                },
              ),
          ],
        ],
      ),
    );
  }

  // ---------------- 상담 의뢰 ----------------
  Widget _referralPanel() => Panel(
    padding: const EdgeInsets.all(18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('상담 의뢰', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        const Text('체크하면 해당 선생님께 알림이 가고, 그 선생님은 이 학생의 기록만 볼 수 있어요.', style: TextStyle(fontSize: 13, color: C.sub)),
        const SizedBox(height: 8),
        for (final kind in ['exercise', 'nutrition']) _refRow(kind),
      ],
    ),
  );

  Widget _refRow(String kind) {
    final r = refs.where((x) => x.kind == kind).firstOrNull;
    final label = kind == 'exercise' ? '맞춤형 운동 상담·지도 필요' : '영양 상담·교육 필요';
    final to = kind == 'exercise' ? '체육 선생님' : '영양 선생님';
    final memoC = TextEditingController(text: r?.memo ?? '');
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: C.lineSoft)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Checkbox(
                value: r != null,
                activeColor: C.primary,
                onChanged: (v) async {
                  try {
                    if (v == true) {
                      await Repo.createReferral(s.id, kind, memoC.text.trim());
                      if (mounted) toast(context, '$to께 의뢰를 보냈어요.');
                    } else {
                      if (!await confirm(context, '의뢰 취소', '$to께 보낸 의뢰와 상담 기록을 지울까요?', ok: '지우기', danger: true)) return;
                      await Repo.deleteReferral(r!.id);
                    }
                    _load();
                  } catch (e) {
                    if (mounted) toast(context, friendlyError(e));
                  }
                },
              ),
              Dot(kind == 'exercise' ? 'role_pe' : 'role_nutrition', size: 26),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
                    Text('→ $to', style: const TextStyle(fontSize: 12, color: C.sub)),
                  ],
                ),
              ),
              if (r != null)
                Badge2(
                  r.statusLabel,
                  bg: r.status == 'done' ? C.lineSoft : C.mint,
                  fg: r.status == 'done' ? C.sub : C.primaryDark,
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 48),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: memoC,
                  decoration: const InputDecoration(hintText: '선생님께 전할 메모 (선택)'),
                  onSubmitted: r == null
                      ? null
                      : (v) async {
                          await Repo.updateReferralMemo(r.id, v.trim());
                          if (mounted) toast(context, '메모를 저장했어요.');
                        },
                ),
                if (r != null) ...[
                  const SizedBox(height: 6),
                  for (final n in notes[r.id] ?? <CounselNote>[])
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '· ${n.body}  (${n.authorName ?? to}, ${whenLabel(n.createdAt)})',
                        style: const TextStyle(fontSize: 13, color: C.sub),
                      ),
                    ),
                  if ((notes[r.id] ?? []).isEmpty)
                    const Text('아직 상담 기록이 없어요.', style: TextStyle(fontSize: 13, color: C.sub)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- 코멘트 ----------------
  Widget _commentPanel(DailyLog? log, List<CommentItem> list) => Panel(
    padding: const EdgeInsets.all(18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('코멘트', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        if (log == null)
          const Text('기록이 있는 날에만 코멘트를 남길 수 있어요.', style: TextStyle(color: C.sub))
        else ...[
          if (list.isEmpty) const Text('이 날 기록에는 아직 코멘트가 없어요.', style: TextStyle(color: C.sub)),
          for (final c in list)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: C.mint, borderRadius: BorderRadius.circular(10)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.body, style: const TextStyle(height: 1.5)),
                  const SizedBox(height: 4),
                  Text(
                    '${c.authorName ?? ''} · ${whenLabel(c.createdAt)} · ${c.readAt == null ? '학생이 아직 안 읽음' : '학생이 읽음'}',
                    style: const TextStyle(fontSize: 12, color: C.sub),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          LabeledField(
            '학생에게 남길 말',
            TextField(
              controller: draft,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(hintText: '예: 시험 기간이라도 6시간은 꼭 자도록 해요.'),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: sending
                ? null
                : () async {
                    if (draft.text.trim().isEmpty) return;
                    setState(() => sending = true);
                    try {
                      await Repo.addComment(log.id!, s.id, draft.text.trim());
                      draft.clear();
                      if (mounted) toast(context, '코멘트를 보냈어요. 학생 앱에 알림이 떠요.');
                      await _load();
                    } catch (e) {
                      if (mounted) toast(context, friendlyError(e));
                    } finally {
                      if (mounted) setState(() => sending = false);
                    }
                  },
            child: const Text('코멘트 보내기 (학생에게 알림)'),
          ),
        ],
      ],
    ),
  );
}
