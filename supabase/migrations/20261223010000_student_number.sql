-- =====================================================================
-- 학번 바꾸기: 학년이 올라가 학번이 바뀌어도 기록이 그대로 이어지게
-- Supabase 대시보드 > SQL Editor 에 전체를 붙여넣고 Run 하세요.
--
-- 모든 건강 기록은 학번이 아니라 바뀌지 않는 계정 id 에 연결돼 있어요.
-- 그래서 계정은 그대로 두고 학번(로그인 아이디)과 학년·반·번호만 바꿔요.
-- =====================================================================

-- 졸업한 날. 졸업생은 학생 목록과 알림에서 빠지고 기록은 남아요.
alter table public.profiles add column if not exists graduated_on date;

-- p_changes: [{"id":"<학생 id>", "from":"20315", "grade":3, "class":2, "number":10},
--             {"id":"<학생 id>", "from":"30101", "graduate":true}, ...]
-- 하나라도 문제가 있으면 전체가 취소돼요. 바뀐 학생 수를 돌려줘요.
create or replace function public.admin_change_student_numbers(p_changes jsonb) returns int
language plpgsql security definer set search_path = public, auth as $$
declare
  c record;
  v_n int := 0;
  v_year text := to_char(now() at time zone 'Asia/Seoul', 'YYYY');
  v_login text;
  v_email text;
  v_taken text;
begin
  if public.my_role() is distinct from 'nurse' then raise exception '권한이 없어요.'; end if;
  -- 두 곳에서 동시에 바꾸지 못하게 잠금
  perform pg_advisory_xact_lock(hashtext('admin_change_student_numbers'));

  -- 1) 확인하고, 서로 학번을 주고받을 수 있게 먼저 모두 임시 학번으로 비워 둬요.
  for c in
    select * from jsonb_to_recordset(p_changes)
      as x(id uuid, "from" text, grade int, class int, number int, graduate boolean)
  loop
    if not coalesce(c.graduate, false)
       and not coalesce(c.grade between 1 and 9 and c.class between 1 and 99 and c.number between 1 and 99, false) then
      raise exception '학년 반 번호가 올바르지 않아요: %', c."from";
    end if;
    update public.profiles set login_id = 'tmp-' || id
      where id = c.id and role = 'student' and login_id = c."from";
    if not found then
      raise exception '학번 %인 학생을 찾지 못했어요. 화면을 새로 고치고 다시 해 주세요.', c."from";
    end if;
    update auth.users set email = 'tmp-' || id || '@' || public.login_domain() where id = c.id;
  end loop;

  -- 2) 새 학번 넣기
  for c in
    select * from jsonb_to_recordset(p_changes)
      as x(id uuid, "from" text, grade int, class int, number int, graduate boolean)
  loop
    if coalesce(c.graduate, false) then
      v_login := c."from" || ' (' || v_year || ' 졸업)';
      if exists (select 1 from public.profiles where login_id = v_login) then
        v_login := v_login || ' ' || left(c.id::text, 4);
      end if;
      v_email := 'grad-' || c.id || '@' || public.login_domain();
    else
      v_login := c.grade::text || lpad(c.class::text, 2, '0') || lpad(c.number::text, 2, '0');
      v_email := v_login || '@' || public.login_domain();
      select name into v_taken from public.profiles where login_id = v_login;
      if found then
        raise exception '학번 %은 이미 % 학생이 쓰고 있어요.', v_login, v_taken;
      end if;
    end if;

    update public.profiles set login_id = v_login,
      grade = case when c.graduate then null else c.grade end,
      class_no = case when c.graduate then null else c.class end,
      number = case when c.graduate then null else c.number end,
      graduated_on = case when c.graduate then (now() at time zone 'Asia/Seoul')::date end
      where id = c.id;
    update auth.users set email = v_email, updated_at = now() where id = c.id;
    update auth.identities
      set identity_data = jsonb_set(identity_data, '{email}', to_jsonb(v_email)), updated_at = now()
      where user_id = c.id and provider = 'email';

    if not coalesce(c.graduate, false) then
      insert into public.notifications (user_id, title, body)
      values (c.id, '학번이 바뀌었어요',
        '새 학번은 ' || v_login || '이에요. 다음에 로그인할 때 새 학번을 써 주세요. 비밀번호와 지금까지의 기록은 그대로예요.');
    end if;
    v_n := v_n + 1;
  end loop;
  return v_n;
end $$;

revoke execute on function public.admin_change_student_numbers(jsonb) from public, anon;
grant execute on function public.admin_change_student_numbers(jsonb) to authenticated;

-- 대시보드의 "미입력 학생에게 알림 보내기"에서 졸업생은 빼요.
create or replace function public.notify_missing(p_date date) returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if public.my_role() is distinct from 'nurse' then raise exception '권한이 없어요.'; end if;
  insert into public.notifications (user_id, title, body)
  select p.id, '건강일기를 기록해 주세요',
         to_char(p_date, 'FMMM"월" FMDD"일"') || ' 기록이 아직 없어요. 잠깐 시간 내서 적어 볼까요?'
  from public.profiles p
  where p.role = 'student' and p.graduated_on is null
    and not exists (select 1 from public.daily_logs l where l.student_id = p.id and l.log_date = p_date);
  get diagnostics n = row_count;
  return n;
end $$;
