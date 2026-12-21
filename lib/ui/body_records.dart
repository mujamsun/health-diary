import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../data/models.dart';
import '../data/repo.dart';
import 'photo.dart';
import 'theme.dart';
import 'widgets.dart';

/// 누가 보고 있는지에 따라 할 수 있는 일이 달라요.
/// - student: 자기 기록 입력·수정, 기타 건강 문제 입력
/// - nurse: 모든 기록 입력·수정, 혈압·혈당 관리 대상 지정, 건강 문제 입력
/// - referral: 의뢰받은 체육·영양 선생님. 키·체중·인바디 그래프만 보기
enum BodyViewer { student, nurse, referral }

/// 학생 한 명의 신체·인바디 기록 (그래프 + 목록 + 입력)
class BodyRecordsPanel extends StatefulWidget {
  final String studentId;
  final BodyViewer viewer;
  const BodyRecordsPanel({super.key, required this.studentId, required this.viewer});
  @override
  State<BodyRecordsPanel> createState() => _BodyRecordsPanelState();
}

class _BodyRecordsPanelState extends State<BodyRecordsPanel> {
  List<BodyRecord> records = [];
  HealthProfile? hp;
  bool loading = true;
  Object? error;
  String metric = 'weight';
  final condC = TextEditingController();
  bool savingHp = false;

