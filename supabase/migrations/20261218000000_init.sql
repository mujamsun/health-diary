-- =====================================================================
-- 서울디지텍고 건강일기 - 데이터베이스 설정
-- Supabase 대시보드 > SQL Editor 에 전체를 붙여넣고 Run 하세요.
-- (여러 번 실행해도 안전하지 않으니 새 프로젝트에서 한 번만 실행하세요.)
-- =====================================================================

create extension if not exists pgcrypto with schema extensions;

-- 로그인 아이디(학번 등)를 Supabase Auth 이메일로 바꿀 때 쓰는 도메인.
-- 앱의 lib/config.dart 의 loginDomain 과 같아야 해요.
create or replace function public.login_domain() returns text
language sql immutable as $$ select 'sdh-health.local' $$;

-- ---------------------------------------------------------------------
-- 테이블
-- ---------------------------------------------------------------------
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  role text not null check (role in ('student','nurse','pe','nutrition')),
  login_id text not null unique,
  name text not null,
  grade int,
  class_no int,
  number int,
  first_login_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.daily_logs (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.profiles(id) on delete cascade,
  log_date date not null,
  sleep_hours numeric(3,1),
  sleep_start time,
  wake_time time,
  stress text check (stress in ('낮음','중간','높음')),
  symptoms text[] not null default '{}',
  symptom_etc text,
  medicine text,
  memo text,
  water_cups numeric(4,1) not null default 0,
  -- {"이온음료":1, "카페인 음료":0.5, "주스":0, "우유":1, "기타":0, "기타이름":"식혜"}
  drinks jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (student_id, log_date)
);
create index on public.daily_logs (log_date);

create table public.meals (
  id uuid primary key default gen_random_uuid(),
  log_id uuid not null references public.daily_logs(id) on delete cascade,
  slot text not null check (slot in ('아침','간식1','점심','간식2','저녁','간식3')),
  place text,
  -- [{"name":"밥","cups":1}, ...]
  foods jsonb not null default '[]'::jsonb,
  -- storage 경로 목록 (bucket: meal-photos)
  photos text[] not null default '{}',
  updated_at timestamptz not null default now(),
  unique (log_id, slot)
);

create table public.exercises (
  id uuid primary key default gen_random_uuid(),
  log_id uuid not null references public.daily_logs(id) on delete cascade,
  time_slot text not null check (time_slot in ('아침','점심','저녁')),
  kind text,
  kind_etc text,
  minutes int,
  intensity text check (intensity in ('가볍게','보통','힘들게')),
  updated_at timestamptz not null default now(),
  unique (log_id, time_slot)
);

create table public.comments (
  id uuid primary key default gen_random_uuid(),
  log_id uuid not null references public.daily_logs(id) on delete cascade,
  student_id uuid not null references public.profiles(id) on delete cascade,
  author_id uuid references public.profiles(id) on delete set null,
  body text not null,
  created_at timestamptz not null default now(),
  read_at timestamptz
);
create index on public.comments (student_id, created_at desc);

create table public.referrals (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.profiles(id) on delete cascade,
  kind text not null check (kind in ('exercise','nutrition')),
  memo text,
  status text not null default 'requested' check (status in ('requested','in_progress','done')),
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (student_id, kind)
);

create table public.counsel_notes (
  id uuid primary key default gen_random_uuid(),
  referral_id uuid not null references public.referrals(id) on delete cascade,
  author_id uuid references public.profiles(id) on delete set null,
  body text not null,
  created_at timestamptz not null default now()
);

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  body text,
  created_at timestamptz not null default now(),
  read_at timestamptz
);
create index on public.notifications (user_id, created_at desc);

-- ---------------------------------------------------------------------
-- 도우미 함수
-- ---------------------------------------------------------------------
create or replace function public.my_role() returns text
language sql stable security definer set search_path = public as $$
  select role from public.profiles where id = auth.uid()
$$;

create or replace function public.referral_kind_for_role(r text) returns text
language sql immutable as $$
  select case r when 'pe' then 'exercise' when 'nutrition' then 'nutrition' end
$$;

-- 체육/영양 선생님이 이 학생을 의뢰받았는지
create or replace function public.is_referred_to_me(p_student uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.referrals r
    where r.student_id = p_student
      and r.kind = public.referral_kind_for_role(public.my_role())
  )
