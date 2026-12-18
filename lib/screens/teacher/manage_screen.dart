import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'teacher_shell.dart';

class ManageScreen extends StatefulWidget {
  final Profile me;
  const ManageScreen({super.key, required this.me});
  @override
  State<ManageScreen> createState() => _ManageScreenState();
}

class _ManageScreenState extends State<ManageScreen> {
  String tab = '학생';
  List<Profile> students = [], teachers = [];
  Map<String, int> logCounts = {};
  List<Referral> refs = [];
  bool loading = true;
  Object? error;
  String q = '';

  final gC = TextEditingController(), cC = TextEditingController(), nC = TextEditingController();
  final nameC = TextEditingController(), pwC = TextEditingController();
  bool adding = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      final r = await Future.wait([Repo.students(), Repo.teachers(), Repo.logCounts(), Repo.referrals()]);
      setState(() {
        students = r[0] as List<Profile>;
        teachers = r[1] as List<Profile>;
        logCounts = r[2] as Map<String, int>;
        refs = r[3] as List<Referral>;
        error = null;
      });
    } catch (e) {
      setState(() => error = e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _addOne() async {
    final g = int.tryParse(gC.text), c = int.tryParse(cC.text), n = int.tryParse(nC.text);
    if (g == null || c == null || n == null || nameC.text.trim().isEmpty) {
      toast(context, '학년, 반, 번호, 이름을 모두 입력해 주세요.');
      return;
    }
    if (pwC.text.length < 6) {
      toast(context, '처음 비밀번호는 6자 이상이어야 해요.');
      return;
    }
    setState(() => adding = true);
    try {
      await Repo.createStudent(g, c, n, nameC.text.trim(), pwC.text);
      final id = '$g${c.toString().padLeft(2, '0')}${n.toString().padLeft(2, '0')}';
      if (mounted) toast(context, '${nameC.text.trim()} 학생을 추가했어요. 학번 $id 로 로그인할 수 있어요.');
      nC.clear();
      nameC.clear();
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => adding = false);
    }
  }

  Future<void> _csv() async {
    final res = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['csv', 'txt']);
    if (res.isEmpty) return;
    final bytes = await res.first.readAsBytes();
    String text;
    try {
      text = utf8.decode(bytes);
    } catch (_) {
      if (mounted) toast(context, 'CSV를 읽지 못했어요. 엑셀에서 "CSV UTF-8" 형식으로 저장해 주세요.');
      return;
    }
    final rows = <List<String>>[];
    for (final line in const LineSplitter().convert(text.replaceAll('\uFEFF', ''))) {
      final cols = line.split(',').map((e) => e.trim().replaceAll('"', '')).toList();
      if (cols.length < 4 || int.tryParse(cols[0]) == null) continue; // 머리글 줄 건너뛰기
      rows.add(cols);
    }
    if (rows.isEmpty) {
      if (mounted) toast(context, '등록할 학생을 찾지 못했어요. 학년, 반, 번호, 이름 순서인지 확인해 주세요.');
      return;
    }
    if (!mounted) return;
    final common = TextEditingController();
    final needCommon = rows.any((r) => r.length < 5 || r[4].isEmpty);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('${rows.length}명 등록'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('예: ${rows.first.take(4).join(' / ')}'),
          if (needCommon) ...[
            const SizedBox(height: 12),
            const Text('파일에 비밀번호 칸이 없는 학생은 아래 처음 비밀번호를 써요.'),
            const SizedBox(height: 8),
            TextField(controller: common, decoration: const InputDecoration(hintText: '공통 처음 비밀번호 (6자 이상)')),
          ],
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('취소')),
          FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(64, 44)),
              onPressed: () => Navigator.pop(c, true),
              child: const Text('등록하기')),
        ],
      ),
    );
    if (ok != true) return;
    if (needCommon && common.text.length < 6) {
      if (mounted) toast(context, '공통 비밀번호는 6자 이상이어야 해요.');
      return;
    }
    var okN = 0;
    final fails = <String>[];
    for (final r in rows) {
      try {
        await Repo.createStudent(int.parse(r[0]), int.parse(r[1]), int.parse(r[2]), r[3],
            r.length >= 5 && r[4].isNotEmpty ? r[4] : common.text);
        okN++;
      } catch (e) {
        fails.add('${r[3]}: ${friendlyError(e)}');
      }
    }
    await _load();
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('$okN명 등록 완료'),
        content: fails.isEmpty ? null : SingleChildScrollView(child: Text('등록하지 못한 학생:\n${fails.join('\n')}')),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('확인'))],
      ),
    );
  }

  Future<void> _resetPw(Profile p) async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('${p.name} 비밀번호 초기화'),
        content: TextField(controller: c, decoration: const InputDecoration(hintText: '새 비밀번호 (6자 이상)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('취소')),
          FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(64, 44)),
              onPressed: () => Navigator.pop(d, true),
              child: const Text('바꾸기')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Repo.resetPassword(p.id, c.text);
      if (mounted) toast(context, '비밀번호를 바꿨어요. ${p.name}에게 새 비밀번호를 알려 주세요.');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _delete(Profile p) async {
    if (!await confirm(context, '${p.name} 삭제',
        '${p.name}(${p.loginId}) 계정을 지우면 건강 기록과 사진도 함께 지워지고 되돌릴 수 없어요. 지울까요?',
        ok: '삭제', danger: true)) {
      return;
    }
    try {
      await Repo.deleteUser(p.id);
      if (mounted) toast(context, '${p.name} 계정을 지웠어요.');
      _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _addTeacher() async {
    final idC = TextEditingController(), nmC = TextEditingController(), pC = TextEditingController();
    String role = 'pe';
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: const Text('선생님 계정 추가'),
          content: SizedBox(
            width: 380,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Wrap(spacing: 8, children: [
                for (final r in [('pe', '체육'), ('nutrition', '영양'), ('nurse', '보건')])
                  Pill(label: '${r.$2} 선생님', on: role == r.$1, onTap: () => set(() => role = r.$1)),
              ]),
              const SizedBox(height: 12),
              TextField(controller: nmC, decoration: const InputDecoration(hintText: '이름 (예: 김체육)')),
              const SizedBox(height: 8),
              TextField(controller: idC, decoration: const InputDecoration(hintText: '아이디 (영문, 예: pe_kim)')),
              const SizedBox(height: 8),
              TextField(controller: pC, decoration: const InputDecoration(hintText: '처음 비밀번호 (6자 이상)')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('취소')),
            FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(64, 44)),
                onPressed: () => Navigator.pop(d, true),
                child: const Text('추가')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    if (!RegExp(r'^[a-zA-Z0-9_.-]{3,}$').hasMatch(idC.text.trim())) {
      if (mounted) toast(context, '아이디는 영문, 숫자로 3자 이상 입력해 주세요.');
      return;
    }
    try {
      await Repo.createTeacher(idC.text.trim(), pC.text, role, nmC.text.trim().isEmpty ? idC.text.trim() : nmC.text.trim());
      if (mounted) toast(context, '선생님 계정을 추가했어요.');
      _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(28), children: [
      PageHeader('학생 관리', sub: '등록된 학생 ${students.length}명'),
      const SizedBox(height: 16),
      Wrap(spacing: 8, children: [
        Pill(label: '학생 계정', on: tab == '학생', onTap: () => setState(() => tab = '학생')),
        Pill(label: '선생님 계정', on: tab == '선생님', onTap: () => setState(() => tab = '선생님')),
      ]),
      const SizedBox(height: 16),
      if (error != null)
        ErrorView(error!, onRetry: _load)
      else if (loading)
        const Loading()
      else
        LayoutBuilder(builder: (c, cons) {
          final list = tab == '학생' ? _studentTable() : _teacherTable();
          final side = Column(children: [_addPanel(), const SizedBox(height: 12), _csvPanel()]);
          if (cons.maxWidth < 1000) return Column(children: [if (tab == '학생') ...[side, const SizedBox(height: 16)], list]);
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 3, child: list),
            if (tab == '학생') ...[const SizedBox(width: 16), Expanded(flex: 2, child: side)],
          ]);
        }),
      const SizedBox(height: 16),
      const Text('학생을 삭제하면 그 학생의 건강 기록과 사진도 함께 지워지고 되돌릴 수 없어요. 삭제 전에 한 번 더 확인 창이 떠요.',
          style: TextStyle(fontSize: 13, color: C.sub)),
    ]);
  }

  Widget _studentTable() {
    final rows = students.where((s) => q.isEmpty || s.name.contains(q) || s.loginId.contains(q)).toList();
    return Panel(
      padding: EdgeInsets.zero,
      radius: 16,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            decoration: const InputDecoration(prefixIcon: Icon(LucideIcons.search, size: 18), hintText: '이름 또는 학번 검색'),
            onChanged: (v) => setState(() => q = v.trim()),
          ),
        ),
        if (rows.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('학생이 없어요.', style: TextStyle(color: C.sub))),
        for (final s in rows)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.lineSoft))),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              children: [
                SizedBox(
                  width: 300,
                  child: Row(children: [
                    SizedBox(width: 64, child: Text(s.loginId)),
                    SizedBox(width: 90, child: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700))),
                    Expanded(
                      child: Text(
                          '${s.firstLoginAt == null ? '로그인 전' : '로그인함'} · 기록 ${logCounts[s.id] ?? 0}일',
                          style: const TextStyle(fontSize: 13, color: C.sub)),
                    ),
                  ]),
                ),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  TextButton(onPressed: () => _resetPw(s), child: const Text('비밀번호 초기화')),
                  TextButton(
                      style: TextButton.styleFrom(foregroundColor: C.warn),
                      onPressed: () => _delete(s),
                      child: const Text('삭제')),
                ]),
              ],
            ),
          ),
      ]),
    );
  }

  Widget _teacherTable() => Panel(
        padding: EdgeInsets.zero,
        radius: 16,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final t in teachers)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.lineSoft))),
              child: Row(children: [
                Dot(switch (t.role) { 'nurse' => 'role_nurse', 'pe' => 'role_pe', _ => 'role_nutrition' }, size: 32),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${t.name} · ${t.roleLabel}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                        '아이디 ${t.loginId} · ${t.role == 'nurse' ? '전체 학생' : '의뢰 학생 ${refs.where((r) => r.kind == (t.role == 'pe' ? 'exercise' : 'nutrition') && r.status != 'done').length}명'}',
                        style: const TextStyle(fontSize: 13, color: C.sub)),
                  ]),
                ),
                if (t.id != widget.me.id) ...[
                  TextButton(onPressed: () => _resetPw(t), child: const Text('비밀번호 초기화')),
                  TextButton(
                      style: TextButton.styleFrom(foregroundColor: C.warn), onPressed: () => _delete(t), child: const Text('삭제')),
                ],
              ]),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: OutlinedButton.icon(
                onPressed: _addTeacher, icon: const Icon(LucideIcons.plus, size: 18), label: const Text('체육·영양 선생님 계정 추가')),
          ),
        ]),
      );

  Widget _addPanel() => Panel(
        radius: 16,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('학생 한 명 추가', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: LabeledField('학년', TextField(controller: gC, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: '2')))),
            const SizedBox(width: 8),
            Expanded(child: LabeledField('반', TextField(controller: cC, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: '3')))),
            const SizedBox(width: 8),
            Expanded(child: LabeledField('번호', TextField(controller: nC, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: '15')))),
          ]),
          const SizedBox(height: 10),
          LabeledField('이름', TextField(controller: nameC, decoration: const InputDecoration(hintText: '이름'))),
          const SizedBox(height: 10),
          LabeledField('처음 비밀번호', TextField(controller: pwC, decoration: const InputDecoration(hintText: '예: 생년월일 6자리'))),
          const SizedBox(height: 10),
          const Text('추가하면 학생은 바로 학번과 처음 비밀번호로 로그인할 수 있어요. 비밀번호는 나중에 학생이 직접 바꿀 수 있어요.',
              style: TextStyle(fontSize: 13, color: C.sub, height: 1.5)),
          const SizedBox(height: 12),
          FilledButton(onPressed: adding ? null : _addOne, child: const Text('추가하기')),
        ]),
      );

  Widget _csvPanel() => Panel(
        radius: 16,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('여러 명 한 번에 등록', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          const Text('엑셀에서 학년, 반, 번호, 이름 (+ 처음 비밀번호, 선택) 순서로 적고 "CSV UTF-8"로 저장해 올리세요.',
              style: TextStyle(fontSize: 13, color: C.sub, height: 1.5)),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(8)),
            child: const Text('학년,반,번호,이름,비밀번호\n2,3,15,홍길동,070315\n2,3,16,김영희,', style: TextStyle(fontFamily: 'monospace', fontSize: 13)),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(onPressed: _csv, icon: const Icon(LucideIcons.upload, size: 18), label: const Text('CSV 파일 올리기')),
        ]),
      );
}