  bool get canEdit => widget.viewer != BodyViewer.referral;
  bool get nurse => widget.viewer == BodyViewer.nurse;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    condC.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      if (widget.viewer == BodyViewer.referral) {
        final r = await Repo.referralBodyRecords(widget.studentId);
        setState(() {
          records = r;
          error = null;
        });
      } else {
        final r = await Future.wait([Repo.bodyRecords(widget.studentId), Repo.healthProfile(widget.studentId)]);
        setState(() {
          records = r[0] as List<BodyRecord>;
          hp = r[1] as HealthProfile;
          condC.text = hp!.conditions ?? '';
          error = null;
        });
      }
    } catch (e) {
      setState(() => error = e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  bool get showBp => (hp?.trackBp ?? false) || records.any((r) => r.hasBp);
  bool get showGlucose => (hp?.trackGlucose ?? false) || records.any((r) => r.glucose != null);

  static const metricIcon = {
    'height': 'body_height',
    'weight': 'body_weight',
    'muscle': 'body_muscle',
    'fat': 'body_fat_mass',
    'fatPct': 'body_fat_pct',
    'bp': 'vital_bp',
    'glucose': 'vital_glucose',
  };

  List<(String, String)> get metricTabs => [
        for (final m in inbodyMetrics) (m.key, m.label),
        if (widget.viewer != BodyViewer.referral && showBp) ('bp', '혈압'),
        if (widget.viewer != BodyViewer.referral && showGlucose) ('glucose', '혈당'),
      ];

  Future<void> _edit([BodyRecord? rec]) async {
    final saved = await showBodyRecordEditor(
      context,
      studentId: widget.studentId,
      record: rec,
      showBp: (hp?.trackBp ?? false) || (rec?.hasBp ?? false),
      showGlucose: (hp?.trackGlucose ?? false) || rec?.glucose != null,
      latest: records.isEmpty ? null : records.last,
    );
    if (saved == true) _load();
  }

  Future<void> _delete(BodyRecord r) async {
    if (!await confirm(context, '기록 지우기', '${mdLabel(r.measuredOn)} 기록을 지울까요? 사진도 함께 지워져요.',
        ok: '지우기', danger: true)) {
      return;
    }
    try {
      await Repo.deleteBodyRecord(r);
      _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _saveHp() async {
    setState(() => savingHp = true);
    try {
      if (nurse) {
        hp!.conditions = condC.text;
        await Repo.saveHealthProfile(hp!);
      } else {
        await Repo.saveMyConditions(condC.text);
      }
      if (mounted) toast(context, '건강 문제를 저장했어요.');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => savingHp = false);
    }
  }

  Future<void> _toggleTrack({bool? bp, bool? glucose}) async {
    final old = (hp!.trackBp, hp!.trackGlucose);
    setState(() {
      if (bp != null) hp!.trackBp = bp;
      if (glucose != null) hp!.trackGlucose = glucose;
    });
    try {
      await Repo.saveHealthProfile(hp!);
    } catch (e) {
      setState(() {
        hp!.trackBp = old.$1;
        hp!.trackGlucose = old.$2;
      });
      if (mounted) toast(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (error != null) return Panel(child: ErrorView(error!, onRetry: _load));
    if (loading) return const Panel(child: Loading());
    if (!metricTabs.any((t) => t.$1 == metric)) metric = 'weight';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (hp != null) ...[_healthBox(), const SizedBox(height: 12)],
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionTitle(
            widget.viewer == BodyViewer.referral ? '키·체중·인바디 변화' : '신체·인바디 변화',
            icon: widget.viewer == BodyViewer.referral ? 'chart_shared' : 'chart_trend',
            trailing: canEdit
                ? FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size(64, 44)),
                    onPressed: () => _edit(),
                    icon: const Icon(LucideIcons.plus, size: 18),
                    label: const Text('기록 추가'),
                  )
                : null,
          ),
          const SizedBox(height: 14),
          if (records.isEmpty)
            EmptyState(
              icon: 'empty_chart',
              text: canEdit
                  ? '아직 신체 기록이 없어요.\n인바디 결과지 사진을 올리고 수치를 적어 보세요.'
                  : '아직 신체 기록이 없어요.',
            )
          else ...[
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final t in metricTabs) Pill(label: t.$2, icon: metricIcon[t.$1], on: metric == t.$1, onTap: () => setState(() => metric = t.$1)),
            ]),
            const SizedBox(height: 14),
            _chartBlock(),
          ],
        ]),
      ),
      if (records.isNotEmpty) ...[const SizedBox(height: 12), _list()],
    ]);
  }

  // ---------------- 건강 정보 (관리 대상, 기타 건강 문제) ----------------
  Widget _healthBox() => Panel(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SectionTitle('건강 정보', icon: 'health_other'),
          const SizedBox(height: 4),
          if (nurse) ...[
            const Text('혈압·혈당은 관리가 필요한 학생만 켜 주세요. 켜면 학생 기록 화면에 입력 칸이 생겨요. (입력은 선택)',
                style: TextStyle(fontSize: 13, color: C.sub)),
            const SizedBox(height: 4),
            Wrap(spacing: 16, children: [
              _check('혈압 관리 대상', hp!.trackBp, (v) => _toggleTrack(bp: v)),
              _check('혈당 관리 대상', hp!.trackGlucose, (v) => _toggleTrack(glucose: v)),
            ]),
          ] else if (hp!.trackBp || hp!.trackGlucose)
            Text(
              '보건 선생님이 ${[if (hp!.trackBp) '혈압', if (hp!.trackGlucose) '혈당'].join('·')}을 함께 기록하도록 했어요. 잴 때만 적으면 돼요.',
              style: const TextStyle(fontSize: 13, color: C.sub),
            ),
          const SizedBox(height: 8),
          LabeledField(
            '기타 건강 문제',
            TextField(
              controller: condC,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(hintText: '예: 천식, 알레르기(땅콩), 복용 중인 약 등. 없으면 비워 두세요.'),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton(onPressed: savingHp ? null : _saveHp, child: const Text('건강 문제 저장')),
          ),
        ]),
      );

  Widget _check(String label, bool v, ValueChanged<bool> on) => InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => on(!v),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Checkbox(value: v, activeColor: C.primary, onChanged: (x) => on(x ?? false)),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
          const SizedBox(width: 6),
        ]),
      );

  // ---------------- 그래프 ----------------
  Widget _chartBlock() {
    final List<ChartSeries> series;
    if (metric == 'bp') {
      series = [
        ChartSeries('수축기', C.primary, _points(bpSysMetric)),
        ChartSeries('이완기', C.water, _points(bpDiaMetric)),
      ];
    } else if (metric == 'glucose') {
      series = [ChartSeries('혈당', C.primary, _points(glucoseMetric))];
    } else {
      final m = inbodyMetrics.firstWhere((x) => x.key == metric);
      series = [ChartSeries(m.label, C.primary, _points(m))];
    }
    final unit = switch (metric) {
      'bp' => 'mmHg',
      'glucose' => 'mg/dL',
      _ => inbodyMetrics.firstWhere((x) => x.key == metric).unit,
    };
    final main = series.first.points;
    String? change;
    if (main.length >= 2) {
      final d = main.last.$2 - main.first.$2;
      final sign = d > 0 ? '+' : (d < 0 ? '−' : '±');
      change = '처음(${mdLabel(main.first.$1)})보다 $sign${fmt((d.abs() * 10).round() / 10)}$unit';
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (main.isNotEmpty)
        Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 10, runSpacing: 4, children: [
          Text(
            metric == 'bp'
                ? '${series[0].points.isEmpty ? '-' : fmt(series[0].points.last.$2)}/${series[1].points.isEmpty ? '-' : fmt(series[1].points.last.$2)}'
                : fmt(main.last.$2),
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, height: 1.1),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text('$unit · 최근 ${mdLabel(main.last.$1)}', style: const TextStyle(color: C.sub)),
          ),
          if (change != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(change, style: const TextStyle(color: C.sub, fontSize: 13)),
            ),
        ]),
      const SizedBox(height: 10),
      if (series.every((s) => s.points.isEmpty))
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Text('이 항목은 아직 적은 기록이 없어요.', textAlign: TextAlign.center, style: TextStyle(color: C.sub)),
        )
      else
        LineChart(series: series, unit: unit),
    ]);
  }

  List<(DateTime, double)> _points(BodyMetric m) => [
        for (final r in records)
          if (m.value(r) != null) (r.measuredOn, m.value(r)!),
      ];

  // ---------------- 목록 ----------------
  Widget _list() => Panel(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('기록 목록', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          for (final r in records.reversed)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.lineSoft))),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  width: 92,
                  child: Text('${r.measuredOn.year}.${r.measuredOn.month}.${r.measuredOn.day}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(r.summary.isEmpty ? '(사진만 올림)' : r.summary.join(' · '), style: const TextStyle(height: 1.5)),
                    if ((r.memo ?? '').isNotEmpty)
                      Text(r.memo!, style: const TextStyle(fontSize: 13, color: C.sub)),
                    if (r.photos.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Wrap(spacing: 6, runSpacing: 6, children: [
                          for (final p in r.photos) PhotoThumb(p, size: 52, label: '인바디 결과지 사진'),
                        ]),
                      ),
                  ]),
                ),
                if (canEdit) ...[
                  IconButton(
                    tooltip: '고치기',
                    onPressed: () => _edit(r),
                    icon: const Icon(LucideIcons.pencil, size: 18, color: C.sub),
                  ),
                  IconButton(
                    tooltip: '지우기',
                    onPressed: () => _delete(r),
                    icon: const Icon(LucideIcons.trash2, size: 18, color: C.sub),
                  ),
                ],
              ]),
            ),
        ]),
      );
}

