import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../ui/account_sheet.dart';
import '../../ui/push_card.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'mission_screen.dart';

class HomeScreen extends StatefulWidget {
  final Profile me;
  final ValueChanged<int> onGo;
  const HomeScreen({super.key, required this.me, required this.onGo});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeData {
  final DailyLog log;
  final List<CommentItem> comments;
  final List<AppNotification> notis;
  _HomeData(this.log, this.comments, this.notis);
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<_HomeData> f = _load();

  Future<_HomeData> _load() async {
    final r = await Future.wait([
      Repo.getLog(widget.me.id, today()),
      Repo.myComments(),
      Repo.myNotifications(),
    ]);
    return _HomeData((r[0] as DailyLog?) ?? DailyLog.empty(widget.me.id, today()), r[1] as List<CommentItem>,
        r[2] as List<AppNotification>);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_HomeData>(
      future: f,
      builder: (c, s) {
        if (s.hasError) return ErrorView(s.error!, onRetry: () => setState(() => f = _load()));
        if (!s.hasData) return const Loading();
        final d = s.data!;
        final unread = d.comments.where((x) => x.readAt == null).toList();
        final notis = d.notis.where((n) => n.readAt == null).toList();
        final log = d.log;
        final sections = [
          ('수면·스트레스', 'cat_sleep', log.doneSleep, log.doneSleep ? '${sleepText(log.sleepHours)} · 스트레스 ${log.stress}' : ''),
          ('식사', 'cat_meal', log.doneMeal, log.doneMeal ? '${log.mealCount}끼' : ''),
          ('운동', 'cat_exercise', log.doneExercise, log.doneExercise ? '${log.exerciseMinutes}분' : ''),
          ('물·음료', 'cat_water', log.doneWater, log.doneWater ? '물 ${fmt(log.waterCups)}컵' : ''),
          ('기타 사항', 'cat_body', log.doneEtc, log.doneEtc ? (log.symptoms.isEmpty ? '입력함' : log.symptoms.join(', ')) : ''),
        ];
        final done = log.doneCount;
        return RefreshIndicator(
          onRefresh: () async {
            setState(() => f = _load());
            await f;
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            children: [
              MaxWidth(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(mdwLabel(today()), style: const TextStyle(fontSize: 14, color: C.sub)),
                        const SizedBox(height: 2),
                        Text('${widget.me.name}님, 안녕하세요',
                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                    _SquareBtn(
                      icon: LucideIcons.bell,
                      label: unread.isEmpty ? '코멘트' : '새 코멘트 ${unread.length}개',
                      dot: unread.isNotEmpty,
                      onTap: () => widget.onGo(3),
                    ),
                    const SizedBox(width: 8),
                    _SquareBtn(icon: LucideIcons.userCog, label: '내 계정', onTap: () => showAccountSheet(context, widget.me)),
                  ]),
                  const SizedBox(height: 16),
                  const PushCard(),
                  for (final n in notis.take(2)) ...[
                    Panel(
                      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
                      child: Row(children: [
                        const Icon(LucideIcons.info, color: C.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(n.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                            if (n.body != null) Text(n.body!, style: const TextStyle(color: C.sub, fontSize: 14)),
                          ]),
                        ),
                        IconButton(
                          tooltip: '알림 닫기',
                          icon: const Icon(LucideIcons.x, size: 18),
                          onPressed: () async {
                            await Repo.markNotificationsRead();
                            setState(() => f = _load());
                          },
                        ),
                      ]),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Panel(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        const Expanded(
                            child: Text('오늘 기록', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
                        Text('$done / 5 완료',
                            style: const TextStyle(fontSize: 14, color: C.primary, fontWeight: FontWeight.w700)),
                      ]),
                      const SizedBox(height: 14),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                            value: done / 5, minHeight: 8, backgroundColor: C.track, color: C.primary),
                      ),
                      const SizedBox(height: 8),
                      for (final sct in sections)
                        InkWell(
                          onTap: () => widget.onGo(1),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 52),
                            decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.lineSoft))),
                            child: Row(children: [
                              Dot(sct.$2, size: 28),
                              const SizedBox(width: 10),
                              Text(sct.$1, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(sct.$4,
                                    textAlign: TextAlign.right,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 14, color: C.sub)),
                              ),
                              const SizedBox(width: 8),
                              sct.$3
                                  ? Container(
                                      width: 24,
                                      height: 24,
                                      decoration: const BoxDecoration(color: C.primary, shape: BoxShape.circle),
                                      child: const Icon(LucideIcons.check, size: 14, color: C.white),
                                    )
                                  : Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                          shape: BoxShape.circle, border: Border.all(color: C.border, width: 2)),
                                    ),
                            ]),
                          ),
                        ),
                      const SizedBox(height: 8),
                      FilledButton(
                        onPressed: () => widget.onGo(1),
                        child: Text(done == 0 ? '오늘 기록 시작하기' : (done == 5 ? '기록 고치기' : '이어서 기록하기')),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  TodayMissionCard(key: ObjectKey(f)), // 당겨서 새로고침하면 미션도 다시 불러옴
                  if (unread.isNotEmpty || d.comments.isNotEmpty)
                    _CommentCard(c: unread.isNotEmpty ? unread.first : d.comments.first, isNew: unread.isNotEmpty, onTap: () => widget.onGo(3)),
                ]),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SquareBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool dot;
  final VoidCallback onTap;
  const _SquareBtn({required this.icon, required this.label, this.dot = false, required this.onTap});
  @override
  Widget build(BuildContext context) => Tooltip(
        message: label,
        child: Semantics(
          label: label,
          button: true,
          child: Material(
            color: C.white,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onTap,
              child: SizedBox(
                width: 44,
                height: 44,
                child: Stack(alignment: Alignment.center, children: [
                  Icon(icon, size: 22, color: C.ink),
                  if (dot)
                    Positioned(
                      top: 9,
                      right: 10,
                      child: Container(
                          width: 9, height: 9, decoration: const BoxDecoration(color: C.warn, shape: BoxShape.circle)),
                    ),
                ]),
              ),
            ),
          ),
        ),
      );
}

class _CommentCard extends StatelessWidget {
  final CommentItem c;
  final bool isNew;
  final VoidCallback onTap;
  const _CommentCard({required this.c, required this.isNew, required this.onTap});
  @override
  Widget build(BuildContext context) => Ink(
        decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(18)),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                if (isNew) ...[const Badge2('새 코멘트'), const SizedBox(width: 8)],
                Expanded(
                  child: Text(
                      '${c.authorName ?? '보건 선생님'}${c.logDate != null ? ' · ${mdLabel(c.logDate!)} 기록' : ''}',
                      style: const TextStyle(fontSize: 14, color: C.sub)),
                ),
              ]),
              const SizedBox(height: 8),
              if (c.body.isNotEmpty) Text(c.body, style: const TextStyle(fontSize: 15, height: 1.55)),
              if (c.attachmentSummary.isNotEmpty)
                Text(c.attachmentSummary, style: const TextStyle(fontSize: 14, height: 1.55, color: C.primary)),
            ]),
          ),
        ),
      );
}
