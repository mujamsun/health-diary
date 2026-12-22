import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../data/missions.dart';
import '../../data/models.dart';
import '../../ui/stars.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

/// 홈 화면의 "오늘의 미션" 카드. 스스로 불러오고, 미션과 별이 하나도 없으면 보이지 않아요.
class TodayMissionCard extends StatefulWidget {
  const TodayMissionCard({super.key});
  @override
  State<TodayMissionCard> createState() => _TodayMissionCardState();
}

class _TodayMissionCardState extends State<TodayMissionCard> {
  MyMissions? data;
  Object? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await MissionRepo.mine();
      if (mounted) {
        setState(() {
          data = d;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) {
      if (error == null || MissionRepo.notInstalled(error!)) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Panel(child: ErrorView(error!, onRetry: _load)),
      );
    }
    if (d.missions.isEmpty && d.awards.isEmpty) return const SizedBox.shrink();
    final list = d.todays;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionTitle('오늘의 미션', trailing: StarCount(d.totalStars)),
          const SizedBox(height: 8),
          if (list.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('오늘 할 미션이 없어요.', style: TextStyle(color: C.sub)),
            ),
          for (final m in list) MissionTile(mission: m, today: d.today, onChanged: _load),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MissionScreen()));
              _load();
            },
            child: const Text('내 미션과 별점 모두 보기'),
          ),
        ]),
      ),
    );
  }
}

/// 미션 한 줄: 하루 목표, 진행 막대, "오늘 다 했어요" 버튼
class MissionTile extends StatefulWidget {
  final Mission mission;
  final DateTime today;
  final Future<void> Function() onChanged;
  const MissionTile({super.key, required this.mission, required this.today, required this.onChanged});
  @override
  State<MissionTile> createState() => _MissionTileState();
}

class _MissionTileState extends State<MissionTile> {
  bool busy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => busy = true);
    try {
      await action();
      await widget.onChanged();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _check() => _run(() async {
        final stars = await MissionRepo.check(widget.mission.id);
        if (mounted) toast(context, stars > 0 ? '미션 완수! 별 $stars개를 받았어요.' : '오늘 미션을 다 했다고 보냈어요.');
      });

  @override
  Widget build(BuildContext context) {
    final m = widget.mission;
    final active = m.isActive(widget.today);
    final checked = m.checkedOn(widget.today);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.lineSoft))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(m.amount, style: const TextStyle(fontSize: 15)),
              const SizedBox(height: 2),
              Text('${m.goalText} · ${m.rangeText}', style: const TextStyle(fontSize: 13, color: C.sub)),
            ]),
          ),
          const SizedBox(width: 8),
          if (m.completed)
            const Badge2('완수', bg: C.mint, fg: C.primaryDark)
          else if (m.isOver(widget.today))
            const Badge2('기간 끝', bg: C.lineSoft, fg: C.sub)
          else if (!active)
            const Badge2('예정', bg: C.lineSoft, fg: C.sub)
          else
            StarCount(m.stars, size: 14),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                  value: m.dates.length / m.goalDays, minHeight: 8, backgroundColor: C.track, color: C.primary),
            ),
          ),
          const SizedBox(width: 10),
          Text('${m.dates.length} / ${m.goalDays}일',
              style: const TextStyle(fontSize: 13, color: C.primary, fontWeight: FontWeight.w700)),
        ]),
        if (active && !m.completed) ...[
          const SizedBox(height: 10),
          if (checked)
            Row(children: [
              const Icon(LucideIcons.check, size: 18, color: C.primary),
              const SizedBox(width: 6),
              const Expanded(
                  child: Text('오늘은 다 했어요', style: TextStyle(color: C.primaryDark, fontWeight: FontWeight.w700))),
              TextButton(
                onPressed: busy ? null : () => _run(() => MissionRepo.uncheck(m.id)),
                child: const Text('표시 취소'),
              ),
            ])
          else
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(64, 46)),
              onPressed: busy ? null : _check,
              icon: const Icon(LucideIcons.check, size: 18),
              label: const Text('오늘 다 했어요'),
            ),
        ],
      ]),
    );
  }
}

/// 내 미션 전체와 별점 기록
class MissionScreen extends StatefulWidget {
  const MissionScreen({super.key});
  @override
  State<MissionScreen> createState() => _MissionScreenState();
}

class _MissionScreenState extends State<MissionScreen> {
  late Future<MyMissions> f = MissionRepo.mine();

  Future<void> _reload() async {
    final next = MissionRepo.mine();
    setState(() => f = next);
    await next;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('내 미션과 별점', style: TextStyle(fontWeight: FontWeight.w700))),
        body: SafeArea(
          child: FutureBuilder<MyMissions>(
            future: f,
            builder: (c, s) {
              if (s.hasError) return ErrorView(s.error!, onRetry: () => setState(() => f = MissionRepo.mine()));
              if (!s.hasData) return const Loading();
              final d = s.data!;
              final doing = d.missions.where((m) => !m.completed && !m.isOver(d.today)).toList();
              final past = d.missions.where((m) => !m.completed && m.isOver(d.today)).toList().reversed.toList();
              return RefreshIndicator(
                onRefresh: _reload,
                child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
                  MaxWidth(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Panel(
                        child: Column(children: [
                          const Text('지금까지 모은 별', style: TextStyle(color: C.sub)),
                          const SizedBox(height: 6),
                          StarCount(d.totalStars, size: 32),
                        ]),
                      ),
                      const SizedBox(height: 12),
                      _section('진행 중인 미션', doing, d, empty: '진행 중인 미션이 없어요.'),
                      const SizedBox(height: 12),
                      Panel(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          const SectionTitle('받은 별'),
                          const SizedBox(height: 8),
                          if (d.awards.isEmpty)
                            const Text('미션을 완수하면 여기에 별이 쌓여요.', style: TextStyle(color: C.sub)),
                          for (final a in d.awards)
                            Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.lineSoft))),
                              child: Row(children: [
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(a.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                                    Text('${mdLabel(a.createdAt)} 완수',
                                        style: const TextStyle(fontSize: 13, color: C.sub)),
                                  ]),
                                ),
                                StarCount(a.stars),
                              ]),
                            ),
                        ]),
                      ),
                      if (past.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _section('지난 미션', past, d),
                      ],
                    ]),
                  ),
                ]),
              );
            },
          ),
        ),
      );

  Widget _section(String title, List<Mission> list, MyMissions d, {String empty = ''}) => Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionTitle(title),
          const SizedBox(height: 8),
          if (list.isEmpty) Text(empty, style: const TextStyle(color: C.sub)),
          for (final m in list) MissionTile(key: ValueKey(m.id), mission: m, today: d.today, onChanged: _reload),
        ]),
      );
}