$$;

create or replace function public.touch_updated_at() returns trigger
language plpgsql as $$ begin new.updated_at = now(); return new; end $$;

create trigger daily_logs_touch before update on public.daily_logs
  for each row execute function public.touch_updated_at();
create trigger meals_touch before update on public.meals
  for each row execute function public.touch_updated_at();
create trigger exercises_touch before update on public.exercises
  for each row execute function public.touch_updated_at();
create trigger referrals_touch before update on public.referrals
  for each row execute function public.touch_updated_at();

-- ---------------------------------------------------------------------
-- 행 단위 접근 권한 (RLS)
-- 학생: 자기 기록만 / 보건: 전체 / 체육·영양: 의뢰받은 학생의 관련 기록만(함수로)
-- ---------------------------------------------------------------------
alter table public.profiles enable row level security;
alter table public.daily_logs enable row level security;
alter table public.meals enable row level security;
alter table public.exercises enable row level security;
alter table public.comments enable row level security;
alter table public.referrals enable row level security;
alter table public.counsel_notes enable row level security;
alter table public.notifications enable row level security;

-- profiles
create policy "profiles: 본인" on public.profiles for select using (id = auth.uid());
create policy "profiles: 보건 전체" on public.profiles for select using (public.my_role() = 'nurse');
create policy "profiles: 의뢰 학생" on public.profiles for select
  using (public.my_role() in ('pe','nutrition') and public.is_referred_to_me(id));
-- 선생님 이름은 모두 볼 수 있음 (코멘트, 상담 기록 작성자 표시)
create policy "profiles: 선생님 이름" on public.profiles for select
  using (auth.uid() is not null and role <> 'student');

-- daily_logs (체육·영양 선생님은 직접 조회 불가 → get_referral_logs 함수 사용)
create policy "logs: 학생 본인" on public.daily_logs for all
  using (student_id = auth.uid()) with check (student_id = auth.uid() and public.my_role() = 'student');
create policy "logs: 보건 조회" on public.daily_logs for select using (public.my_role() = 'nurse');

-- meals / exercises
create policy "meals: 학생 본인" on public.meals for all
  using (exists (select 1 from public.daily_logs l where l.id = log_id and l.student_id = auth.uid()))
  with check (exists (select 1 from public.daily_logs l where l.id = log_id and l.student_id = auth.uid()));
create policy "meals: 보건 조회" on public.meals for select using (public.my_role() = 'nurse');

create policy "ex: 학생 본인" on public.exercises for all
  using (exists (select 1 from public.daily_logs l where l.id = log_id and l.student_id = auth.uid()))
  with check (exists (select 1 from public.daily_logs l where l.id = log_id and l.student_id = auth.uid()));
create policy "ex: 보건 조회" on public.exercises for select using (public.my_role() = 'nurse');

-- comments
create policy "comments: 학생 조회" on public.comments for select using (student_id = auth.uid());
create policy "comments: 보건 전체" on public.comments for all
  using (public.my_role() = 'nurse') with check (public.my_role() = 'nurse' and author_id = auth.uid());

-- referrals
create policy "ref: 보건 전체" on public.referrals for all
  using (public.my_role() = 'nurse') with check (public.my_role() = 'nurse');
create policy "ref: 담당 선생님 조회" on public.referrals for select
  using (kind = public.referral_kind_for_role(public.my_role()));

-- counsel_notes
create policy "notes: 보건 조회" on public.counsel_notes for select using (public.my_role() = 'nurse');
create policy "notes: 담당 선생님" on public.counsel_notes for select
  using (exists (select 1 from public.referrals r where r.id = referral_id
                 and r.kind = public.referral_kind_for_role(public.my_role())));
create policy "notes: 담당 선생님 작성" on public.counsel_notes for insert
  with check (author_id = auth.uid() and exists (select 1 from public.referrals r where r.id = referral_id
                 and r.kind = public.referral_kind_for_role(public.my_role())));

-- notifications
create policy "noti: 본인" on public.notifications for select using (user_id = auth.uid());
create policy "noti: 본인 읽음" on public.notifications for update using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "noti: 보건 보내기" on public.notifications for insert with check (public.my_role() = 'nurse');