// =====================================================================
// 기록 입력 창
// =====================================================================
Future<bool?> showBodyRecordEditor(
  BuildContext context, {
  required String studentId,
  BodyRecord? record,
  required bool showBp,
  required bool showGlucose,
  BodyRecord? latest,
}) =>
    showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _BodyRecordEditor(
        studentId: studentId,
        record: record,
        showBp: showBp,
        showGlucose: showGlucose,
        latest: latest,
      ),
    );

class _BodyRecordEditor extends StatefulWidget {
  final String studentId;
  final BodyRecord? record;
  final bool showBp, showGlucose;
  final BodyRecord? latest;
  const _BodyRecordEditor(
      {required this.studentId, this.record, required this.showBp, required this.showGlucose, this.latest});
  @override
  State<_BodyRecordEditor> createState() => _BodyRecordEditorState();
}

class _Field {
  final String key, label, unit;
  final double min, max;
  final bool integer;
  final TextEditingController c = TextEditingController();
  _Field(this.key, this.label, this.unit, this.min, this.max, {this.integer = false});
}

class _BodyRecordEditorState extends State<_BodyRecordEditor> {
  late final BodyRecord rec;
  late DateTime date;
  late List<String> photos;
  final List<String> uploadedNow = [];
  String? glucoseTiming;
  final memoC = TextEditingController();
  bool uploading = false, saving = false;

  final inbody = [
    _Field('height', '키', 'cm', 50, 250),
    _Field('weight', '체중', 'kg', 10, 300),
    _Field('muscle', '골격근량', 'kg', 1, 150),
    _Field('fat', '체지방량', 'kg', 0, 200),
    _Field('fatPct', '체지방률', '%', 0, 80),
  ];
  final bpSys = _Field('bpSys', '높은 값', 'mmHg', 40, 260, integer: true);
  final bpDia = _Field('bpDia', '낮은 값', 'mmHg', 20, 200, integer: true);
  final glucose = _Field('glucose', '혈당', 'mg/dL', 20, 700, integer: true);

