-- =====================================================================
-- 오늘의 미션과 별점
-- Supabase 대시보드 > SQL Editor 에 전체를 붙여넣고 Run 하세요. (한 번만)
--
-- 보건 선생님이 미션(기간 n주 i일, 하루 목표, 며칠 해내면 완수인지, 별점)을 정해 학생에게 보내고,
-- 학생은 매일 "오늘 다 했어요" 표시를 보내요. 목표 일수를 채우면 별점이 쌓여요.
-- 테이블은 직접 읽거나 쓸 수 없고(RLS 정책 없음), 아래 함수로만 다뤄요.
-- =====================================================================

create table public.missions (
  id uuid primary key default gen_random_uuid(),
  title text not null check (length(trim(title)) > 0),
  amount text not null check (length(trim(amount)) > 0),  -- 하루에 얼만큼 (예: 물 8컵)
  start_date date not null,
  weeks int not null default 0 check (weeks between 0 and 52),
  days int not null default 0 check (days between 0 and 6),
  total_days int not null generated always as (weeks * 7 + days) stored,
  end_date date not null generated always as (start_date + (weeks * 7 + days) - 1) stored,
  goal_days int not null,                                  -- 며칠 해내면 완수인지
  stars int not null default 1 check (stars between 1 and 5),
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  check (weeks * 7 + days >= 1),
  check (goal_days between 1 and weeks * 7 + days)
);

-- 미션을 받은 학생
create table public.mission_members (
  mission_id uuid not null references public.missions(id) on delete cascade,
  student_id uuid not null references public.profiles(id) on delete cascade,
  primary key (mission_id, student_id)
);
create index on public.mission_members (student_id);

-- 학생이 보낸 "오늘 다 했어요" 표시 (하루 한 번)
create table public.mission_checks (
  mission_id uuid not null,
  student_id uuid not null,
  check_date date not null,
  created_at timestamptz not null default now(),
  primary key (mission_id, student_id, check_date),
  foreign key (mission_id, student_id)
    references public.mission_members (mission_id, student_id) on delete cascade
);

-- 완수해서 받은 별점. 미션을 지워도 별점은 남아요.
create table public.star_awards (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.profiles(id) on delete cascade,
  mission_id uuid references public.missions(id) on delete set null,
  title text not null,
  stars int not null,
  created_at timestamptz not null default now(),
  unique (student_id, mission_id)
);

alter table public.missions enable row level security;
alter table public.mission_members enable row level security;
alter table public.mission_checks enable row level security;
alter table public.star_awards enable row level security;

-- 서버 시간대와 상관없이 한국 날짜로 "오늘"을 정해요.
create or replace function public.today_kst() returns date
language sql stable set search_path = public as $$ select (now() at time zone 'Asia/Seoul')::date $$;

-- ---------------------------------------------------------------------
-- 보건 선생님
-- ---------------------------------------------------------------------
create or replace function public.create_mission(
  p_title text, p_amount text, p_start date, p_weeks int, p_days int,
  p_goal_days int, p_stars int, p_students uuid[]
) returns uuid
language plpgsql security definer set search_path = public as $$
declare v_id uuid; n int;
begin
  if public.my_role() is distinct from 'nurse' then raise exception '권한이 없어요.'; end if;
  if p_start < public.today_kst() then raise exception '시작일은 오늘부터 고를 수 있어요.'; end if;

  insert into public.missions (title, amount, start_date, weeks, days, goal_days, stars, created_by)
  values (trim(p_title), trim(p_amount), p_start, p_weeks, p_days, p_goal_days, p_stars, auth.uid())
  returning id into v_id;

  insert into public.mission_members (mission_id, student_id)
  select v_id, p.id from public.profiles p where p.role = 'student' and p.id = any(p_students);
  get diagnostics n = row_count;
  if n = 0 then raise exception '미션을 받을 학생을 골라 주세요.'; end if;

  insert into public.notifications (user_id, title, body)
  select m.student_id, '새 미션이 왔어요',
         trim(p_title) || ' · ' || trim(p_amount) || ' (' || to_char(p_start, 'FMMM"월" FMDD"일"') || '부터)'
  from public.mission_members m where m.mission_id = v_id;
  return v_id;
end $$;

