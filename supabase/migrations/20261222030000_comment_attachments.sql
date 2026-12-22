-- =====================================================================
-- 코멘트에 이모티콘, 사진, 동영상, 사이트 링크 첨부
-- Supabase 대시보드 > SQL Editor 에 전체를 붙여넣고 Run 하세요.
-- (여러 번 실행해도 괜찮아요.)
-- =====================================================================

-- 첨부 목록. 넣은 순서대로 보여요.
-- [{"type":"emote","value":"emote_clap"},
--  {"type":"photo","value":"<comment-media 경로>"},
--  {"type":"video","value":"<comment-media 경로>"},
--  {"type":"link","value":"https://..."}]
alter table public.comments
  add column if not exists attachments jsonb not null default '[]'::jsonb;

-- 글이 없으면 첨부가 하나는 있어야 해요.
alter table public.comments drop constraint if exists comments_attachments_check;
alter table public.comments add constraint comments_attachments_check check (
  case when jsonb_typeof(attachments) = 'array'
    then jsonb_array_length(attachments) <= 20
         and (btrim(body) <> '' or jsonb_array_length(attachments) > 0)
    else false
  end
);

-- ---------------------------------------------------------------------
-- 코멘트 사진·동영상 저장소 (비공개, 파일 하나에 50MB까지)
-- 경로: <학생 id>/<일지 id>/<파일>
-- ---------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('comment-media', 'comment-media', false, 52428800, array[
  'image/jpeg','image/png','image/webp','image/heic','image/gif',
  'video/mp4','video/quicktime','video/webm','video/3gpp'])
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

-- 보건 선생님은 올리고 지울 수 있고, 학생은 자기에게 온 것만 볼 수 있어요.
drop policy if exists "comment-media: 보건 전체" on storage.objects;
create policy "comment-media: 보건 전체" on storage.objects for all to authenticated
  using (bucket_id = 'comment-media' and public.my_role() = 'nurse')
  with check (bucket_id = 'comment-media' and public.my_role() = 'nurse');
drop policy if exists "comment-media: 학생 조회" on storage.objects;
create policy "comment-media: 학생 조회" on storage.objects for select to authenticated
  using (bucket_id = 'comment-media' and (storage.foldername(name))[1] = auth.uid()::text);
