import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../data/models.dart';
import '../../ui/theme.dart';
import 'home_screen.dart';
import 'record_screen.dart';
import 'history_screen.dart';
import 'comments_screen.dart';
import 'body_screen.dart';

class StudentShell extends StatefulWidget {
  final Profile me;
  const StudentShell({super.key, required this.me});
  @override
  State<StudentShell> createState() => _StudentShellState();
}

class _StudentShellState extends State<StudentShell> {
  int tab = 0;
  int gen = 0; // 탭을 바꿀 때마다 새로 불러오기

  void go(int i) => setState(() {
        tab = i;
        gen++;
      });

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(key: ValueKey('h$gen'), me: widget.me, onGo: go),
      RecordScreen(key: ValueKey('r$gen'), me: widget.me),
      HistoryScreen(key: ValueKey('y$gen'), me: widget.me),
      CommentsScreen(key: ValueKey('c$gen'), me: widget.me),
      BodyScreen(key: ValueKey('b$gen'), me: widget.me),
    ];
    return Scaffold(
      body: SafeArea(bottom: false, child: pages[tab]),
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: C.white,
          indicatorColor: C.mint,
          labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
              fontSize: 12,
              fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w400,
              color: s.contains(WidgetState.selected) ? C.primary : C.sub)),
          iconTheme: WidgetStateProperty.resolveWith(
              (s) => IconThemeData(color: s.contains(WidgetState.selected) ? C.primary : C.sub)),
        ),
        child: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: go,
          height: 68,
          destinations: const [
            NavigationDestination(icon: Icon(LucideIcons.house), label: '홈'),
            NavigationDestination(icon: Icon(LucideIcons.squarePen), label: '기록하기'),
            NavigationDestination(icon: Icon(LucideIcons.calendarDays), label: '지난 기록'),
            NavigationDestination(icon: Icon(LucideIcons.messageCircle), label: '코멘트'),
            NavigationDestination(icon: Icon(LucideIcons.activity), label: '몸 기록'),
          ],
        ),
      ),
    );
  }
}
