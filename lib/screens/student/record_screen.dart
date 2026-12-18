import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../ui/photo.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

class RecordScreen extends StatefulWidget {
  final Profile me;
  const RecordScreen({super.key, required this.me});
  @override
  State<RecordScreen> createState() => _RecordScreenState();
}

enum _SaveState { idle, dirty, saving, saved, error }

class _RecordScreenState extends State<RecordScreen> {
  final date = today();
  DailyLog? log;
  Object? loadError;
  String meal = '아침';
  String exSlot = '아침';
  Timer? _debounce;
  _SaveState saveState = _SaveState.idle;
  bool _pending = false;
  bool uploading = false;

  final keys = {for (final k in ['sleep', 'meal', 'ex', 'water', 'etc']) k: GlobalKey()};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final l = await Repo.getLog(widget.me.id, date);
      setState(() {
        log = l ?? DailyLog.empty(widget.me.id, date);
        loadError = null;
        // 시간대에 맞춰 처음 보여 줄 끼니
        final h = DateTime.now().hour;
        meal = h < 10 ? '아침' : (h < 16 ? '점심' : '저녁');
        exSlot = h < 10 ? '아침' : (h < 16 ? '점심' : '저녁');
      });
    } catch (e) {
      setState(() => loadError = e);
    }
  }

  @override
  void dispose() {
    if (_debounce?.isActive ?? false) {
      _debounce!.cancel();
      _save(); // 화면을 떠나도 마지막 변경 저장
    }
    super.dispose();
  }

  /// 값이 바뀔 때마다 호출: 잠시 뒤 자동 저장
  void changed([VoidCallback? f]) {
    if (mounted) setState(() {
      f?.call();
      saveState = _SaveState.dirty;
    });
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 900), _save);
  }

  Future<void> _save() async {
    if (log == null) return;
    if (saveState == _SaveState.saving) {
      _pending = true;
      return;
    }
    if (mounted) setState(() => saveState = _SaveState.saving);
    try {
      await Repo.saveLog(log!);
      if (mounted) setState(() => saveState = _SaveState.saved);
    } catch (e) {
      if (mounted) {
        setState(() => saveState = _SaveState.error);
        toast(context, '저장하지 못했어요: ${friendlyError(e)}');
      }
    }
    if (_pending) {
      _pending = false;
      await _save();
    }
  }

  void _jump(String k) {
    final c = keys[k]!.currentContext;
    if (c != null) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 300), alignment: 0.02);
  }

  @override
  Widget build(BuildContext context) {
    if (loadError != null) return ErrorView(loadError!, onRetry: _load);
    if (log == null) return const Loading();
    final l = log!;
    return Column(children: [
      // 머리말 + 바로가기 탭
      Container(
        color: C.bg,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
        child: MaxWidth(
          child: Column(children: [
            Row(children: [
              const Text('오늘 기록하기', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
              const SizedBox(width: 8),
              Text(mdLabel(date), style: const TextStyle(fontSize: 15, color: C.sub)),
              const Spacer(),
              _saveBadge(),
            ]),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final t in [
                  ('sleep', '수면·스트레스', l.doneSleep),
                  ('meal', '식사', l.doneMeal),
                  ('ex', '운동', l.doneExercise),
                  ('water', '물·음료', l.doneWater),
                  ('etc', '기타', l.doneEtc),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ActionChip(
                      onPressed: () => _jump(t.$1),
                      avatar: t.$3 ? const Icon(LucideIcons.check, size: 16, color: C.primary) : null,
                      label: Text(t.$2),
                      backgroundColor: t.$3 ? C.mint : C.white,
                      side: const BorderSide(color: C.line),
                      shape: const StadiumBorder(),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
      ),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            MaxWidth(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _sleepSection(l),
                const SizedBox(height: 14),
                _stressSection(l),
                const SizedBox(height: 14),
                _mealSection(l),
                const SizedBox(height: 14),
                _exerciseSection(l),
                const SizedBox(height: 14),
                _waterSection(l),
                const SizedBox(height: 14),
                _drinkSection(l),
                const SizedBox(height: 14),
                _etcSection(l),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: saveState == _SaveState.saving
                      ? null
                      : () async {
                          _debounce?.cancel();
                          await _save();
                          if (mounted && saveState == _SaveState.saved) toast(context, '저장했어요.');
                        },
                  child: const Text('저장하기'),
                ),
                const SizedBox(height: 10),
                const Text('입력하는 대로 자동 저장돼요. 오늘 안에는 언제든 고칠 수 있어요.',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: C.sub)),
              ]),
            ),
          ],
        ),
      ),
    ]);
  }

  Widget _saveBadge() {
    final (txt, col) = switch (saveState) {
      _SaveState.idle => ('', C.sub),
      _SaveState.dirty => ('입력 중…', C.sub),
      _SaveState.saving => ('저장 중…', C.sub),
      _SaveState.saved => ('저장됨', C.primary),
      _SaveState.error => ('저장 실패', C.warn),
    };
    return Text(txt, style: TextStyle(fontSize: 13, color: col, fontWeight: FontWeight.w500));
  }

  // ---------------- 수면 ----------------
  Widget _sleepSection(DailyLog l) => Panel(
        key: keys['sleep'],
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SectionTitle('수면 시간',
              icon: 'cat_sleep',
              trailing: Text(l.sleepHours == null ? '선택 안 함' : sleepText(l.sleepHours),
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: C.primary))),
          Slider(
            value: l.sleepHours ?? 7,
            min: 0,
            max: 12,
            divisions: 24,
            label: sleepText(l.sleepHours ?? 7),
            activeColor: l.sleepHours == null ? C.border : C.primary,
            semanticFormatterCallback: (v) => sleepText(v),
            onChanged: (v) => changed(() => l.sleepHours = v),
          ),
          const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('0시간', style: TextStyle(fontSize: 12, color: C.sub)),
            Text('6시간', style: TextStyle(fontSize: 12, color: C.sub)),
            Text('12시간', style: TextStyle(fontSize: 12, color: C.sub)),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: _timeField('잠든 시각 (선택)', l.sleepStart, (v) => changed(() => l.sleepStart = v))),
            const SizedBox(width: 10),
            Expanded(child: _timeField('일어난 시각 (선택)', l.wakeTime, (v) => changed(() {
              l.wakeTime = v;
              // 두 시각이 모두 있으면 수면 시간을 자동 계산
              if (l.sleepStart != null && v != null) {
                final a = _min(l.sleepStart!), b = _min(v);
                var d = b - a;
                if (d <= 0) d += 24 * 60;
                l.sleepHours = ((d / 30).round() * 0.5).clamp(0, 12).toDouble();
              }
            }))),
          ]),
        ]),
      );

  int _min(String hhmm) => int.parse(hhmm.substring(0, 2)) * 60 + int.parse(hhmm.substring(3, 5));

  Widget _timeField(String label, String? value, ValueChanged<String?> onPick) => LabeledField(
        label,
        OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46), backgroundColor: C.white),
          onPressed: () async {
            final init = value == null
                ? const TimeOfDay(hour: 23, minute: 0)
                : TimeOfDay(hour: int.parse(value.substring(0, 2)), minute: int.parse(value.substring(3, 5)));
            final t = await showTimePicker(context: context, initialTime: init);
            if (t != null) {
              onPick('${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
            }
          },
          onLongPress: () => onPick(null),
          child: Text(value ?? '--:--', style: const TextStyle(fontSize: 15)),
        ),
      );

  // ---------------- 스트레스 ----------------
  Widget _stressSection(DailyLog l) => Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SectionTitle('오늘의 스트레스', icon: 'cat_stress'),
          const SizedBox(height: 12),
          Row(children: [
            for (final s in stresses) ...[
              Expanded(
                child: IconChoice(
                    label: s, icon: stressIcon[s]!, on: l.stress == s, onTap: () => changed(() => l.stress = s)),
              ),
              if (s != stresses.last) const SizedBox(width: 8),
            ],
          ]),
        ]),
      );

  // ---------------- 식사 ----------------
  Widget _mealSection(DailyLog l) {
    final m = l.meals[meal]!;
    return Panel(
      key: keys['meal'],
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SectionTitle('식사', icon: 'cat_meal'),
        const SizedBox(height: 12),
        _segTabs(mealSlots, meal, (s) => setState(() => meal = s),
            label: (s) => mealSlotLabel[s]!, filled: (s) => l.meals[s]!.hasContent),
        const SizedBox(height: 16),
        Row(children: [
          Dot(mealSlotIcon[meal]!, size: 36),
          const SizedBox(width: 8),
          Text('${mealSlotLabel[meal]} 사진', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
          const Spacer(),
          if (ImagePicker().supportsImageSource(ImageSource.camera))
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: OutlinedButton.icon(
                  onPressed: uploading ? null : () => _pick(m, ImageSource.camera),
                  icon: const Icon(LucideIcons.camera, size: 18),
                  label: const Text('촬영')),
            ),
          OutlinedButton.icon(
              onPressed: uploading ? null : () => _pick(m, ImageSource.gallery),
              icon: const Icon(LucideIcons.image, size: 18),
              label: const Text('앨범')),
        ]),
        const SizedBox(height: 10),
        if (m.photos.isNotEmpty || uploading)
          Padding(
            padding: const EdgeInsets.only(bottom: 6, top: 6),
            child: Wrap(spacing: 12, runSpacing: 12, children: [
              for (final p in m.photos)
                PhotoThumb(p, key: ValueKey(p), onDelete: () async {
                  changed(() => m.photos.remove(p));
                  try {
                    await Repo.deletePhotos([p]);
                  } catch (_) {}
                }),
              if (uploading)
                Container(
                  width: 76,
                  height: 76,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: C.mint, borderRadius: BorderRadius.circular(10)),
                  child: const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
                ),
            ]),
          ),
        const SizedBox(height: 12),
        const Text('어디서', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final p in places)
            Pill(
                label: p,
                icon: placeIcon[p],
                on: m.place == p,
                onTap: () => changed(() => m.place = m.place == p ? null : p)),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          const Text('어떤 음식을 얼마나', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
          const SizedBox(width: 6),
          const Dot('unit_cup', size: 22),
          const SizedBox(width: 2),
          const Text('종이컵에 담았을 때 기준', style: TextStyle(fontSize: 12, color: C.sub)),
        ]),
        const SizedBox(height: 8),
        for (final f in m.foods)
          Padding(
            key: ObjectKey(f),
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Expanded(
                child: TextFormField(
                  initialValue: f.name,
                  decoration: const InputDecoration(hintText: '음식 이름'),
                  onChanged: (v) => changed(() => f.name = v),
                ),
              ),
              const SizedBox(width: 6),
              CupStepper(value: f.cups, label: f.name, onChanged: (v) => changed(() => f.cups = v)),
              IconButton(
                tooltip: '음식 지우기',
                icon: const Icon(LucideIcons.trash2, size: 18, color: C.sub),
                onPressed: () => changed(() => m.foods.remove(f)),
              ),
            ]),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => changed(() => m.foods.add(FoodItem('', 1))),
            icon: const Icon(LucideIcons.plus, size: 18),
            label: const Text('음식 추가'),
          ),
        ),
        _hint('종이컵 1컵은 약 180ml예요. 밥 한 공기는 대략 1컵, 반찬 한 접시는 반 컵 정도로 생각하면 돼요.'),
      ]),
    );
  }

  Future<void> _pick(Meal m, ImageSource src) async {
    final picker = ImagePicker();
    try {
      final files = src == ImageSource.camera
          ? [await picker.pickImage(source: src, maxWidth: 1600, imageQuality: 80)].whereType<XFile>().toList()
          : await picker.pickMultiImage(maxWidth: 1600, imageQuality: 80, limit: 6);
      if (files.isEmpty) return;
      setState(() => uploading = true);
      for (final x in files) {
        final bytes = await x.readAsBytes();
        final name = x.name.contains('.') ? x.name.split('.').last : 'jpg';
        final path = await Repo.uploadPhoto(widget.me.id, date, bytes, name);
        m.photos.add(path);
      }
      changed();
    } catch (e) {
      if (mounted) toast(context, '사진을 올리지 못했어요: ${friendlyError(e)}');
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  // ---------------- 운동 ----------------
  Widget _exerciseSection(DailyLog l) {
    final e = l.exercises[exSlot]!;
    return Panel(
      key: keys['ex'],
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SectionTitle('운동', icon: 'cat_exercise'),
        const SizedBox(height: 12),
        _segTabs(exSlots, exSlot, (s) => setState(() => exSlot = s), filled: (s) => l.exercises[s]!.hasContent),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final k in exKinds)
            Pill(
              label: k == '기타' ? '기타 직접 입력' : k,
              icon: exIcon[k],
              on: e.kind == k,
              onTap: () => changed(() {
                e.kind = e.kind == k ? null : k;
                if (e.kind != null && e.minutes == null) e.minutes = 30;
                if (e.kind != null && e.intensity == null) e.intensity = '보통';
              }),
            ),
        ]),
        if (e.kind == '기타') ...[
          const SizedBox(height: 10),
          TextFormField(
            key: ValueKey('exetc$exSlot'),
            initialValue: e.kindEtc,
            decoration: const InputDecoration(hintText: '어떤 운동을 했나요? (예: 줄넘기)'),
            onChanged: (v) => changed(() => e.kindEtc = v),
          ),
        ],
        const SizedBox(height: 14),
        Row(children: [
          SizedBox(
            width: 150,
            child: LabeledField(
              '시간(분)',
              TextFormField(
                key: ValueKey('exmin$exSlot${e.kind}'),
                initialValue: e.minutes?.toString() ?? '',
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(hintText: '예: 30', suffixText: '분'),
                onChanged: (v) => changed(() => e.minutes = int.tryParse(v.trim())),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 14),
        const Text('강도', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
        const SizedBox(height: 8),
        Row(children: [
          for (final i in intensities) ...[
            Expanded(
              child: IconChoice(
                  label: i,
                  icon: intensityIcon[i]!,
                  on: e.intensity == i,
                  onTap: () => changed(() => e.intensity = e.intensity == i ? null : i)),
            ),
            if (i != intensities.last) const SizedBox(width: 8),
          ],
        ]),
      ]),
    );
  }

  // ---------------- 물 ----------------
  Widget _waterSection(DailyLog l) {
    final n = l.waterCups;
    final cups = n.ceil() > 8 ? n.ceil() : 8;
    return Panel(
      key: keys['water'],
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SectionTitle('수분 섭취 (물)', icon: 'cat_water'),
        const SizedBox(height: 2),
        const Text('종이컵 1컵 = 약 180ml', style: TextStyle(fontSize: 13, color: C.sub)),
        const SizedBox(height: 14),
        Row(children: [
          Text('${fmt(n)}컵', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: C.water)),
          const SizedBox(width: 8),
          Text('약 ${l.waterMl}ml', style: const TextStyle(fontSize: 15, color: C.sub)),
          const Spacer(),
          CupStepper(value: n, label: '물', onChanged: (v) => changed(() => l.waterCups = v)),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 4, runSpacing: 4, children: [
          for (var i = 0; i < cups; i++)
            Semantics(
              label: '물 ${i + 1}컵',
              button: true,
              child: GestureDetector(
                onTap: () => changed(() => l.waterCups = (i + 1).toDouble() == n ? i.toDouble() : (i + 1).toDouble()),
                child: Opacity(
                  opacity: i + 1 <= n ? 1 : (i < n ? 0.6 : 0.22),
                  child: const Dot('drink_water', size: 34),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 10),
        _hint('컵을 누르거나 +를 누르면 반 컵씩 늘어나요. 목표 8컵은 예시예요.'),
      ]),
    );
  }

  Widget _drinkSection(DailyLog l) => Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SectionTitle('음료 섭취', icon: 'drink_etc', trailing: Text('종이컵 기준', style: TextStyle(fontSize: 13, color: C.sub))),
          const SizedBox(height: 8),
          for (final k in drinkKinds)
            Container(
              constraints: const BoxConstraints(minHeight: 56),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.lineSoft))),
              child: Row(children: [
                Dot(drinkIcon[k]!, size: 32),
                const SizedBox(width: 10),
                Expanded(child: Text(k, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500))),
                const SizedBox(width: 8),
                CupStepper(value: l.drinks[k] ?? 0, label: k, onChanged: (v) => changed(() => l.drinks[k] = v)),
              ]),
            ),
          // 기타 음료: 여러 개 추가 가능
          for (final f in l.otherDrinks)
            Container(
              key: ObjectKey(f),
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.lineSoft))),
              child: Row(children: [
                const Dot('drink_etc', size: 32),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    initialValue: f.name,
                    decoration: const InputDecoration(hintText: '음료 이름 (예: 식혜)'),
                    onChanged: (v) => changed(() => f.name = v),
                  ),
                ),
                const SizedBox(width: 6),
                CupStepper(value: f.cups, label: f.name, onChanged: (v) => changed(() => f.cups = v)),
                IconButton(
                  tooltip: '음료 지우기',
                  icon: const Icon(LucideIcons.trash2, size: 18, color: C.sub),
                  onPressed: () => changed(() => l.otherDrinks.remove(f)),
                ),
              ]),
            ),
          Container(
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.lineSoft))),
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => changed(() => l.otherDrinks.add(FoodItem('', 1))),
              icon: const Icon(LucideIcons.plus, size: 18),
              label: const Text('기타 음료 추가'),
            ),
          ),
          const SizedBox(height: 6),
          _hint('카페인 음료는 커피, 에너지음료, 녹차 등을 말해요. 목록에 없는 음료는 \'기타 음료 추가\'로 여러 개 넣을 수 있어요.'),
        ]),
      );

  // ---------------- 기타 ----------------
  Widget _etcSection(DailyLog l) => Panel(
        key: keys['etc'],
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SectionTitle('기타 사항', icon: 'cat_body'),
          const SizedBox(height: 12),
          const Text('몸 상태 (여러 개 선택)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in symptomList)
              Pill(
                label: s,
                icon: symptomIcon[s],
                on: l.symptoms.contains(s),
                onTap: () => changed(() => l.symptoms.contains(s) ? l.symptoms.remove(s) : l.symptoms.add(s)),
              ),
          ]),
          if (l.symptoms.contains('기타')) ...[
            const SizedBox(height: 10),
            TextFormField(
              initialValue: l.symptomEtc,
              decoration: const InputDecoration(hintText: '어디가 불편한가요?'),
              onChanged: (v) => changed(() => l.symptomEtc = v),
            ),
          ],
          const SizedBox(height: 16),
          LabeledField(
            '복용한 약',
            TextFormField(
              initialValue: l.medicine,
              decoration: const InputDecoration(hintText: '예: 타이레놀 1알'),
              onChanged: (v) => changed(() => l.medicine = v),
            ),
          ),
          const SizedBox(height: 14),
          LabeledField(
            '선생님께 하고 싶은 말',
            TextFormField(
              initialValue: l.memo,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(hintText: '자유롭게 적어 주세요'),
              onChanged: (v) => changed(() => l.memo = v),
            ),
          ),
        ]),
      );

  // ---------------- 공통 ----------------
  Widget _hint(String t) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: C.mint, borderRadius: BorderRadius.circular(10)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(LucideIcons.info, size: 16, color: C.primaryDark),
          const SizedBox(width: 8),
          Expanded(child: Text(t, style: const TextStyle(fontSize: 13, color: C.primaryDark, height: 1.5))),
        ]),
      );

  Widget _segTabs(List<String> items, String sel, ValueChanged<String> onSel,
          {String Function(String)? label, bool Function(String)? filled}) =>
      Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: C.lineSoft, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          for (final s in items)
            Expanded(
              child: Semantics(
                selected: s == sel,
                button: true,
                child: Material(
                  color: s == sel ? C.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(9),
                    onTap: () => onSel(s),
                    child: SizedBox(
                      height: 40,
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Flexible(
                          child: Text(label?.call(s) ?? s,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: s == sel ? FontWeight.w700 : FontWeight.w400,
                                  color: s == sel ? C.primaryDark : const Color(0xFF3D4743))),
                        ),
                        if (filled?.call(s) ?? false) ...[
                          const SizedBox(width: 3),
                          Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(color: C.primary, shape: BoxShape.circle)),
                        ],
                      ]),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      );
}
