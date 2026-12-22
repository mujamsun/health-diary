-- =====================================================================
-- 미작성 학생 문자 알림: 학생 전화번호, 문자 기록
-- Supabase 대시보드 > SQL Editor 에 전체를 붙여넣고 Run 하세요. (한 번만)
-- 코멘트와는 별개예요. 전화번호와 문자 기록은 보건 선생님만 볼 수 있어요.
-- =====================================================================

-- 전화번호는 profiles 에 두면 체육·영양 선생님도 볼 수 있어서 따로 둬요.
create table public.student_contacts (
  student_id uuid primary key references public.profiles(id) on delete cascade,
  phone text not null check (phone ~ '^01[0-9]{8,9}$'),  -- 숫자만 (01012345678)
  updated_at timestamptz not null default now()
);
create trigger student_contacts_touch before update on public.student_contacts
  for each row execute function public.touch_updated_at();

-- 선생님이 '보냈어요'로 표시한 문자 기록
create table public.sms_messages (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.profiles(id) on delete cascade,
  log_date date not null,           -- 어느 날짜의 일기를 안 써서 보냈는지
  body text not null,
  sent_by uuid default auth.uid() references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);
create index on public.sms_messages (log_date);
create index on public.sms_messages (student_id, created_at desc);

alter table public.student_contacts enable row level security;
alter table public.sms_messages enable row level security;

-- 새 테이블은 앱에서 쓰려면 권한을 직접 줘야 할 수 있어요. (실제 접근은 아래 정책이 막아요)
revoke all on public.student_contacts, public.sms_messages from anon;
grant select, insert, update, delete on public.student_contacts to authenticated;
grant select, insert, delete on public.sms_messages to authenticated;

create policy "contacts: 보건 전체" on public.student_contacts for all
  using (public.my_role() = 'nurse') with check (public.my_role() = 'nurse');

create policy "sms: 보건 조회" on public.sms_messages for select using (public.my_role() = 'nurse');
create policy "sms: 보건 기록" on public.sms_messages for insert
  with check (public.my_role() = 'nurse' and sent_by = auth.uid());
create policy "sms: 보건 삭제" on public.sms_messages for delete using (public.my_role() = 'nurse');