  @override
  void initState() {
    super.initState();
    final r = widget.record;
    rec = r ?? BodyRecord.empty(widget.studentId, today());
    date = rec.measuredOn;
    photos = [...rec.photos];
    glucoseTiming = rec.glucoseTiming ?? '공복';
    memoC.text = rec.memo ?? '';
    String t(num? v) => v == null ? '' : fmt(v);
    inbody[0].c.text = t(rec.heightCm);
    inbody[1].c.text = t(rec.weightKg);
    inbody[2].c.text = t(rec.muscleKg);
    inbody[3].c.text = t(rec.fatKg);
    inbody[4].c.text = t(rec.fatPct);
    bpSys.c.text = t(rec.bpSys);
    bpDia.c.text = t(rec.bpDia);
    glucose.c.text = t(rec.glucose);
  }

  @override
  void dispose() {
    for (final f in [...inbody, bpSys, bpDia, glucose]) {
      f.c.dispose();
    }
    memoC.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource src) async {
    final picker = ImagePicker();
    try {
      final files = src == ImageSource.camera
          ? [await picker.pickImage(source: src, maxWidth: 2000, imageQuality: 85)].whereType<XFile>().toList()
          : await picker.pickMultiImage(maxWidth: 2000, imageQuality: 85, limit: 4);
      if (files.isEmpty) return;
      setState(() => uploading = true);
      for (final x in files) {
        final bytes = await x.readAsBytes();
        final ext = x.name.contains('.') ? x.name.split('.').last : 'jpg';
        final path = await Repo.uploadPhoto(widget.studentId, date, bytes, ext, folder: 'body');
        setState(() {
          photos.add(path);
          uploadedNow.add(path);
        });
      }
    } catch (e) {
      if (mounted) toast(context, '사진을 올리지 못했어요: ${friendlyError(e)}');
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  /// 칸이 비었으면 null, 숫자가 아니거나 범위를 벗어나면 오류 문구
  (double?, String?) _read(_Field f) {
    final s = f.c.text.trim().replaceAll(',', '.');
    if (s.isEmpty) return (null, null);
    final v = double.tryParse(s);
    if (v == null) return (null, '${f.label}에 숫자만 적어 주세요.');
    if (v < f.min || v > f.max) return (null, '${f.label} 값(${f.c.text.trim()}${f.unit})을 다시 확인해 주세요.');
    return (f.integer ? v.roundToDouble() : (v * 10).round() / 10, null);
  }

  Future<void> _save() async {
    final values = <String, double?>{};
    for (final f in [...inbody, if (widget.showBp) ...[bpSys, bpDia], if (widget.showGlucose) glucose]) {
      final (v, err) = _read(f);
      if (err != null) {
        toast(context, err);
        return;
      }
      values[f.key] = v;
    }
    rec
      ..measuredOn = date
      ..heightCm = values['height']
      ..weightKg = values['weight']
      ..muscleKg = values['muscle']
      ..fatKg = values['fat']
      ..fatPct = values['fatPct']
      ..memo = memoC.text
      ..photos = photos;
    if (widget.showBp) {
      rec
        ..bpSys = values['bpSys']?.toInt()
        ..bpDia = values['bpDia']?.toInt();
    }
    if (widget.showGlucose) {
      rec
        ..glucose = values['glucose']?.toInt()
        ..glucoseTiming = glucoseTiming;
    }
    if (rec.isEmpty) {
      toast(context, '수치를 하나 이상 적거나 결과지 사진을 올려 주세요.');
      return;
    }
    setState(() => saving = true);
    try {
      await Repo.saveBodyRecord(rec);
      // 고치는 중에 지운 사진은 저장한 뒤 저장소에서도 지움
      final removed = (widget.record?.photos ?? []).where((p) => !photos.contains(p)).toList();
      if (removed.isNotEmpty) {
        try {
          await Repo.deletePhotos(removed);
        } catch (_) {}
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _cancel() async {
    // 이번에 올렸지만 저장하지 않은 사진은 지움
    if (uploadedNow.isNotEmpty) {
      try {
        await Repo.deletePhotos(uploadedNow);
      } catch (_) {}
    }
    if (mounted) Navigator.pop(context, false);
  }

  Widget _numField(_Field f, {String? hint}) => SizedBox(
        width: 128,
        child: LabeledField(
          '${f.label} (${f.unit})',
          TextField(
            controller: f.c,
            keyboardType: TextInputType.numberWithOptions(decimal: !f.integer),
            decoration: InputDecoration(hintText: hint),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final last = widget.latest;
    String? hintOf(BodyMetric m) => last == null || m.value(last) == null ? null : '지난번 ${fmt(m.value(last)!)}';
    final camera = ImagePicker().supportsImageSource(ImageSource.camera);
    return AlertDialog(
      title: Row(children: [
        const Dot('inbody_manual', size: 32),
        const SizedBox(width: 8),
        Expanded(child: Text(widget.record == null ? '신체 기록 추가' : '신체 기록 고치기')),
      ]),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Text('측정한 날', style: TextStyle(fontWeight: FontWeight.w500)),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final d = await showDatePicker(
                      context: context, initialDate: date, firstDate: DateTime(2020), lastDate: today());
                  if (d != null) setState(() => date = d);
                },
                icon: const Icon(LucideIcons.calendar, size: 18),
                label: Text('${date.year}년 ${mdLabel(date)}'),
              ),
            ]),
            const SizedBox(height: 16),
            const _IconLabel('inbody_photo', '인바디 결과지 사진', bold: false),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              if (camera)
                OutlinedButton.icon(
                    onPressed: uploading ? null : () => _pick(ImageSource.camera),
                    icon: const Icon(LucideIcons.camera, size: 18),
                    label: const Text('촬영')),
              OutlinedButton.icon(
                  onPressed: uploading ? null : () => _pick(ImageSource.gallery),
                  icon: const Icon(LucideIcons.image, size: 18),
                  label: const Text('앨범')),
            ]),
            const SizedBox(height: 4),
            const Text('사진을 올리고, 결과지에 적힌 숫자를 아래에 옮겨 적어 주세요.', style: TextStyle(fontSize: 12, color: C.sub)),
            if (photos.isNotEmpty || uploading)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Wrap(spacing: 12, runSpacing: 12, children: [
                  for (final p in photos)
                    PhotoThumb(p,
                        key: ValueKey(p),
                        label: '인바디 결과지 사진',
                        onDelete: () => setState(() => photos.remove(p))),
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
            const SizedBox(height: 16),
            const _IconLabel('inbody_machine', '키 · 체중 · 인바디'),
            const SizedBox(height: 4),
            const Text('잰 것만 적으면 돼요.', style: TextStyle(fontSize: 12, color: C.sub)),
            const SizedBox(height: 8),
            Wrap(spacing: 12, runSpacing: 12, children: [
              for (final (i, f) in inbody.indexed) _numField(f, hint: hintOf(inbodyMetrics[i])),
            ]),
            if (widget.showBp) ...[
              const SizedBox(height: 18),
              const _IconLabel('vital_bp', '혈압 (선택)'),
              const SizedBox(height: 8),
              Wrap(spacing: 12, runSpacing: 12, children: [_numField(bpSys), _numField(bpDia)]),
            ],
            if (widget.showGlucose) ...[
              const SizedBox(height: 18),
              const _IconLabel('vital_glucose', '혈당 (선택)'),
              const SizedBox(height: 8),
              Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.end, children: [
                _numField(glucose),
                Wrap(spacing: 6, children: [
                  for (final t in glucoseTimings)
                    Pill(label: t, on: glucoseTiming == t, onTap: () => setState(() => glucoseTiming = t)),
                ]),
              ]),
            ],
            const SizedBox(height: 18),
            LabeledField(
              '메모 (선택)',
              TextField(controller: memoC, maxLines: 2, decoration: const InputDecoration(hintText: '예: 아침 식사 후 측정')),
            ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: saving ? null : _cancel, child: const Text('취소')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(64, 44)),
          onPressed: saving || uploading ? null : _save,
          child: const Text('저장'),
        ),
      ],
    );
  }
}

