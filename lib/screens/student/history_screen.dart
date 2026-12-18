import 'package:material_ui/material_ui.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../ui/log_detail.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

class HistoryScreen extends StatefulWidget {
  final Profile me;
  const HistoryScreen({super.key, required this.me});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  DateTime month = DateTime(today().year, today().month, 1);
  DateTime sel = today();
  Map<String, DailyLog> logs = {};
  Set<String> commented = {};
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
      final r = await Future.wait([
        Repo.logsBetween(widget.me.id, month, DateTime(month.year, month.month + 1, 0)),
        Repo.myComments(),
      ]);
      setState(() {
        logs = {for (final l in r[0] as List<DailyLog>) ymd(l.date): l};
        commented = {for (final c in r[1] as List<CommentItem>) if (c.logDate != null) ymd(c.logDate!)};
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
    if (error != null) return ErrorView(error!, onRetry: _load);
    final l = logs[ymd(sel)];
    return ListView(padding: const EdgeInsets.fromLTRB(20, 24, 20, 24), children: [
      MaxWidth(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('지난 기록', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          Panel(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 14),
            child: Column(children: [
              MonthCalendar(
                month: month,
                selected: sel,
                onSelect: (d) => setState(() => sel = d),
                onMonth: (m) {
                  setState(() => month = m);
                  _load();
                },
                cell: (d, s) {
                  final has = logs.containsKey(ymd(d));
                  final com = commented.contains(ymd(d));
                  return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text('${d.day}',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: s ? C.white : C.ink)),
                    const SizedBox(height: 3),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      if (has) _dot(s ? C.white : C.primary),
                      if (com) ...[const SizedBox(width: 3), _dot(s ? C.white : C.warn)],
                    ]),
                  ]);
                },
              ),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                _dot(C.primary), const Text(' 기록함   ', style: TextStyle(fontSize: 12, color: C.sub)),
                _dot(C.warn), const Text(' 코멘트 있음', style: TextStyle(fontSize: 12, color: C.sub)),
              ]),
            ]),
          ),
          const SizedBox(height: 14),
          if (loading)
            const Loading()
          else if (l == null)
            Panel(child: EmptyState(icon: 'empty_record', text: '${mdLabel(sel)}에는 기록이 없어요.'))
          else
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text(mdwLabel(sel), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
                  Text('${l.doneCount} / 5 입력', style: const TextStyle(color: C.primary, fontWeight: FontWeight.w700)),
                ]),
                const SizedBox(height: 12),
                Wrap(spacing: 10, runSpacing: 10, children: [
                  _sum('cat_sleep', '수면', sleepText(l.sleepHours)),
                  _sum('cat_stress', '스트레스', l.stress ?? '-'),
                  _sum('cat_meal', '식사', '${l.mealCount}끼'),
                  _sum('cat_water', '수분', '${l.waterMl}ml'),
                ]),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: Text('${mdwLabel(sel)} 기록')),
                      body: ListView(padding: const EdgeInsets.all(16), children: [MaxWidth(child: LogDetailView(log: l))]),
                    ),
                  )),
                  child: const Text('전체 기록 보기'),
                ),
              ]),
            ),
        ]),
      ),
    ]);
  }

  Widget _dot(Color c) => Container(width: 6, height: 6, decoration: BoxDecoration(color: c, shape: BoxShape.circle));

  Widget _sum(String icon, String k, String v) => Container(
        width: 150,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Dot(icon, size: 30),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(k, style: const TextStyle(fontSize: 12, color: C.sub)),
            Text(v, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          ]),
        ]),
      );
}
