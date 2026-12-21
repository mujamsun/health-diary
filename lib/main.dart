import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config.dart';
import 'data/models.dart';
import 'data/repo.dart';
import 'screens/login_screen.dart';
import 'screens/student/student_shell.dart';
import 'screens/teacher/teacher_shell.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';
import 'update_check.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ko');
  if (AppConfig.supabaseAnonKey.isEmpty || AppConfig.supabaseUrl.contains('YOUR-PROJECT')) {
    runApp(MaterialApp(
      theme: buildTheme(),
      home: const Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('서버 연결 정보가 아직 설정되지 않았어요.\nsupabase_config.json 을 채운 뒤 다시 빌드해 주세요.',
                textAlign: TextAlign.center),
          ),
        ),
      ),
    ));
    return;
  }
  await Supabase.initialize(url: AppConfig.supabaseUrl, anonKey: AppConfig.supabaseAnonKey);
  // '로그인 상태 유지'를 끈 경우 앱을 다시 열면 로그아웃
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool('keep_login') == false && sb.auth.currentSession != null) {
    await sb.auth.signOut();
  }
  runApp(const HealthDiaryApp());
}

class HealthDiaryApp extends StatelessWidget {
  const HealthDiaryApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'SDH 건강교실',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: const Locale('ko'),
        supportedLocales: const [Locale('ko')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        home: const AuthGate(),
      );
}

/// 로그인 여부와 역할에 따라 첫 화면을 고름
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  Future<Profile?>? _profile;
  String? _uid;

  @override
  void initState() {
    super.initState();
    _sync();
    // 시작할 때 새 버전 확인
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) checkForUpdate(context);
    });
    sb.auth.onAuthStateChange.listen((_) {
      if (mounted) setState(_sync);
    });
  }

  void _sync() {
    final uid = sb.auth.currentUser?.id;
    if (uid != _uid) {
      _uid = uid;
      _profile = uid == null ? null : Repo.myProfile();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_uid == null) return const LoginScreen();
    return FutureBuilder<Profile?>(
      key: ValueKey(_uid),
      future: _profile,
      builder: (c, s) {
        if (s.connectionState != ConnectionState.done) return const Scaffold(body: Loading());
        if (s.hasError || s.data == null) {
          return Scaffold(
            body: ErrorView(s.error ?? '계정 정보를 찾을 수 없어요. 보건실에 문의하세요.', onRetry: () async {
              await Repo.signOut();
            }),
          );
        }
        final p = s.data!;
        return p.role == 'student' ? StudentShell(me: p) : TeacherShell(me: p);
      },
    );
  }
}