// =====================================================================
// 꺾은선 그래프 (날짜 축, 한 가지 단위)
// =====================================================================
class ChartSeries {
  final String name;
  final Color color;
  final List<(DateTime, double)> points;
  ChartSeries(this.name, this.color, this.points);
}

class LineChart extends StatefulWidget {
  final List<ChartSeries> series;
  final String unit;
  final double height;
  const LineChart({super.key, required this.series, required this.unit, this.height = 220});
  @override
  State<LineChart> createState() => _LineChartState();
}

class _LineChartState extends State<LineChart> {
  DateTime? hover;

  List<DateTime> get dates {
    final s = <DateTime>{for (final x in widget.series) for (final p in x.points) p.$1};
    return s.toList()..sort();
  }

  void _pickAt(Offset pos, Size size) {
    final g = _ChartGeom(widget.series, size);
    DateTime? best;
    var bestD = double.infinity;
    for (final d in dates) {
      final dx = (g.x(d) - pos.dx).abs();
      if (dx < bestD) {
        bestD = dx;
        best = d;
      }
    }
    if (best != hover) setState(() => hover = best);
  }

  @override
  Widget build(BuildContext context) {
    final multi = widget.series.length > 1;
    final label = widget.series
        .map((s) => '${s.name}: ${s.points.map((p) => '${mdLabel(p.$1)} ${fmt(p.$2)}${widget.unit}').join(', ')}')
        .join('. ');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (multi)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Wrap(spacing: 14, children: [
            for (final s in widget.series)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 14, height: 3, decoration: BoxDecoration(color: s.color, borderRadius: BorderRadius.circular(2))),
                const SizedBox(width: 6),
                Text(s.name, style: const TextStyle(fontSize: 13, color: C.sub)),
              ]),
          ]),
        ),
      Semantics(
        label: '그래프. $label',
        child: LayoutBuilder(builder: (c, cons) {
          final size = Size(cons.maxWidth, widget.height);
          return MouseRegion(
            onHover: (e) => _pickAt(e.localPosition, size),
            onExit: (_) => setState(() => hover = null),
            child: GestureDetector(
              onTapDown: (e) => _pickAt(e.localPosition, size),
              onHorizontalDragUpdate: (e) => _pickAt(e.localPosition, size),
              child: CustomPaint(size: size, painter: _ChartPainter(widget.series, widget.unit, hover)),
            ),
          );
        }),
      ),
    ]);
  }
}

