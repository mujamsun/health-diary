import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/models.dart';
import '../../data/push.dart';
import '../../data/repo.dart';
import '../../data/sms.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'teacher_shell.dart';

const defaultSmsText = '{이름} 학생, {날짜} 건강일기가 아직 없어요. 잠깐 시간 내서 기록해 주세요. - 보건실';

/// 건강일기를 쓰지 않은 학생에게 선생님이 적은 문구를 휴대폰 알림으로 한 번에 보내기.
/// 알림을 안 켠 학생에게는 선생님 휴대폰의 문자 앱으로 따로 보낼 수 있어요.
class MissingNoticeScreen extends StatefulWidget {
  const MissingNoticeScreen({super.key});
  @override
  State<MissingNoticeScreen> createState() => _MissingNoticeScreenState();
}

class _MissingNoticeScreenState extends State<MissingNoticeScreen> {
  static const _prefKey = 'missing_sms_text';

  DateTime date = today();
  List<Profile> students = [];
  Set<String> written = {};
  Map<String, String> phones = {};
  Map<String, SmsMessage> sent = {};
  Set<String> pushOn = {}; // 휴대폰 알림을 켠 학생
  final Set<String> skip = {}; // 보내지 않기로 한 학생
  bool sending = false;
  bool loading = true;
  Object? error;
  int? grade, cls;
  int _req = 0;

  final textC = TextEditingController(text: defaultSmsText);

  /// 문자 앱을 연 뒤 '보냈어요' 확인을 기다리는 문자 (학생 id → 내용)
  final Map<String, String> opened = {};

  @override
  void initState() {
    super.initState();
    _loadText();
    _load();
  }

  @override
  void dispose() {
    textC.dispose();
    super.dispose();
  }

  Future<void> _loadText() async {
    final t = (await SharedPreferences.getInstance()).getString(_prefKey);
    if (mounted && t != null && t.trim().isNotEmpty) setState(() => textC.text = t);
  }

  Future<void> _saveText(String t) async => (await SharedPreferences.getInstance()).setString(_prefKey, t);

