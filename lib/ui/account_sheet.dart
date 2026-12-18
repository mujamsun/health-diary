import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../data/models.dart';
import '../data/repo.dart';
import '../update_check.dart';
import 'theme.dart';
import 'widgets.dart';

/// 내 계정: 비밀번호 바꾸기, 로그아웃
Future<void> showAccountSheet(BuildContext context, Profile me) => showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: C.white,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(me.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            Text('${me.roleLabel} · ${me.loginId}${me.classLabel.isEmpty ? '' : ' · ${me.classLabel}'}',
                style: const TextStyle(color: C.sub)),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(LucideIcons.keyRound),
              title: const Text('비밀번호 바꾸기'),
              onTap: () {
                Navigator.pop(c);
                showChangePassword(context);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(LucideIcons.download),
              title: const Text('업데이트 확인'),
              subtitle: Text('지금 버전 ${AppVersion.label}'),
              onTap: () {
                Navigator.pop(c);
                checkForUpdate(context, manual: true);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(LucideIcons.logOut),
              title: const Text('로그아웃'),
              onTap: () {
                Navigator.pop(c);
                Repo.signOut();
              },
            ),
          ]),
        ),
      ),
    );

Future<void> showChangePassword(BuildContext context) async {
  final a = TextEditingController(), b = TextEditingController();
  String? err;
  await showDialog(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: const Text('비밀번호 바꾸기'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: a, obscureText: true, decoration: const InputDecoration(hintText: '새 비밀번호 (6자 이상)')),
          const SizedBox(height: 10),
          TextField(controller: b, obscureText: true, decoration: const InputDecoration(hintText: '새 비밀번호 확인')),
          if (err != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err!, style: const TextStyle(color: C.warn))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('취소')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(64, 44)),
            onPressed: () async {
              if (a.text.length < 6) return set(() => err = '6자 이상으로 입력해 주세요.');
              if (a.text != b.text) return set(() => err = '두 비밀번호가 달라요.');
              try {
                await Repo.changePassword(a.text);
                if (c.mounted) Navigator.pop(c);
                if (context.mounted) toast(context, '비밀번호를 바꿨어요.');
              } catch (e) {
                set(() => err = friendlyError(e));
              }
            },
            child: const Text('바꾸기'),
          ),
        ],
      ),
    ),
  );
}