class _ChartGeom {
  static const left = 44.0, right = 16.0, top = 12.0, bottom = 26.0;
  final Size size;
  late final DateTime d0, d1;
  late final double lo, hi, step;
  _ChartGeom(List<ChartSeries> series, this.size) {
    final ds = [for (final s in series) for (final p in s.points) p.$1]..sort();
    final vs = [for (final s in series) for (final p in s.points) p.$2];
    d0 = ds.first;
    d1 = ds.last;
    var mn = vs.reduce(math.min), mx = vs.reduce(math.max);
    if (mx - mn < 1e-9) {
      final pad = mx.abs() < 10 ? 1.0 : mx.abs() * 0.05;
      mn -= pad;
      mx += pad;
    }
    step = _nice((mx - mn) / 4);
    lo = (mn / step).floor() * step;
    hi = (mx / step).ceil() * step;
  }
  static double _nice(double raw) {
    final e = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    final f = raw / e;
    final n = f <= 1 ? 1 : (f <= 2 ? 2 : (f <= 2.5 ? 2.5 : (f <= 5 ? 5 : 10)));
    return n * e;
  }

  double get w => size.width - left - right;
  double get h => size.height - top - bottom;
  double x(DateTime d) {
    final span = d1.difference(d0).inHours;
    if (span == 0) return left + w / 2;
    return left + w * d.difference(d0).inHours / span;
  }

  double y(double v) => top + h * (1 - (v - lo) / (hi - lo));
}

class _ChartPainter extends CustomPainter {
  final List<ChartSeries> series;
  final String unit;
  final DateTime? hover;
  _ChartPainter(this.series, this.unit, this.hover);

