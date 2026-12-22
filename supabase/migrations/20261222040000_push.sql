-- =====================================================================
-- 푸시 알림: 앱을 닫아 두어도 뜨는 알림을 서버가 직접 보내기
-- Supabase 대시보드 > SQL Editor 에 전체를 붙여넣고 Run 하세요. (한 번만)
-- 20261222020000_missing_sms.sql 을 먼저 실행해야 해요.
-- 실제 발송은 Edge Function(supabase/functions/push/index.ts)이 해요.
-- =====================================================================

-- 알림 서명 키. Edge Function 이 처음 쓰일 때 스스로 만들어 넣어요. 앱에서는 볼 수 없어요.
create table public.push_config (
  id boolean primary key default true check (id),
  public_key text not null,
  private_jwk jsonb not null
);

-- 알림을 켠 기기 (한 학생이 여러 대일 수 있음)
create table public.push_subscriptions (
  endpoint text primary key check (
    length(endpoint) < 2000 and
    endpoint ~ '^https://(fcm\.googleapis\.com|updates\.push\.services\.mozilla\.com|([a-z0-9-]+\.)+(push\.apple\.com|notify\.windows\.com))/'),
  user_id uuid not null references public.profiles(id) on delete cascade,
  p256dh text not null check (length(p256dh) between 80 and 100),
  auth text not null check (length(auth) between 16 and 40),
  created_at timestamptz not null default now()
);
create index on public.push_subscriptions (user_id);

-- 문자 기록에 앱 알림도 함께 남김. sms: 문자, push: 휴대폰 알림, app: 앱을 열어야 보이는 알림
alter table public.sms_messages
  add column channel text not null default 'sms' check (channel in ('sms','push','app'));

alter table public.push_config enable row level security;
alter table public.push_subscriptions enable row level security;
revoke all on public.push_config, public.push_subscriptions from anon, authenticated;
grant select, insert on public.push_config to service_role;
-- 보건 선생님은 누가 알림을 켰는지만 볼 수 있고, 기기 주소와 키는 볼 수 없어요.
grant select (user_id) on public.push_subscriptions to authenticated;
create policy "push: 보건 조회" on public.push_subscriptions for select using (public.my_role() = 'nurse');

-- 이 기기에서 알림 받기 (같은 기기에 다른 학생이 로그인하면 그 학생 것으로 바뀜)
create or replace function public.save_push_subscription(p_endpoint text, p_p256dh text, p_auth text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception '로그인이 필요해요.'; end if;
  insert into public.push_subscriptions (endpoint, user_id, p256dh, auth)
  values (p_endpoint, auth.uid(), p_p256dh, p_auth)
  on conflict (endpoint) do update set user_id = excluded.user_id, p256dh = excluded.p256dh, auth = excluded.auth;
end $$;

create or replace function public.remove_push_subscription(p_endpoint text) returns void
language sql security definer set search_path = public as $$
  delete from public.push_subscriptions where endpoint = p_endpoint and user_id = auth.uid()
$$;

-- 보건 선생님이 고른 학생 가운데 아직 일기를 안 쓴 학생에게 보낼 알림을 만들고 기록함.
-- 앱 안 알림(notifications)은 여기서 바로 들어가고, 휴대폰 알림은 Edge Function 이 이어서 보내요.
create or replace function public.prepare_missing_push(p_date date, p_text text, p_students uuid[])
returns table (message_id uuid, student_id uuid, body text)
language plpgsql security definer set search_path = public as $$
#variable_conflict use_column
begin
  if public.my_role() is distinct from 'nurse' then raise exception '권한이 없어요.'; end if;
  if length(trim(coalesce(p_text, ''))) = 0 then raise exception '보낼 문구를 적어 주세요.'; end if;
  if length(p_text) > 500 then raise exception '문구는 500자까지 보낼 수 있어요.'; end if;
  return query
  with target as (
    select p.id, trim(replace(replace(p_text, '{날짜}', to_char(p_date, 'FMMM"월" FMDD"일"')), '{이름}', p.name)) as txt,
           exists (select 1 from public.push_subscriptions s where s.user_id = p.id) as has_push
    from public.profiles p
    where p.role = 'student' and p.id = any(p_students)
      and not exists (select 1 from public.daily_logs l where l.student_id = p.id and l.log_date = p_date)
  ), noti as (
    insert into public.notifications (user_id, title, body) select t.id, '보건실 알림', t.txt from target t
  ), msg as (
    insert into public.sms_messages (student_id, log_date, body, sent_by, channel)
    select t.id, p_date, t.txt, auth.uid(), case when t.has_push then 'push' else 'app' end from target t
    returning sms_messages.id, sms_messages.student_id, sms_messages.body
  )
  select m.id, m.student_id, m.body from msg m;
end $$;

-- 아래 두 함수는 Edge Function(service_role)만 쓸 수 있어요.
create or replace function public.push_targets(p_students uuid[])
returns table (user_id uuid, endpoint text, p256dh text, auth text)
language sql stable security definer set search_path = public as $$
  select s.user_id, s.endpoint, s.p256dh, s.auth from public.push_subscriptions s where s.user_id = any(p_students)
$$;

-- 없어진 기기를 지우고, 휴대폰 알림이 하나도 안 나간 학생은 기록을 '앱 안 알림'으로 고침
create or replace function public.finish_push(p_gone text[], p_failed_messages uuid[]) returns void
language sql security definer set search_path = public as $$
  delete from public.push_subscriptions where endpoint = any(p_gone);
  update public.sms_messages set channel = 'app' where id = any(p_failed_messages) and channel = 'push';
$$;

revoke execute on function public.save_push_subscription, public.remove_push_subscription,
  public.prepare_missing_push, public.push_targets, public.finish_push from public, anon, authenticated;
grant execute on function public.save_push_subscription, public.remove_push_subscription,
  public.prepare_missing_push to authenticated;
grant execute on function public.push_targets, public.finish_push to service_role;
