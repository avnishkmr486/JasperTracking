-- Jasper Report Tracker: database setup. Run once in Supabase, SQL Editor.

create extension if not exists pgcrypto with schema extensions;

-- One table holds every record, grouped by collection (reports, issues, users, ...).
create table if not exists public.docs (
  collection  text        not null,
  id          text        not null,
  data        jsonb       not null default '{}'::jsonb,
  updated_at  timestamptz not null default now(),
  primary key (collection, id)
);
alter table public.docs enable row level security;
alter table public.docs replica identity full;

-- The signed-in person's login ID is the part of their email before the @.
create or replace function public.auth_login() returns text
language sql stable as $$
  select split_part(coalesce(auth.jwt() ->> 'email', ''), '@', 1)
$$;

-- Access requires a matching, enabled profile in the "users" collection.
create or replace function public.is_member() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.docs d
    where d.collection = 'users' and d.id = public.auth_login()
      and coalesce((d.data ->> 'disabled')::boolean, false) = false)
$$;

create or replace function public.is_lead() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.docs d
    where d.collection = 'users' and d.id = public.auth_login()
      and coalesce((d.data ->> 'disabled')::boolean, false) = false
      and d.data ->> 'role' = 'lead')
$$;

drop policy if exists docs_select on public.docs;
drop policy if exists docs_insert on public.docs;
drop policy if exists docs_update on public.docs;
drop policy if exists docs_delete on public.docs;

-- Members read everything. Members write everything except user profiles, which only a lead can change.
create policy docs_select on public.docs for select to authenticated
  using (public.is_member());
create policy docs_insert on public.docs for insert to authenticated
  with check (public.is_member() and (collection <> 'users' or public.is_lead()));
create policy docs_update on public.docs for update to authenticated
  using (public.is_member() and (collection <> 'users' or public.is_lead()))
  with check (public.is_member() and (collection <> 'users' or public.is_lead()));
create policy docs_delete on public.docs for delete to authenticated
  using (public.is_member() and (collection <> 'users' or public.is_lead()));

-- Merge a patch into an existing document (respects the policies above).
create or replace function public.doc_merge(p_collection text, p_id text, p_patch jsonb)
returns void language plpgsql as $$
begin
  update public.docs set data = data || p_patch, updated_at = now()
   where collection = p_collection and id = p_id;
  if not found then
    raise exception 'document not found' using errcode = 'P0002';
  end if;
end $$;

-- Record the person's own last sign-in.
create or replace function public.touch_login() returns void
language sql security definer set search_path = public as $$
  update public.docs
     set data = data || jsonb_build_object('lastLogin', (extract(epoch from now()) * 1000)::bigint)
   where collection = 'users' and id = public.auth_login()
$$;

-- Lead-only account administration.
create or replace function public.admin_reset_password(p_login text, p_password text)
returns void language plpgsql security definer set search_path = public, extensions, auth as $$
begin
  if not public.is_lead() then raise exception 'not allowed' using errcode = '42501'; end if;
  if length(coalesce(p_password, '')) < 8 then raise exception 'password too short'; end if;
  update auth.users
     set encrypted_password = crypt(p_password, gen_salt('bf')), updated_at = now()
   where split_part(email, '@', 1) = lower(p_login);
end $$;

create or replace function public.admin_set_disabled(p_login text, p_disabled boolean)
returns void language plpgsql security definer set search_path = public, auth as $$
begin
  if not public.is_lead() then raise exception 'not allowed' using errcode = '42501'; end if;
  update auth.users
     set banned_until = case when p_disabled then 'infinity'::timestamptz else null end
   where split_part(email, '@', 1) = lower(p_login);
end $$;

create or replace function public.admin_delete_user(p_login text)
returns void language plpgsql security definer set search_path = public, auth as $$
begin
  if not public.is_lead() then raise exception 'not allowed' using errcode = '42501'; end if;
  delete from auth.users where split_part(email, '@', 1) = lower(p_login);
end $$;

revoke all on function public.doc_merge(text, text, jsonb) from public, anon;
revoke all on function public.touch_login() from public, anon;
revoke all on function public.admin_reset_password(text, text) from public, anon;
revoke all on function public.admin_set_disabled(text, boolean) from public, anon;
revoke all on function public.admin_delete_user(text) from public, anon;
grant execute on function public.doc_merge(text, text, jsonb) to authenticated;
grant execute on function public.touch_login() to authenticated;
grant execute on function public.admin_reset_password(text, text) to authenticated;
grant execute on function public.admin_set_disabled(text, boolean) to authenticated;
grant execute on function public.admin_delete_user(text) to authenticated;

-- Live updates.
do $$ begin
  if not exists (select 1 from pg_publication_tables
                  where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'docs') then
    alter publication supabase_realtime add table public.docs;
  end if;
end $$;

-- File attachments. Files get unguessable names; the bucket is public so links open directly.
insert into storage.buckets (id, name, public) values ('attachments', 'attachments', true)
on conflict (id) do nothing;

drop policy if exists attachments_insert on storage.objects;
drop policy if exists attachments_update on storage.objects;
drop policy if exists attachments_delete on storage.objects;
create policy attachments_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'attachments' and public.is_member());
create policy attachments_update on storage.objects for update to authenticated
  using (bucket_id = 'attachments' and public.is_member());
create policy attachments_delete on storage.objects for delete to authenticated
  using (bucket_id = 'attachments' and public.is_member());
