import 'package:material_ui/material_ui.dart';
import '../data/models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'photo.dart';
import 'theme.dart';
import 'widgets.dart';

/// 하루 기록 전체 보기 (학생 지난 기록, 보건 선생님 학생 상세에서 같이 씀)
class LogDetailView extends StatelessWidget {
  final DailyLog log;
  final bool wide; // 넓은 화면이면 2열
  const LogDetailView({super.key, required this.log, this.wide = false});

  @override
  Widget build(BuildContext context) {
    final l = log;
    final sleep = _card('수면 · 스트레스', 'cat_sleep', [
      Row(children: [
        Expanded(child: _stat('수면', sleepText(l.sleepHours),
            l.sleepStart != null || l.wakeTime != null ? '${l.sleepStart ?? '--:--'} ~ ${l.wakeTime ?? '--:--'}' : null,
            warn: (l.sleepHours ?? 99) < 6)),
        Expanded(
          child: Row(children: [
            if (l.stress != null) ...[Dot(stressIcon[l.stress]!, size: 36), const SizedBox(width: 8)],
            _stat('스트레스', l.stress ?? '-', null, warn: l.stress == '높음'),
          ]),
        ),
      ]),
    ]);
    final etc = _card('기타 사항', 'cat_body', [
      if (l.symptoms.isEmpty)
        const Text('체크한 증상 없음', style: TextStyle(color: C.sub))
      else
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final s in l.symptoms)
            Container(
              padding: const EdgeInsets.fromLTRB(6, 4, 10, 4),
              decoration: BoxDecoration(color: C.warnBg, borderRadius: BorderRadius.circular(999)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Dot(symptomIcon[s] ?? 'sym_etc', size: 22),
                const SizedBox(width: 4),
                Text(s == '기타' && (l.symptomEtc ?? '').isNotEmpty ? '기타: ${l.symptomEtc}' : s,
                    style: const TextStyle(color: C.warn, fontWeight: FontWeight.w700, fontSize: 13)),
              ]),
            ),
        ]),
      const SizedBox(height: 10),
      _kv('복용한 약', (l.medicine ?? '').trim().isEmpty ? '없음' : l.medicine!),
      if ((l.memo ?? '').trim().isNotEmpty) ...[
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: C.mint, borderRadius: BorderRadius.circular(10)),
          child: Text('학생 메모 · ${l.memo}', style: const TextStyle(height: 1.5)),
        ),
      ],
    ]);
    final meals = _card('식사', 'cat_meal', [
      if (!l.doneMeal) const Text('식사 기록이 없어요.', style: TextStyle(color: C.sub)),
      for (final s in mealSlots)
        if (l.meals[s]!.hasContent) _mealRow(l.meals[s]!),
    ]);
    final ex = _card('운동', 'cat_exercise', [
      if (!l.doneExercise) const Text('운동 기록이 없어요.', style: TextStyle(color: C.sub)),
      for (final s in exSlots)
        if (l.exercises[s]!.hasContent)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Dot(exIcon[l.exercises[s]!.kind] ?? 'ex_etc', size: 30),
              const SizedBox(width: 8),
              Expanded(child: Text('$s · ${l.exercises[s]!.kindText}', style: const TextStyle(fontWeight: FontWeight.w500))),
              Text('${l.exercises[s]!.minutes}분 · ${l.exercises[s]!.intensity ?? '-'}', style: const TextStyle(color: C.sub)),
            ]),
          ),
    ]);
    final water = _card('물 · 음료', 'cat_water', [
      Row(children: [
        Text('물 ${fmt(l.waterCups)}컵', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: C.water)),
        const SizedBox(width: 8),
        Text('종이컵 기준 · 약 ${l.waterMl}ml', style: const TextStyle(color: C.sub, fontSize: 13)),
      ]),
      const SizedBox(height: 6),
      Text(l.drinksText.isEmpty ? '음료: 없음' : '음료: ${l.drinksText}', style: const TextStyle(fontSize: 14)),
    ]);

    if (!wide) {
      return Column(children: [
        for (final w in [sleep, meals, ex, water, etc]) ...[w, const SizedBox(height: 12)],
      ]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: Column(children: [sleep, const SizedBox(height: 12), etc, const SizedBox(height: 12), water])),
      const SizedBox(width: 12),
      Expanded(child: Column(children: [meals, const SizedBox(height: 12), ex])),
    ]);
  }

  Widget _mealRow(Meal m) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 52,
            child: Column(children: [
              Dot(mealSlotIcon[m.slot]!, size: 30),
              Text(mealSlotLabel[m.slot]!, style: const TextStyle(fontSize: 12, color: C.sub)),
            ]),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (m.foodText.isNotEmpty) Text(m.foodText, style: const TextStyle(fontWeight: FontWeight.w500)),
              if (m.place != null) Text('${m.place}에서', style: const TextStyle(fontSize: 13, color: C.sub)),
              if (m.photos.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 8, children: [for (final p in m.photos) PhotoThumb(p, size: 72)]),
              ],
            ]),
          ),
        ]),
      );

  Widget _card(String title, String icon, List<Widget> children) => Panel(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SectionTitle(title, icon: icon),
          const SizedBox(height: 12),
          ...children,
        ]),
      );

  Widget _stat(String k, String v, String? sub, {bool warn = false}) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(k, style: const TextStyle(fontSize: 13, color: C.sub)),
        Text(v, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: warn ? C.warn : C.ink)),
        if (sub != null) Text(sub, style: const TextStyle(fontSize: 12, color: C.sub)),
      ]);

  Widget _kv(String k, String v) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 80, child: Text(k, style: const TextStyle(color: C.sub, fontSize: 14))),
        Expanded(child: Text(v, style: const TextStyle(fontSize: 14))),
      ]);
}