-- ---------------------------------------------------------------------
-- 계정 관리 함수 (보건 선생님만)
-- ---------------------------------------------------------------------
create or replace function public._create_user(
  p_login text, p_password text, p_role text, p_name text,
  p_grade int default null, p_class int default null, p_number int default null
) returns uuid
language plpgsql security definer set search_path = public, extensions, auth as $$
declare
  v_id uuid := gen_random_uuid();
  v_email text := lower(trim(p_login)) || '@' || public.login_domain();
begin
  if length(coalesce(p_password,'')) < 6 then
    raise exception '비밀번호는 6자 이상이어야 해요.';
  end if;
  if exists (select 1 from public.profiles where login_id = lower(trim(p_login))) then
    raise exception '이미 있는 아이디예요: %', p_login;
  end if;
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password,
    email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
    confirmation_token, email_change, email_change_token_new, recovery_token)
  values ('00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated', v_email,
    crypt(p_password, gen_salt('bf')), now(),
    '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now(), '', '', '', '');
  insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
  values (gen_random_uuid(), v_id, v_id::text,
    jsonb_build_object('sub', v_id::text, 'email', v_email, 'email_verified', true),
    'email', now(), now(), now());
  insert into public.profiles (id, role, login_id, name, grade, class_no, number)
  values (v_id, p_role, lower(trim(p_login)), p_name, p_grade, p_class, p_number);
  return v_id;
end $$;
revoke all on function public._create_user from public, anon, authenticated;

create or replace function public.admin_create_student(
  p_grade int, p_class int, p_number int, p_name text, p_password text
) returns uuid
language plpgsql security definer set search_path = public as $$
begin
  if public.my_role() is distinct from 'nurse' then raise exception '권한이 없어요.'; end if;
  return public._create_user(
    p_grade::text || lpad(p_class::text, 2, '0') || lpad(p_number::text, 2, '0'),
    p_password, 'student', p_name, p_grade, p_class, p_number);
end $$;

create or replace function public.admin_create_teacher(
  p_login text, p_password text, p_role text, p_name text
) returns uuid
language plpgsql security definer set search_path = public as $$
begin
  if public.my_role() is distinct from 'nurse' then raise exception '권한이 없어요.'; end if;
  if p_role not in ('pe','nutrition','nurse') then raise exception '역할이 올바르지 않아요.'; end if;
  return public._create_user(p_login, p_password, p_role, p_name);
end $$;

create or replace function public.admin_reset_password(p_user uuid, p_password text) returns void
language plpgsql security definer set search_path = public, extensions, auth as $$
begin
  if public.my_role() is distinct from 'nurse' then raise exception '권한이 없어요.'; end if;
  if length(coalesce(p_password,'')) < 6 then raise exception '비밀번호는 6자 이상이어야 해요.'; end if;
  update auth.users set encrypted_password = crypt(p_password, gen_salt('bf')), updated_at = now()
  where id = p_user;
end $$;

-- 사진 파일은 앱에서 먼저 지운 뒤 호출해요.
create or replace function public.admin_delete_user(p_user uuid) returns void
language plpgsql security definer set search_path = public, auth as $$
begin
  if public.my_role() is distinct from 'nurse' then raise exception '권한이 없어요.'; end if;
  if p_user = auth.uid() then raise exception '자기 계정은 지울 수 없어요.'; end if;
  delete from auth.users where id = p_user;  -- profiles 이하 기록은 cascade 로 함께 삭제
end $$;

-- 로그인할 때 앱이 호출: 첫 로그인 시각 기록
create or replace function public.mark_login() returns void
language sql security definer set search_path = public as $$
  update public.profiles set first_login_at = coalesce(first_login_at, now()) where id = auth.uid()
$$;

-- 학생이 코멘트를 읽음 처리
create or replace function public.mark_comments_read() returns void
language sql security definer set search_path = public as $$
  update public.comments set read_at = now() where student_id = auth.uid() and read_at is null
$$;

-- 날짜별 입력 학생 수 (보건 선생님 대시보드 달력)
create or replace function public.daily_input_counts(p_from date, p_to date)
returns table (log_date date, cnt bigint)
language plpgsql stable security definer set search_path = public as $$
begin
  if public.my_role() is distinct from 'nurse' then raise exception '권한이 없어요.'; end if;
  return query select l.log_date, count(*) from public.daily_logs l
    where l.log_date between p_from and p_to group by l.log_date;
end $$;

-- 미입력 학생에게 알림
create or replace function public.notify_missing(p_date date) returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if public.my_role() is distinct from 'nurse' then raise exception '권한이 없어요.'; end if;
  insert into public.notifications (user_id, title, body)
  select p.id, '건강일기를 기록해 주세요',
         to_char(p_date, 'FMMM"월" FMDD"일"') || ' 기록이 아직 없어요. 잠깐 시간 내서 적어 볼까요?'
  from public.profiles p
  where p.role = 'student'
    and not exists (select 1 from public.daily_logs l where l.student_id = p.id and l.log_date = p_date);
  get diagnostics n = row_count;
  return n;
end $$;

-- 의뢰가 생기면 담당 선생님께 알림
create or replace function public.on_referral_insert() returns trigger
language plpgsql security definer set search_path = public as $$
declare s text;
begin
  select name || ' (' || login_id || ')' into s from public.profiles where id = new.student_id;
  insert into public.notifications (user_id, title, body)
  select p.id,
    case new.kind when 'exercise' then '새 운동 상담 의뢰' else '새 영양 상담 의뢰' end,
    s || ' 학생 상담을 보건 선생님이 의뢰했어요.'
  from public.profiles p where p.role = case new.kind when 'exercise' then 'pe' else 'nutrition' end;
  return new;
end $$;
create trigger referral_notify after insert on public.referrals
  for each row execute function public.on_referral_insert();

-- 체육/영양 선생님용: 의뢰 학생의 관련 기록만 돌려줌
-- 체육: 날짜, 수면, 운동 / 영양: 날짜, 식사, 물, 음료
create or replace function public.get_referral_logs(p_student uuid, p_from date, p_to date)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare r text := public.my_role();
begin
  if r not in ('pe','nutrition') or not public.is_referred_to_me(p_student) then
    raise exception '권한이 없어요.';
  end if;
  if r = 'pe' then
    return coalesce((select jsonb_agg(jsonb_build_object(
      'log_date', l.log_date, 'sleep_hours', l.sleep_hours,
      'sleep_start', l.sleep_start, 'wake_time', l.wake_time,
      'exercises', coalesce((select jsonb_agg(to_jsonb(e) - 'log_id' - 'id') from public.exercises e where e.log_id = l.id), '[]'::jsonb)
    ) order by l.log_date desc) from public.daily_logs l
    where l.student_id = p_student and l.log_date between p_from and p_to), '[]'::jsonb);
  else
    return coalesce((select jsonb_agg(jsonb_build_object(
      'log_date', l.log_date, 'water_cups', l.water_cups, 'drinks', l.drinks,
      'meals', coalesce((select jsonb_agg(to_jsonb(m) - 'log_id' - 'id') from public.meals m where m.log_id = l.id), '[]'::jsonb)
    ) order by l.log_date desc) from public.daily_logs l
    where l.student_id = p_student and l.log_date between p_from and p_to), '[]'::jsonb);
  end if;
end $$;

-- 체육/영양 선생님: 의뢰 진행 상태 바꾸기
create or replace function public.set_referral_status(p_referral uuid, p_status text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_status not in ('requested','in_progress','done') then raise exception '상태가 올바르지 않아요.'; end if;
  update public.referrals set status = p_status
  where id = p_referral and kind = public.referral_kind_for_role(public.my_role());
  if not found then raise exception '권한이 없어요.'; end if;
end $$;

revoke execute on all functions in schema public from anon;

-- ---------------------------------------------------------------------
-- 음식 사진 저장소 (비공개). 경로: <학생 id>/<날짜>/<파일>
-- ---------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('meal-photos', 'meal-photos', false, 10485760, array['image/jpeg','image/png','image/webp','image/heic'])
on conflict (id) do nothing;

create policy "photos: 학생 본인" on storage.objects for all to authenticated
  using (bucket_id = 'meal-photos' and (storage.foldername(name))[1] = auth.uid()::text)
  with check (bucket_id = 'meal-photos' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "photos: 보건 전체" on storage.objects for all to authenticated
  using (bucket_id = 'meal-photos' and public.my_role() = 'nurse');
create policy "photos: 영양 의뢰 학생" on storage.objects for select to authenticated
  using (bucket_id = 'meal-photos' and public.my_role() = 'nutrition'
         and public.is_referred_to_me(((storage.foldername(name))[1])::uuid));
