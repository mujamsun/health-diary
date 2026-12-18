/// 서버 연결 정보.
/// 빌드할 때 --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=... 로 넣어요.
/// (GitHub Actions 에서는 저장소 Secrets 에서 자동으로 넣어요.)
class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL', defaultValue: 'http://127.0.0.1:54321');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: '');

  /// 웹앱·다운로드 페이지 주소 (끝에 / 포함). 새 버전 확인에 써요.
  static const siteUrl = String.fromEnvironment('SITE_URL', defaultValue: 'https://mujamsun.github.io/health-diary/');

  /// 아이디(학번 등)를 로그인 이메일로 바꿀 때 쓰는 도메인. SQL 의 login_domain() 과 같아야 해요.
  static const loginDomain = 'sdh-health.local';

  /// 종이컵 1컵(ml)
  static const cupMl = 180;
  static const schoolName = '서울디지텍고등학교';
}
