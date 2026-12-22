import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../ui/account_sheet.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../../update_check.dart';
import 'dashboard_screen.dart';
import 'mission_screens.dart';
import 'student_list_screen.dart';
import 'manage_screen.dart';
import 'missing_notice_screen.dart';
import 'referral_screens.dart';

class _Menu {
  final String label;
  final IconData icon;
  final Widget Function() build;
  _Menu(this.label, this.icon, this.build);
}

class TeacherShell extends StatefulWidget {
  final Profile me;
  const TeacherShell({super.key, required this.me});
  @override
  State<TeacherShell> createState() => _TeacherShellState();
}

class _TeacherShellState extends State<TeacherShell> {
  int sel = 0;
  int gen = 0;
  late final List<_Menu> menus;
  int unreadNoti = 0;

  @override
  void initState() {
    super.initState();
    final me = widget.me;
    menus = me.role == 'nurse'
        ? [
            _Menu('대시보드', LucideIcons.layoutDashboard, () => DashboardScreen(me: me)),
            _Menu('오늘의 미션', LucideIcons.target, () => const MissionListScreen()),
            _Menu('학생 목록', LucideIcons.users, () => StudentListScreen(me: me)),
            _Menu('미작성 학생 알림', LucideIcons.bellRing, () => const MissingNoticeScreen()),
            _Menu('학생 관리', LucideIcons.userCog, () => ManageScreen(me: me)),
          ]
        : [
            _Menu('의뢰받은 학생', LucideIcons.users, () => ReferralListScreen(me: me)),
          ];
    _loadNoti();
  }

  Future<void> _loadNoti() async {
    try {
      final n = await Repo.myNotifications();
      if (mounted) setState(() => unreadNoti = n.where((x) => x.readAt == null).length);
    } catch (_) {}
  }

  String get subtitle => switch (widget.me.role) {
        'nurse' => '보건실 관리자',
        'pe' => '맞춤형 운동 상담',
        _ => '영양 상담·교육',
      };
  String get roleIcon => switch (widget.me.role) { 'nurse' => 'role_nurse', 'pe' => 'role_pe', _ => 'role_nutrition' };

  void _select(int i) => setState(() {
        sel = i;
        gen++;
      });

  Widget _content() => Navigator(
        key: ValueKey('nav$sel-$gen'),
        onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => menus[sel].build()),
      );

  Widget _sidebar({bool drawer = false}) => Container(
        width: 232,
        color: C.white,
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
            child: Row(children: [
              ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset('assets/app/app_icon_full.png', width: 36, height: 36, filterQuality: FilterQuality.none)),
              const SizedBox(width: 10),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('SDH 건강교실', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                Text(subtitle, style: const TextStyle(fontSize: 12, color: C.sub)),
              ]),
            ]),
          ),
          for (final (i, m) in menus.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Material(
                color: i == sel ? C.mint : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    if (drawer) Navigator.of(context).pop();
                    _select(i);
                  },
                  child: SizedBox(
                    height: 44,
                    child: Row(children: [
                      const SizedBox(width: 12),
                      Icon(m.icon, size: 20, color: i == sel ? C.primaryDark : const Color(0xFF3D4743)),
                      const SizedBox(width: 10),
                      Text(m.label,
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: i == sel ? FontWeight.w700 : FontWeight.w400,
                              color: i == sel ? C.primaryDark : const Color(0xFF3D4743))),
                    ]),
                  ),
                ),
              ),
            ),
          ListTile(
            dense: true,
            leading: Badge(
              isLabelVisible: unreadNoti > 0,
              label: Text('$unreadNoti'),
              child: const Icon(LucideIcons.bell, size: 20),
            ),
            title: const Text('알림', style: TextStyle(fontSize: 15)),
            onTap: () async {
              if (drawer) Navigator.of(context).pop();
              await showNotifications(context);
              _loadNoti();
            },
          ),
          const Spacer(),
          const Divider(color: C.lineSoft),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
            child: Row(children: [
              Dot(roleIcon, size: 32),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(widget.me.name, style: const TextStyle(fontWeight: FontWeight.w500)),
                  Text(widget.me.roleLabel, style: const TextStyle(fontSize: 12, color: C.sub)),
                ]),
              ),
            ]),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(alignment: Alignment.centerLeft, foregroundColor: C.sub),
            onPressed: () => showChangePassword(context),
            icon: const Icon(LucideIcons.keyRound, size: 16),
            label: const Text('비밀번호 바꾸기'),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(alignment: Alignment.centerLeft, foregroundColor: C.sub),
            onPressed: () => checkForUpdate(context, manual: true),
            icon: const Icon(LucideIcons.download, size: 16),
            label: Text('업데이트 확인 (${AppVersion.label})'),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(alignment: Alignment.centerLeft, foregroundColor: C.sub),
            onPressed: Repo.signOut,
            icon: const Icon(LucideIcons.logOut, size: 16),
            label: const Text('로그아웃'),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    if (wide) {
      return Scaffold(
        body: Row(children: [
          SafeArea(right: false, child: _sidebar()),
          const VerticalDivider(width: 1, color: C.line),
          Expanded(child: SafeArea(left: false, child: _content())),
        ]),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(menus[sel].label, style: const TextStyle(fontWeight: FontWeight.w700)),
        backgroundColor: C.white,
      ),
      drawer: Drawer(backgroundColor: C.white, child: SafeArea(child: _sidebar(drawer: true))),
      body: SafeArea(child: _content()),
    );
  }
}

Future<void> showNotifications(BuildContext context) async {
  final list = await Repo.myNotifications();
  if (!context.mounted) return;
  await showDialog(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('알림'),
      content: SizedBox(
        width: 420,
        child: list.isEmpty
            ? const Text('알림이 없어요.')
            : ListView(shrinkWrap: true, children: [
                for (final n in list)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: n.readAt == null
                        ? Container(width: 8, height: 8, decoration: const BoxDecoration(color: C.warn, shape: BoxShape.circle))
                        : const SizedBox(width: 8),
                    title: Text(n.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${n.body ?? ''}\n${whenLabel(n.createdAt)}'),
                  ),
              ]),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('닫기'))],
    ),
  );
  await Repo.markNotificationsRead();
}

/// 선생님 화면 공통 머리말
class PageHeader extends StatelessWidget {
  final String title;
  final String? sub;
  final List<Widget> actions;
  final bool back;
  const PageHeader(this.title, {super.key, this.sub, this.actions = const [], this.back = false});
  @override
  Widget build(BuildContext context) => Wrap(
        crossAxisAlignment: WrapCrossAlignment.end,
        alignment: WrapAlignment.spaceBetween,
        spacing: 16,
        runSpacing: 12,
        children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            if (back && Navigator.of(context).canPop()) ...[
              IconButton.outlined(
                tooltip: '뒤로',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(LucideIcons.chevronLeft),
              ),
              const SizedBox(width: 12),
            ],
            Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              if (sub != null) Text(sub!, style: const TextStyle(fontSize: 14, color: C.sub)),
              Text(title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
            ]),
          ]),
          if (actions.isNotEmpty) Wrap(spacing: 8, runSpacing: 8, children: actions),
        ],
      );
}

/// 이름 첫 글자 원
class Initial extends StatelessWidget {
  final String name;
  final bool warn;
  const Initial(this.name, {super.key, this.warn = false});
  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: warn ? C.warnBg : C.mint, shape: BoxShape.circle),
        child: Text(name.isEmpty ? '?' : name.characters.first,
            style: TextStyle(fontWeight: FontWeight.w700, color: warn ? C.warn : C.primaryDark)),
      );
}