  void _text(Canvas c, String s, Offset at, {double size = 11, Color color = C.sub, TextAlign align = TextAlign.left,
      FontWeight weight = FontWeight.w400}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: TextStyle(fontSize: size, color: color, fontWeight: weight)),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = switch (align) { TextAlign.right => at.dx - tp.width, TextAlign.center => at.dx - tp.width / 2, _ => at.dx };
    tp.paint(c, Offset(dx, at.dy - tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final g = _ChartGeom(series, size);
    final grid = Paint()
      ..color = C.lineSoft
      ..strokeWidth = 1;
    // 가로 눈금
    for (var v = g.lo; v <= g.hi + g.step / 2; v += g.step) {
      final yy = g.y(v);
      canvas.drawLine(Offset(_ChartGeom.left, yy), Offset(size.width - _ChartGeom.right, yy), grid);
      _text(canvas, fmt((v * 10).round() / 10), Offset(_ChartGeom.left - 6, yy), align: TextAlign.right);
    }
    // 날짜 눈금 (최대 5개)
    final ds = <DateTime>{for (final s in series) for (final p in s.points) p.$1}.toList()..sort();
    final every = math.max(1, (ds.length / 5).ceil());
    for (var i = 0; i < ds.length; i += every) {
      _text(canvas, '${ds[i].month}/${ds[i].day}', Offset(g.x(ds[i]), size.height - 10), align: TextAlign.center);
    }
    if ((ds.length - 1) % every != 0 && ds.length > 1) {
      _text(canvas, '${ds.last.month}/${ds.last.day}', Offset(g.x(ds.last), size.height - 10), align: TextAlign.center);
    }
    // 마우스·손가락 위치 세로선
    if (hover != null) {
      canvas.drawLine(Offset(g.x(hover!), _ChartGeom.top), Offset(g.x(hover!), _ChartGeom.top + g.h),
          Paint()
            ..color = C.border
            ..strokeWidth = 1);
    }
    // 선과 점
    for (final s in series) {
      if (s.points.isEmpty) continue;
      final line = Paint()
        ..color = s.color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round;
      final path = Path();
      for (final (i, p) in s.points.indexed) {
        final o = Offset(g.x(p.$1), g.y(p.$2));
        i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(path, line);
      for (final p in s.points) {
        final o = Offset(g.x(p.$1), g.y(p.$2));
        final on = hover != null && p.$1 == hover;
        canvas.drawCircle(o, on ? 6 : 4, Paint()..color = C.white);
        canvas.drawCircle(o, on ? 4.5 : 3, Paint()..color = s.color);
      }
    }
    // 설명 상자
    if (hover != null) {
      final rows = <String>[
        '${hover!.year}.${hover!.month}.${hover!.day}',
        for (final s in series)
          for (final p in s.points)
            if (p.$1 == hover) '${series.length > 1 ? '${s.name} ' : ''}${fmt(p.$2)} $unit',
      ];
      final tps = [
        for (final (i, r) in rows.indexed)
          TextPainter(
            text: TextSpan(
                text: r,
                style: TextStyle(
                    fontSize: 12, color: i == 0 ? C.sub : C.ink, fontWeight: i == 0 ? FontWeight.w400 : FontWeight.w700)),
            textDirection: TextDirection.ltr,
          )..layout(),
      ];
      final bw = tps.map((t) => t.width).reduce(math.max) + 16;
      final bh = tps.fold(0.0, (a, t) => a + t.height) + 12;
      var bx = g.x(hover!) + 10;
      if (bx + bw > size.width) bx = g.x(hover!) - 10 - bw;
      final rect = RRect.fromRectAndRadius(Rect.fromLTWH(bx, _ChartGeom.top, bw, bh), const Radius.circular(8));
      canvas.drawRRect(rect, Paint()..color = C.white);
      canvas.drawRRect(
          rect,
          Paint()
            ..color = C.line
            ..style = PaintingStyle.stroke);
      var yy = _ChartGeom.top + 6;
      for (final t in tps) {
        t.paint(canvas, Offset(bx + 8, yy));
        yy += t.height;
      }
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) => old.series != series || old.hover != hover || old.unit != unit;
}

/// 기록 창의 작은 제목 (도트 아이콘 + 글자)
class _IconLabel extends StatelessWidget {
  final String icon;
  final String text;
  final bool bold;
  const _IconLabel(this.icon, this.text, {this.bold = true});
  @override
  Widget build(BuildContext context) => Row(children: [
        Dot(icon, size: 26),
        const SizedBox(width: 6),
        Flexible(
          child: Text(text,
              style: bold
                  ? const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)
                  : const TextStyle(fontWeight: FontWeight.w500)),
        ),
      ]);
}
