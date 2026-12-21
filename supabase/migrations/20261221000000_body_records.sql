-- =====================================================================
-- 신체·인바디 기록, 혈압·혈당 관리 대상, 기타 건강 문제
-- + 보건 선생님 아이디를 Health_Teacher 로 변경
-- Supabase 대시보드 > SQL Editor 에 전체를 붙여넣고 Run 하세요. (한 번만)
-- =====================================================================

-- ---------------------------------------------------------------------
-- 학생별 건강 정보: 혈압·혈당 관리 대상 여부(보건 선생님이 지정), 기타 건강 문제
-- ---------------------------------------------------------------------
create table public.health_profiles (
  student_id uuid primary key references public.profiles(id) on delete cascade,
  track_bp boolean not null default false,
  track_glucose boolean not null default false,
  conditions text,
  updated_at timestamptz not null default now()
);
create trigger health_profiles_touch before update on public.health_profiles
  for each row execute function public.touch_updated_at();

-- ---------------------------------------------------------------------
-- 신체 기록 (키, 체중, 인바디, 혈압, 혈당). 모든 수치는 선택 입력.
-- ---------------------------------------------------------------------
create table public.body_records (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.profiles(id) on delete cascade,
  measured_on date not null,
  height_cm numeric(4,1),
  weight_kg numeric(4,1),
  muscle_kg numeric(4,1),     -- 골격근량
  fat_kg numeric(4,1),        -- 체지방량
  fat_pct numeric(4,1),       -- 체지방률
  bp_sys int,                 -- 수축기 혈압
  bp_dia int,                 -- 이완기 혈압
  glucose int,                -- 혈당 (mg/dL)
  glucose_timing text check (glucose_timing in ('공복','식후','기타')),
  memo text,
  -- storage 경로 목록 (bucket: meal-photos, 경로 <학생 id>/body/<파일>)
  photos text[] not null default '{}',
  entered_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index on public.body_records (student_id, measured_on);
create trigger body_records_touch before update on public.body_records
  for each row execute function public.touch_updated_at();

alter table public.health_profiles enable row level security;
alter table public.body_records enable row level security;

-- 학생: 자기 것만 / 보건: 전체 / 체육·영양: get_referral_body 함수로 인바디 수치만
create policy "hp: 학생 조회" on public.health_profiles for select using (student_id = auth.uid());
create policy "hp: 보건 전체" on public.health_profiles for all
  using (public.my_role() = 'nurse') with check (public.my_role() = 'nurse');

create policy "body: 학생 본인" on public.body_records for all
  using (student_id = auth.uid()) with check (student_id = auth.uid() and public.my_role() = 'student');
create policy "body: 보건 전체" on public.body_records for all
  using (public.my_role() = 'nurse') with check (public.my_role() = 'nurse');

-- 학생이 자기 "기타 건강 문제"를 적음 (관리 대상 여부는 못 바꿈)
create or replace function public.set_my_conditions(p_text text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if public.my_role() is distinct from 'student' then raise exception '권한이 없어요.'; end if;
  insert into public.health_profiles (student_id, conditions)
  values (auth.uid(), nullif(trim(p_text), ''))
  on conflict (student_id) do update set conditions = excluded.conditions;
end $$;

-- 체육/영양 선생님: 의뢰 학생의 키·체중·인바디 수치만 (혈압·혈당·사진·메모 제외)
create or replace function public.get_referral_body(p_student uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if public.my_role() not in ('pe','nutrition') or not public.is_referred_to_me(p_student) then
    raise exception '권한이 없어요.';
  end if;
  return coalesce((select jsonb_agg(jsonb_build_object(
      'id', b.id, 'student_id', b.student_id, 'measured_on', b.measured_on,
      'height_cm', b.height_cm, 'weight_kg', b.weight_kg,
      'muscle_kg', b.muscle_kg, 'fat_kg', b.fat_kg, 'fat_pct', b.fat_pct
    ) order by b.measured_on, b.created_at)
    from public.body_records b
    where b.student_id = p_student
      and coalesce(b.height_cm, b.weight_kg, b.muscle_kg, b.fat_kg, b.fat_pct) is not null), '[]'::jsonb);
end $$;

revoke execute on function public.set_my_conditions from anon;
revoke execute on function public.get_referral_body from anon;

-- ---------------------------------------------------------------------
-- 보건 선생님 아이디 nurse → Health_Teacher
-- (로그인 아이디는 대소문자를 구분하지 않아요. health_teacher 로 저장돼요.)
-- ---------------------------------------------------------------------
do $$
declare v_id uuid;
begin
  select id into v_id from public.profiles where login_id = 'nurse';
  if v_id is not null and not exists (select 1 from public.profiles where login_id = 'health_teacher') then
    update public.profiles set login_id = 'health_teacher' where id = v_id;
    update auth.users set email = 'health_teacher@' || public.login_domain(), updated_at = now() where id = v_id;
    update auth.identities
      set identity_data = jsonb_set(identity_data, '{email}', to_jsonb('health_teacher@' || public.login_domain()))
      where user_id = v_id and provider = 'email';
  end if;
end $$;
