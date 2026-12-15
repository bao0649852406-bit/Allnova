-- ALLNOVA: โครงสร้างฐานข้อมูล + กฎสิทธิ์ (RLS)
-- รันครั้งเดียวใน Supabase > SQL Editor บนโปรเจกต์ใหม่
begin;

create extension if not exists pgroonga with schema extensions;

create type public.article_status as enum
  ('draft','pending_review','approved','published','rejected');

-- ผู้ใช้และสิทธิ์ ----------------------------------------------------
create table public.roles (code text primary key);
insert into public.roles values ('admin'),('reviewer'),('contributor'),('member');

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  created_at timestamptz not null default now()
);

create table public.user_roles (
  user_id uuid not null references public.profiles(id) on delete cascade,
  role text not null references public.roles(code),
  primary key (user_id, role)
);

create function public.has_role(variadic wanted text[]) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.user_roles
                 where user_id = auth.uid() and role = any(wanted));
$$;

create function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id) values (new.id) on conflict do nothing;
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- ภาษาและหมวดหมู่ (ชื่อเก็บหลายภาษา เช่น {"th":"ไฟฟ้า","en":"Electrical"}) ----
create table public.languages (
  code text primary key,
  name text not null,
  is_active boolean not null default true
);
insert into public.languages (code, name) values ('th','ไทย'),('en','English');

create table public.fields (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  name jsonb not null check (jsonb_typeof(name) = 'object' and name <> '{}'),
  sort_order int not null default 0
);
create table public.subjects (
  id uuid primary key default gen_random_uuid(),
  field_id uuid not null references public.fields(id) on delete restrict,
  slug text not null,
  name jsonb not null check (jsonb_typeof(name) = 'object' and name <> '{}'),
  sort_order int not null default 0,
  unique (field_id, slug)
);
create table public.topics (
  id uuid primary key default gen_random_uuid(),
  subject_id uuid not null references public.subjects(id) on delete restrict,
  slug text not null,
  name jsonb not null check (jsonb_typeof(name) = 'object' and name <> '{}'),
  sort_order int not null default 0,
  unique (subject_id, slug)
);

-- บทความ ------------------------------------------------------------
create table public.media (
  id uuid primary key default gen_random_uuid(),
  path text not null unique,
  alt text,
  credit text,
  license text,
  created_at timestamptz not null default now()
);

create table public.articles (
  id uuid primary key default gen_random_uuid(),
  topic_id uuid not null references public.topics(id) on delete restrict,
  language text not null references public.languages(code),
  slug text not null,
  translation_group uuid not null default gen_random_uuid(),
  published_version_id uuid,
  is_featured boolean not null default false,
  created_at timestamptz not null default now(),
  unique (language, slug),
  unique (translation_group, language)
);

create table public.article_versions (
  id uuid primary key default gen_random_uuid(),
  article_id uuid not null references public.articles(id) on delete cascade,
  version_no int not null,
  title text not null,
  summary text not null default '',
  body text not null default '',
  examples text not null default '',
  cautions text not null default '',
  cover_media_id uuid references public.media(id) on delete set null,
  status public.article_status not null default 'draft',
  created_by uuid default auth.uid() references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  published_at timestamptz,
  unique (article_id, version_no)
);

alter table public.articles add foreign key (published_version_id)
  references public.article_versions(id) on delete set null;

create table public.sources (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in
    ('textbook','standard','manufacturer','manual','research','journal','website')),
  title text not null,
  author text not null,
  year int,
  edition text,
  url text check (url ~* '^https?://'),
  accessed_on date
);
create table public.citations (
  version_id uuid not null references public.article_versions(id) on delete cascade,
  source_id uuid not null references public.sources(id) on delete restrict,
  ordinal int not null,
  pages text,
  primary key (version_id, source_id),
  unique (version_id, ordinal)
);
create table public.reviews (
  id uuid primary key default gen_random_uuid(),
  version_id uuid not null references public.article_versions(id) on delete cascade,
  reviewer_id uuid references public.profiles(id) on delete set null,
  decision public.article_status not null check (decision in ('approved','rejected')),
  comment text,
  created_at timestamptz not null default now()
);
create table public.article_relations (
  article_id uuid not null references public.articles(id) on delete cascade,
  related_id uuid not null references public.articles(id) on delete cascade,
  primary key (article_id, related_id),
  check (article_id <> related_id)
);

-- ลำดับสถานะ: บังคับที่ฐานข้อมูล ------------------------------------
create function public.guard_version() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    if new.status <> 'draft' then
      raise exception 'new version must start as draft';
    end if;
    return new;
  end if;

  if new.article_id <> old.article_id then
    raise exception 'version cannot move to another article';
  end if;

  -- แก้เนื้อหาได้เฉพาะตอนเป็น draft
  if (new.title, new.summary, new.body, new.examples, new.cautions)
       is distinct from (old.title, old.summary, old.body, old.examples, old.cautions)
     or (new.cover_media_id is distinct from old.cover_media_id and new.cover_media_id is not null) then
    if old.status <> 'draft' or new.status <> 'draft' then
      raise exception 'content can only be edited while draft';
    end if;
  end if;

  if new.status <> old.status then
    if not (
      (old.status = 'draft'          and new.status = 'pending_review') or
      (old.status = 'pending_review' and new.status in ('approved','rejected','draft')) or
      (old.status = 'approved'       and new.status in ('published','draft')) or
      (old.status = 'rejected'       and new.status = 'draft')
    ) then
      raise exception 'status change % -> % is not allowed', old.status, new.status;
    end if;
    if new.status in ('approved','rejected','published')
       and not public.has_role('admin','reviewer') then
      raise exception 'reviewer role required';
    end if;
    if new.status = 'approved' and not exists
       (select 1 from public.citations c where c.version_id = new.id) then
      raise exception 'add at least one source before approval';
    end if;
    if new.status = 'published' then new.published_at := now(); end if;
  end if;

  new.updated_at := now();
  return new;