create or replace function public.delete_mission(p_mission uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if public.my_role() is distinct from 'nurse' then raise exception '권한이 없어요.'; end if;
  delete from public.missions where id = p_mission;
end $$;

-- 미션 목록과 요약 (받은 학생 수, 오늘 표시한 학생 수, 완수한 학생 수)
create or replace function public.list_missions() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if public.my_role() is distinct from 'nurse' then raise exception '권한이 없어요.'; end if;
  return jsonb_build_object(
    'today', public.today_kst(),
    'missions', coalesce((select jsonb_agg(to_jsonb(m) || jsonb_build_object(
        'members', (select count(*) from public.mission_members x where x.mission_id = m.id),
        'checked_today', (select count(*) from public.mission_checks x
                          where x.mission_id = m.id and x.check_date = public.today_kst()),
        'completed', (select count(*) from public.star_awards x where x.mission_id = m.id)
      ) order by m.created_at desc) from public.missions m), '[]'::jsonb));
end $$;

-- 미션 하나의 학생별 진행
create or replace function public.mission_progress(p_mission uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if public.my_role() is distinct from 'nurse' then raise exception '권한이 없어요.'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object(
      'student_id', p.id, 'name', p.name, 'login_id', p.login_id,
      'dates', coalesce((select jsonb_agg(c.check_date order by c.check_date) from public.mission_checks c
                         where c.mission_id = m.mission_id and c.student_id = p.id), '[]'::jsonb),
      'completed', exists (select 1 from public.star_awards a
                           where a.mission_id = m.mission_id and a.student_id = p.id)
    ) order by p.login_id)
    from public.mission_members m join public.profiles p on p.id = m.student_id
    where m.mission_id = p_mission), '[]'::jsonb);
end $$;

-- 학생별 별점 합계 (별이 있는 학생만, 많은 순)
create or replace function public.star_totals() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if public.my_role() is distinct from 'nurse' then raise exception '권한이 없어요.'; end if;
  return coalesce((select jsonb_agg(to_jsonb(t) order by t.stars desc, t.login_id) from (
      select p.id as student_id, p.name, p.login_id, sum(a.stars)::int as stars, count(*)::int as missions
      from public.star_awards a join public.profiles p on p.id = a.student_id
      group by p.id, p.name, p.login_id) t), '[]'::jsonb);
end $$;

-- ---------------------------------------------------------------------
-- 학생
-- ---------------------------------------------------------------------
create or replace function public.my_missions() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'today', public.today_kst(),
    'total_stars', (select coalesce(sum(stars), 0) from public.star_awards where student_id = auth.uid()),
    'awards', coalesce((select jsonb_agg(jsonb_build_object(
        'title', a.title, 'stars', a.stars, 'created_at', a.created_at) order by a.created_at desc)
      from public.star_awards a where a.student_id = auth.uid()), '[]'::jsonb),
    'missions', coalesce((select jsonb_agg((to_jsonb(m) - 'created_by') || jsonb_build_object(
        'dates', coalesce((select jsonb_agg(c.check_date order by c.check_date) from public.mission_checks c
                           where c.mission_id = m.id and c.student_id = auth.uid()), '[]'::jsonb),
        'completed', exists (select 1 from public.star_awards a
                             where a.mission_id = m.id and a.student_id = auth.uid())
      ) order by m.end_date, m.created_at)
      from public.missions m join public.mission_members x on x.mission_id = m.id
      where x.student_id = auth.uid()), '[]'::jsonb))
$$;

-- "오늘 다 했어요" 표시. 이번 표시로 완수했으면 받은 별 수를, 아니면 0을 돌려줘요.
create or replace function public.check_mission(p_mission uuid) returns int
language plpgsql security definer set search_path = public as $$
declare m public.missions; n int;
begin
  -- 두 기기에서 동시에 눌러도 한 번씩 처리되도록 잠금
  perform 1 from public.mission_members
    where mission_id = p_mission and student_id = auth.uid() for update;
  if not found then raise exception '내 미션이 아니에요.'; end if;
  select * into m from public.missions where id = p_mission;
  if public.today_kst() not between m.start_date and m.end_date then
    raise exception '미션 기간이 아니에요.';
  end if;
  if exists (select 1 from public.star_awards where mission_id = p_mission and student_id = auth.uid()) then
    return 0;  -- 이미 완수함
  end if;

  insert into public.mission_checks (mission_id, student_id, check_date)
  values (p_mission, auth.uid(), public.today_kst()) on conflict do nothing;
  select count(*) into n from public.mission_checks
    where mission_id = p_mission and student_id = auth.uid();
  if n < m.goal_days then return 0; end if;

  insert into public.star_awards (student_id, mission_id, title, stars)
  values (auth.uid(), p_mission, m.title, m.stars);
  return m.stars;
end $$;

-- 잘못 누른 오늘 표시 취소 (완수한 뒤에는 취소할 수 없어요)
create or replace function public.uncheck_mission(p_mission uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform 1 from public.mission_members
    where mission_id = p_mission and student_id = auth.uid() for update;
  if exists (select 1 from public.star_awards where mission_id = p_mission and student_id = auth.uid()) then
    raise exception '이미 완수한 미션이에요.';
  end if;
  delete from public.mission_checks
    where mission_id = p_mission and student_id = auth.uid() and check_date = public.today_kst();
end $$;

-- 로그인한 사용자만 호출 가능
do $$
declare f regprocedure;
begin
  foreach f in array array[
    'public.today_kst()', 'public.create_mission(text,text,date,int,int,int,int,uuid[])',
    'public.delete_mission(uuid)', 'public.list_missions()', 'public.mission_progress(uuid)',
    'public.star_totals()', 'public.my_missions()', 'public.check_mission(uuid)', 'public.uncheck_mission(uuid)'
  ]::regprocedure[] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
