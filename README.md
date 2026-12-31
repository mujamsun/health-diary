# SDH 건강교실 (서울디지텍고등학교 보건실)

학생이 매일 수면·스트레스·식사·운동·물·몸 상태를 기록하고, 보건 선생님이 확인하고 코멘트를 남기는 앱이에요.
키·체중·인바디(골격근량, 체지방량, 체지방률)는 학생이나 보건 선생님이 입력하고, 학생별 변화를 그래프로 볼 수 있어요. 혈압·혈당은 보건 선생님이 관리 대상으로 지정한 학생만 입력해요.
보건 선생님은 체육·영양 선생님께 상담을 의뢰할 수 있고, 의뢰받은 선생님은 그 학생의 관련 기록만 볼 수 있어요.

- 앱: Flutter (안드로이드 APK, 아이폰은 웹앱, 윈도우, 맥)
- 서버: Supabase (로그인, 데이터베이스, 음식 사진 저장)

## 처음 한 번 설정하기

### 1. Supabase
1. [supabase.com](https://supabase.com)에서 새 프로젝트를 만들어요 (Region: Seoul).
2. 왼쪽 **SQL Editor**에서 `supabase/migrations/20261218000000_init.sql` 내용을 전부 붙여넣고 **Run**.
3. `supabase/first_account.sql`의 비밀번호를 바꿔서 **Run** → 보건 선생님 계정(아이디 `Health_Teacher`)이 만들어져요.
4. 이어서 `supabase/migrations/` 안의 나머지 파일을 날짜 순서대로 하나씩 **Run** 해요.
   이미 쓰고 있는 프로젝트라면, 새로 생긴 파일만 실행하면 돼요. (예: `20261221000000_body_records.sql` 신체·인바디 기록, `20261222030000_comment_attachments.sql` 코멘트 첨부)
5. **Project Settings → API** (또는 Connect)에서 `Project URL`과 `anon`(또는 `publishable`) 키를 복사해 `supabase_config.json`에 넣고 커밋해요.
   이 두 값은 앱 안에 들어가는 공개용 값이라 저장소에 있어도 괜찮아요. **service_role / secret 키는 절대 넣지 마세요.**

6. 휴대폰 알림 서버: **Edge Functions → Deploy a new function → Via Editor**에서 이름을 `push`로 하고 `supabase/functions/push/index.ts` 내용을 전부 붙여넣어 배포해요.
   배포한 뒤 함수 설정에서 **Verify JWT**를 꺼요. (보건 선생님인지는 함수가 데이터베이스로 직접 확인해요.) 따로 넣을 키는 없어요.

### 2. GitHub Pages (웹앱 + 설치 파일 다운로드 페이지)
저장소 **Settings → Pages → Source**를 **GitHub Actions**로 바꿔요.
그 뒤 `main`에 코드가 올라갈 때마다 자동으로 빌드되고 아래 주소에 올라가요.
- 웹앱: `https://mujamsun.github.io/health-diary/`
- 설치 파일: `https://mujamsun.github.io/health-diary/download/`

### 3. (선택) 안드로이드 서명 키
저장소 **Settings → Secrets and variables → Actions**에 `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`를 넣으면
APK가 항상 같은 키로 서명돼서, 새 버전을 기존 앱 위에 바로 설치할 수 있어요. (없으면 업데이트 때 앱을 지우고 다시 설치해야 해요. 기록은 서버에 있어서 지워지지 않아요.)

## 사용하는 법
- 보건 선생님: 선생님 로그인 → 학생 관리에서 학생을 한 명씩 또는 CSV로 등록 → 학생에게 학번과 처음 비밀번호를 알려 줘요.
- 새 학년: 학생을 다시 등록하지 말고 학번만 바꿔요. 학생 관리에서 한 명은 **학번 변경**, 여러 명은 **새 학년 학번 한 번에 바꾸기**를 써요.
  기록, 코멘트, 별점, 비밀번호는 그대로 이어지고, 졸업생은 졸업생 탭에서 기록을 볼 수 있어요. (`20261223010000_student_number.sql` 실행 필요)
- 미작성 학생 알림: 왼쪽 메뉴에서 문구를 적고 **알림 보내기**를 누르면 일기를 안 쓴 학생에게 휴대폰 알림이 한 번에 가요.
  알림을 안 켠 학생에게는 앱 안 알림만 가고, 필요하면 **문자 쓰기**로 선생님 휴대폰의 문자 앱을 열어 따로 보낼 수 있어요.
  문자용 전화번호는 그 화면에서 한 명씩 또는 CSV(학번, 전화번호)로 등록해요. **전화번호가 든 파일은 이 저장소에 올리지 마세요.**
- 학생이 휴대폰 알림을 받으려면 웹앱 홈 화면에서 **알림 켜기**를 한 번 눌러야 해요. 아이폰은 사파리에서 "홈 화면에 추가"한 앱으로 들어가야 켤 수 있고, 안드로이드 APK 를 쓰는 학생은 앱의 안내를 눌러 웹앱에서 켜요.
- 학생: 학번과 비밀번호로 로그인 → 오늘 기록하기 (입력하는 대로 자동 저장).
- 오늘의 미션: 보건 선생님이 **오늘의 미션 → 새 미션**에서 기간(n주 i일), 하루 목표, 별점, 받을 학생을 정해 보내요. 학생은 홈 화면에서 매일 "오늘 다 했어요"를 누르고, 목표 일수를 채우면 별이 쌓여요. (`20261222010000_missions.sql` 실행 필요)
- 체육·영양 선생님 계정은 학생 관리 → 선생님 계정 탭에서 만들어요.

## 개발
```bash
flutter pub get
# 로컬 Supabase (Docker 필요)
supabase start
flutter run -d chrome --dart-define=SUPABASE_URL=http://127.0.0.1:54321 --dart-define=SUPABASE_ANON_KEY=<로컬 anon 키>
# 실제 서버로 실행
flutter run --dart-define-from-file=supabase_config.json
```

## 구조
- `lib/screens/student/` 학생 화면 (홈, 기록하기, 지난 기록, 코멘트)
- `lib/screens/teacher/` 선생님 화면 (대시보드, 학생 목록·상세, 학생 관리, 체육·영양 의뢰)
- `lib/data/` 데이터 모델과 Supabase 호출
- `supabase/migrations/` 테이블, 접근 권한(RLS), 계정 관리 함수
- `assets/icons/` 도트 아이콘, `assets/app/` 앱 아이콘
- `assets/emotes/<색>/` 코멘트 이모티콘 (색마다 같은 이름의 그림 16개. 파일이 없으면 기본 이모지로 보여요)

## 개인정보
학생 건강 정보는 민감정보예요. 실제로 쓰기 전에 학생·보호자 동의를 받아 주세요.
학생은 자기 기록만, 보건 선생님은 전체 기록을, 체육·영양 선생님은 의뢰받은 학생의 관련 기록만 볼 수 있도록 서버(RLS)에서 막혀 있어요.