/// 월 달력 (지난 기록, 대시보드에서 사용)
class MonthCalendar extends StatelessWidget {
  final DateTime month; // 1일
  final DateTime? selected;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<DateTime> onMonth;
  final Widget Function(DateTime day, bool selected) cell;
  final double cellHeight;
  const MonthCalendar({
    super.key,
    required this.month,
    required this.selected,
    required this.onSelect,
    required this.onMonth,
    required this.cell,
    this.cellHeight = 48,
  });

  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month, 1);
    final lead = first.weekday % 7; // 일요일 시작
    final days = DateTime(month.year, month.month + 1, 0).day;
    final total = ((lead + days) / 7).ceil() * 7;
    return Column(children: [
      Row(children: [
        IconButton(
            tooltip: '이전 달',
            onPressed: () => onMonth(DateTime(month.year, month.month - 1, 1)),
            icon: const Icon(LucideIcons.chevronLeft)),
        Expanded(
            child: Text('${month.year}년 ${month.month}월',
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
        IconButton(
            tooltip: '다음 달',
            onPressed: () => onMonth(DateTime(month.year, month.month + 1, 1)),
            icon: const Icon(LucideIcons.chevronRight)),
      ]),
      const SizedBox(height: 6),
      Row(children: [
        for (final (i, w) in ['일', '월', '화', '수', '목', '금', '토'].indexed)
          Expanded(
              child: Text(w,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: i == 0 ? C.warn : C.sub, fontWeight: FontWeight.w500))),
      ]),
      const SizedBox(height: 4),
      for (var r = 0; r < total / 7; r++)
        Row(children: [
          for (var c = 0; c < 7; c++)
            Expanded(
              child: Builder(builder: (_) {
                final idx = r * 7 + c - lead + 1;
                if (idx < 1 || idx > days) return SizedBox(height: cellHeight);
                final d = DateTime(month.year, month.month, idx);
                final sel = selected != null && ymd(selected!) == ymd(d);
                final future = d.isAfter(today());
                return Padding(
                  padding: const EdgeInsets.all(2),
                  child: Semantics(
                    button: true,
                    selected: sel,
                    label: mdLabel(d),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: future ? null : () => onSelect(d),
                      child: Container(
                        height: cellHeight,
                        decoration: BoxDecoration(
                          color: sel ? C.primary : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          border: ymd(d) == ymd(today()) && !sel ? Border.all(color: C.primary) : null,
                        ),
                        child: Opacity(opacity: future ? 0.35 : 1, child: cell(d, sel)),
                      ),
                    ),
                  ),
                );
              }),
            ),
        ]),
    ]);
  }
}
