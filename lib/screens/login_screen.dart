import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config.dart';
import '../data/repo.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool teacher = false;
  bool keep = true;
  bool busy = false;
  String? error;
  final idC = TextEditingController();
  final pwC = TextEditingController();

  Future<void> _login() async {
    if (idC.text.trim().isEmpty || pwC.text.isEmpty) {
      setState(() => error = teacher ? '아이디와 비밀번호를 입력해 주세요.' : '학번과 비밀번호를 입력해 주세요.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('keep_login', keep);
      await Repo.signIn(idC.text, pwC.text);
    } catch (e) {
      if (mounted) setState(() => error = friendlyError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 48, 28, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Image.asset('assets/app/app_icon_full.png', width: 64, height: 64, filterQuality: FilterQuality.none),
                    ),
                    if (teacher) ...[const SizedBox(width: 12), const Dot('role_nurse', size: 40), const Dot('role_pe', size: 40), const Dot('role_nutrition', size: 40)],
                  ]),
                  const SizedBox(height: 16),
                  Text(teacher ? AppConfig.schoolName : '${AppConfig.schoolName} 보건실',
                      style: const TextStyle(fontSize: 15, color: C.sub, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 4),
                  Text(teacher ? 'SDH 건강교실 선생님 로그인' : 'SDH 건강교실',
                      style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, height: 1.3)),
                  const SizedBox(height: 36),
                  LabeledField(
                    teacher ? '아이디' : '학번',
                    TextField(
                      controller: idC,
                      autofillHints: const [AutofillHints.username],
                      keyboardType: teacher ? TextInputType.text : TextInputType.number,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(hintText: teacher ? '아이디' : '예: 20315 (2학년 3반 15번)'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  LabeledField(
                    '비밀번호',
                    TextField(
                      controller: pwC,
                      obscureText: true,
                      autofillHints: const [AutofillHints.password],
                      onSubmitted: (_) => _login(),
                      decoration: const InputDecoration(hintText: '비밀번호'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: () => setState(() => keep = !keep),
                    child: Row(children: [
                      Checkbox(value: keep, activeColor: C.primary, onChanged: (v) => setState(() => keep = v ?? true)),
                      const Text('로그인 상태 유지', style: TextStyle(fontSize: 14, color: C.sub)),
                    ]),
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4, bottom: 4),
                      child: Text(error!, style: const TextStyle(color: C.warn, fontWeight: FontWeight.w500)),
                    ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: busy ? null : _login,
                    child: busy
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: C.white))
                        : const Text('로그인'),
                  ),
                  const SizedBox(height: 40),
                  Text(
                    teacher
                        ? '계정 종류에 따라 보이는 화면이 달라요. 보건 선생님은 전체 학생을, 체육·영양 선생님은 보건 선생님이 상담을 의뢰한 학생만 볼 수 있어요.'
                        : '계정은 보건 선생님이 만들어 드려요.\n학년이 올라가 학번이 바뀌었다면 새 학번으로 로그인하세요.\n비밀번호를 잊었다면 보건실에 문의하세요.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 14, color: C.sub, height: 1.5),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => setState(() {
                      teacher = !teacher;
                      error = null;
                      idC.clear();
                      pwC.clear();
                    }),
                    child: Text(teacher ? '학생 로그인으로 돌아가기' : '선생님 로그인 (보건 · 체육 · 영양)'),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