end $$;
create trigger guard_version before insert or update on public.article_versions
  for each row execute function public.guard_version();

create function public.after_version_status() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.status in ('approved','rejected') then
    insert into public.reviews (version_id, reviewer_id, decision)
    values (new.id, auth.uid(), new.status);
  elsif new.status = 'published' then
    update public.articles set published_version_id = new.id where id = new.article_id;
  end if;
  return null;
end $$;
create trigger after_version_status after update of status on public.article_versions
  for each row when (old.status is distinct from new.status)
  execute function public.after_version_status();

create function public.guard_published_pointer() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.published_version_id is not null and not exists (
    select 1 from public.article_versions v
    where v.id = new.published_version_id
      and v.article_id = new.id and v.status = 'published') then
    raise exception 'only a published version of this article can be shown';
  end if;
  return new;
end $$;
create trigger guard_published_pointer
  before insert or update of published_version_id on public.articles
  for each row execute function public.guard_published_pointer();

-- แก้แหล่งอ้างอิงของฉบับที่ส่งตรวจแล้วไม่ได้
create function public.guard_citation() returns trigger
language plpgsql set search_path = '' as $$
declare s public.article_status; vid uuid;
begin
  if tg_op = 'INSERT' then vid := new.version_id; else vid := old.version_id; end if;
  select status into s from public.article_versions where id = vid;
  if s <> 'draft' then raise exception 'citations can only change while draft'; end if;
  if tg_op = 'UPDATE' and new.version_id <> old.version_id then
    raise exception 'citation cannot move to another version';
  end if;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end $$;
create trigger guard_citation before insert or update or delete on public.citations
  for each row execute function public.guard_citation();

-- สิทธิ์ (GRANT + RLS) ----------------------------------------------
do $$
declare t text;
begin
  foreach t in array array['roles','profiles','user_roles','languages','fields','subjects',
    'topics','media','articles','article_versions','sources','citations','reviews','article_relations']
  loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
    execute format('grant all on public.%I to service_role', t);
    execute format($p$create policy admin_all on public.%I for all to authenticated
      using (public.has_role('admin')) with check (public.has_role('admin'))$p$, t);
  end loop;
end $$;

grant select on public.languages, public.fields, public.subjects, public.topics,
  public.media, public.articles, public.article_versions, public.sources,
  public.citations, public.article_relations to anon;

create policy read_all on public.languages for select using (true);
create policy read_all on public.fields for select using (true);
create policy read_all on public.subjects for select using (true);
create policy read_all on public.topics for select using (true);

create policy read_published on public.articles for select
  using (published_version_id is not null or public.has_role('reviewer'));
create policy read_published on public.article_versions for select
  using (public.has_role('reviewer') or exists
    (select 1 from public.articles a where a.published_version_id = article_versions.id));
create policy reviewer_update on public.article_versions for update to authenticated
  using (public.has_role('reviewer') and status in ('pending_review','approved'))
  with check (public.has_role('reviewer'));
create policy read_visible on public.citations for select
  using (exists (select 1 from public.article_versions v where v.id = version_id));
create policy read_visible on public.sources for select
  using (public.has_role('reviewer') or exists
    (select 1 from public.citations c where c.source_id = sources.id));
create policy read_visible on public.media for select
  using (public.has_role('reviewer') or exists
    (select 1 from public.article_versions v where v.cover_media_id = media.id));
create policy read_visible on public.article_relations for select
  using (exists (select 1 from public.articles a where a.id = article_id)
     and exists (select 1 from public.articles b where b.id = related_id));
create policy reviewer_read on public.reviews for select to authenticated
  using (public.has_role('reviewer'));
create policy own_profile on public.profiles for select to authenticated
  using (id = auth.uid());
create policy own_roles on public.user_roles for select to authenticated
  using (user_id = auth.uid());

-- ที่เก็บรูป ---------------------------------------------------------
insert into storage.buckets (id, name, public) values ('media','media',true)
  on conflict (id) do nothing;
create policy allnova_media_admin on storage.objects for all to authenticated
  using (bucket_id = 'media' and public.has_role('admin'))
  with check (bucket_id = 'media' and public.has_role('admin'));

-- ค้นหา --------------------------------------------------------------
create index article_versions_search on public.article_versions
  using pgroonga ((title || ' ' || summary || ' ' || body));

create function public.search_articles(q text, lang text default null)
returns table (article_id uuid, language text, slug text, title text, summary text)
language sql stable set search_path = public, extensions as $$
  select a.id, a.language, a.slug, v.title, v.summary
  from public.articles a
  join public.article_versions v on v.id = a.published_version_id
  where (lang is null or a.language = lang)
    and (v.title || ' ' || v.summary || ' ' || v.body) &@~ q
  order by v.published_at desc
  limit 50;
$$;

commit;

revoke execute on function public.after_version_status() from public, anon, authenticated;
revoke execute on function public.handle_new_user() from public, anon, authenticated;