  Future<void> _load() async {
    final req = ++_req;
    setState(() => loading = true);
    try {
      final r = await Future.wait([Repo.students(), Repo.logsOn(date), SmsRepo.phones(), SmsRepo.sentFor(date), PushRepo.enabledStudents()]);
      if (!mounted || req != _req) return; // 그사이 다른 날짜를 골랐으면 버림
      setState(() {
        students = r[0] as List<Profile>;
        written = (r[1] as Map<String, DailyLog>).keys.toSet();
        phones = r[2] as Map<String, String>;
        sent = r[3] as Map<String, SmsMessage>;
        pushOn = r[4] as Set<String>;
        error = null;
        loading = false;
      });
    } catch (e) {
      if (!mounted || req != _req) return;
      setState(() {
        error = e;
        loading = false;
      });
    }
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
        context: context, initialDate: date, firstDate: DateTime(2026, 12), lastDate: today());
    if (d == null || !mounted) return;
    setState(() {
      date = d;
      opened.clear();
      skip.clear();
    });
    _load();
  }

  List<Profile> get missing => students
      .where((s) =>
          !written.contains(s.id) && (grade == null || s.grade == grade) && (cls == null || s.classNo == cls))
      .toList();

  Future<void> _push(List<Profile> to) async {
    final text = textC.text.trim();
    if (text.isEmpty) {
      toast(context, '보낼 문구를 먼저 적어 주세요.');
      return;
    }
    final off = to.where((s) => !pushOn.contains(s.id)).length;
    final again = to.where((s) => sent.containsKey(s.id)).length;
    if (!await confirm(
        context,
        '${to.length}명에게 알림 보내기',
        [
          '"${fillSms(text, to.first, date)}"',
          if (off > 0) '$off명은 아직 휴대폰 알림을 안 켜서, 앱을 열었을 때만 보여요.',
          if (again > 0) '$again명에게는 이 날짜로 이미 보낸 적이 있어요.',
        ].join('\n\n'),
        ok: '보내기')) {
      return;
    }
    setState(() => sending = true);
    try {
      final (pushed, appOnly) = await PushRepo.sendMissing(date, text, [for (final s in to) s.id]);
      if (mounted) {
        toast(context, '휴대폰 알림 $pushed명${appOnly == 0 ? '' : ', 앱 안 알림만 $appOnly명'}에게 보냈어요.');
      }
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  // 웹(아이폰)에서는 버튼을 누른 바로 그 순간에만 문자 앱을 열 수 있어서, launchUrl 앞에 await 를 두지 않아요.
  Future<void> _send(Profile s) async {
    final body = fillSms(textC.text, s, date);
    if (body.isEmpty) {
      toast(context, '보낼 문구를 먼저 적어 주세요.');
      return;
    }
    var ok = false;
    try {
      ok = await launchUrl(smsUri(phones[s.id]!, body), mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!mounted) return;
    if (ok) {
      setState(() => opened[s.id] = body);
    } else {
      toast(context, '이 기기에서는 문자 앱을 열 수 없어요. 휴대폰에서 열거나 문구를 복사해 주세요.');
    }
  }

  Future<void> _copy(Profile s) async {
    final body = fillSms(textC.text, s, date);
    await Clipboard.setData(ClipboardData(text: body));
    if (!mounted) return;
    setState(() => opened[s.id] = body);
    toast(context, '${s.name} 학생에게 보낼 문구를 복사했어요.');
  }

  Future<void> _markSent(Profile s) async {
    try {
      await SmsRepo.recordSent(s.id, date, opened[s.id]!);
      opened.remove(s.id);
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _undoSent(SmsMessage m) async {
    if (!await confirm(context, '보낸 기록 지우기', '기록만 지워지고, 이미 보낸 알림이나 문자는 취소되지 않아요. 지울까요?', ok: '지우기')) return;
    try {
      await SmsRepo.deleteSent(m.id);
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _editPhone(Profile s) async {
    final c = TextEditingController(text: phones[s.id] == null ? '' : phoneLabel(phones[s.id]!));
    String? err;
    final r = await showDialog<String>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: Text('${s.name} 전화번호'),
          content: TextField(
            controller: c,
            autofocus: true,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(hintText: '010-1234-5678', errorText: err),
          ),
          actions: [
            if (phones[s.id] != null)
              TextButton(
                  style: TextButton.styleFrom(foregroundColor: C.warn),
                  onPressed: () => Navigator.pop(d, ''),
                  child: const Text('번호 지우기')),
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('취소')),
            FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(64, 44)),
                onPressed: () {
                  final p = normalizePhone(c.text);
                  if (p == null) {
                    set(() => err = '휴대폰 번호를 확인해 주세요.');
                  } else {
                    Navigator.pop(d, p);
                  }
                },
                child: const Text('저장')),
          ],
        ),
      ),
    );
    if (r == null) return;
    try {
      if (r.isEmpty) {
        await SmsRepo.deletePhone(s.id);
      } else {
        await SmsRepo.savePhones({s.id: r});
      }
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _csv() async {
    final res = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['csv', 'txt']);
    if (res.isEmpty) return;
    final String text;
    try {
      text = utf8.decode(await res.first.readAsBytes());
    } catch (_) {
      if (mounted) toast(context, 'CSV를 읽지 못했어요. 엑셀에서 "CSV UTF-8" 형식으로 저장해 주세요.');
      return;
    }
    final csv = PhoneCsv.parse(text, students);
    try {
      if (csv.phones.isNotEmpty) await SmsRepo.savePhones(csv.phones);
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
      return;
    }
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('전화번호 ${csv.phones.length}명 저장'),
        content: csv.problems.isEmpty
            ? (csv.phones.isEmpty ? const Text('저장할 번호를 찾지 못했어요. 학번, 전화번호 순서인지 확인해 주세요.') : null)
            : SingleChildScrollView(child: Text('저장하지 못한 줄:\n${csv.problems.join('\n')}')),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('확인'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = missing;
    final to = m.where((s) => !skip.contains(s.id)).toList();
    return ListView(padding: const EdgeInsets.all(28), children: [
      PageHeader('미작성 학생 알림', sub: '${mdwLabel(date)} 건강일기 기준', actions: [
        OutlinedButton.icon(
            onPressed: _pickDate, icon: const Icon(LucideIcons.calendar, size: 18), label: const Text('날짜 고르기')),
        OutlinedButton.icon(
            onPressed: loading || error != null ? null : _csv,
            icon: const Icon(LucideIcons.upload, size: 18),
            label: const Text('전화번호 CSV 올리기')),
      ]),
      const SizedBox(height: 16),
      _composer(m),
      const SizedBox(height: 16),
      if (error != null)
        ErrorView(error!, onRetry: _load)
      else if (loading)
        const Loading()
      else ...[
        _filters(),
        const SizedBox(height: 12),
        Panel(
          radius: 16,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('일기를 안 쓴 학생 ${m.length}명', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
                '휴대폰 알림 켬 ${m.where((s) => pushOn.contains(s.id)).length}명'
                ' · 보냄 ${m.where((s) => sent.containsKey(s.id)).length}명',
                style: const TextStyle(fontSize: 13, color: C.sub)),
            const SizedBox(height: 12),
            if (m.isNotEmpty) ...[
              Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                FilledButton.icon(
                    onPressed: sending || to.isEmpty ? null : () => _push(to),
                    icon: const Icon(LucideIcons.bellRing, size: 18),
                    label: Text(sending ? '보내는 중' : '${to.length}명에게 알림 보내기')),
                TextButton(
                    onPressed: () => setState(() => to.isEmpty
                        ? skip.removeAll(m.map((s) => s.id))
                        : skip.addAll(m.map((s) => s.id))),
                    child: Text(to.isEmpty ? '모두 선택' : '모두 해제')),
              ]),
              const SizedBox(height: 12),
            ],
            if (m.isEmpty)
              const Padding(padding: EdgeInsets.all(12), child: Text('모두 일기를 썼어요.', style: TextStyle(color: C.sub))),
            for (final s in m) _row(s),
          ]),
        ),
        const SizedBox(height: 12),
        const Text(
            '문자 쓰기는 이 기기의 문자 앱을 열어요. 거기서 전송을 눌러야 보내져요.\n'
            '전화번호 CSV는 학번, 전화번호 순서로 적고 "CSV UTF-8"로 저장해 주세요. 전화번호와 보낸 기록은 보건 선생님만 볼 수 있어요.',
            style: TextStyle(fontSize: 13, color: C.sub, height: 1.5)),
      ],
    ]);
  }

  Widget _composer(List<Profile> m) => Panel(
        radius: 16,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          LabeledField(
            '보낼 문구',
            TextField(
              controller: textC,
              minLines: 3,
              maxLines: 6,
              maxLength: 500,
              onChanged: (v) {
                setState(() {});
                _saveText(v);
              },
            ),
          ),
          const SizedBox(height: 8),
          const Text('{이름}과 {날짜}는 학생마다 알맞게 바뀌어요.',
              style: TextStyle(fontSize: 13, color: C.sub, height: 1.5)),
          if (m.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: C.mint, borderRadius: BorderRadius.circular(10)),
              child: Text('미리보기: ${fillSms(textC.text, m.first, date)}'),
            ),
          ],
        ]),
      );

  Widget _filters() {
    final grades = students.map((s) => s.grade).whereType<int>().toSet().toList()..sort();
    final classes = students
        .where((s) => grade == null || s.grade == grade)
        .map((s) => s.classNo)
        .whereType<int>()
        .toSet()
        .toList()
      ..sort();
    return Wrap(spacing: 8, runSpacing: 8, children: [
      Pill(label: '전체 학년', on: grade == null, onTap: () => setState(() => grade = cls = null)),
      for (final g in grades)
        Pill(
            label: '$g학년',
            on: grade == g,
            onTap: () => setState(() {
                  grade = g;
                  cls = null;
                })),
      if (grade != null)
        for (final c in classes)
          Pill(label: '$c반', on: cls == c, onTap: () => setState(() => cls = cls == c ? null : c)),
    ]);
  }

  Widget _row(Profile s) {
    final phone = phones[s.id];
    final done = sent[s.id];
    final waiting = opened.containsKey(s.id);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.lineSoft))),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 6,
        children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Checkbox(
                value: !skip.contains(s.id),
                semanticLabel: '${s.name} 선택',
                onChanged: (v) => setState(() => v == true ? skip.remove(s.id) : skip.add(s.id))),
            const SizedBox(width: 4),
            Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text.rich(TextSpan(children: [
                TextSpan(text: s.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                TextSpan(text: '  ${s.loginId}', style: const TextStyle(color: C.sub, fontSize: 13)),
                TextSpan(
                    text: pushOn.contains(s.id) ? '  알림 켬' : '  알림 안 켬',
                    style: TextStyle(color: pushOn.contains(s.id) ? C.primary : C.sub, fontSize: 13)),
              ])),
              InkWell(
                onTap: () => _editPhone(s),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(phone == null ? '전화번호 등록하기' : phoneLabel(phone),
                      style: TextStyle(
                          fontSize: 14, color: phone == null ? C.primary : C.sub, decoration: TextDecoration.underline)),
                ),
              ),
            ]),
          ]),
          Wrap(spacing: 4, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (waiting) ...[
              const Text('문자를 보냈나요?', style: TextStyle(fontSize: 14)),
              TextButton(onPressed: () => _markSent(s), child: const Text('보냈어요')),
              TextButton(
                  style: TextButton.styleFrom(foregroundColor: C.sub),
                  onPressed: () => setState(() => opened.remove(s.id)),
                  child: const Text('안 보냈어요')),
            ] else ...[
              if (done != null)
                InkWell(
                  onTap: () => _undoSent(done),
                  child: Badge2('${done.channelLabel} · ${whenLabel(done.createdAt)}', bg: C.mint, fg: C.primaryDark),
                ),
              if (phone != null) ...[
                IconButton(
                    tooltip: '문구 복사', onPressed: () => _copy(s), icon: const Icon(LucideIcons.copy, size: 18)),
                OutlinedButton.icon(
                    onPressed: () => _send(s),
                    icon: const Icon(LucideIcons.messageSquare, size: 18),
                    label: const Text('문자 쓰기')),
              ],
            ],
          ]),
        ],
      ),
    );
  }
}
