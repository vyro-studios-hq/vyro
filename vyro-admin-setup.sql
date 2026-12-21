-- VYRO Studio: free catalogue and administrator-only publishing.
-- Run in the project's Supabase SQL Editor. No service-role key is needed.
begin;

create table if not exists public.vyro_admins (
  user_id uuid primary key references auth.users(id) on delete cascade
);
create table if not exists public.vyro_series (
  slug text primary key check (slug ~ '^[a-z0-9-]{1,100}$'),
  title_en text not null check (char_length(title_en) between 1 and 120),
  title_sr text not null default '' check (char_length(title_sr) <= 120),
  description_en text not null default '' check (char_length(description_en) <= 2000),
  description_sr text not null default '' check (char_length(description_sr) <= 2000),
  created_at timestamptz not null default now()
);
create table if not exists public.vyro_episodes (
  series_slug text not null references public.vyro_series(slug),
  episode_number integer not null check (episode_number between 1 and 4),
  title_en text not null check (char_length(title_en) between 1 and 120),
  title_sr text not null default '' check (char_length(title_sr) <= 120),
  description_en text not null default '' check (char_length(description_en) <= 2000),
  description_sr text not null default '' check (char_length(description_sr) <= 2000),
  video_path text check (video_path is null or video_path ~ '^[a-z0-9-]+/[1-4]/[a-f0-9-]+[.]mp4$'),
  primary key (series_slug, episode_number)
);

alter table public.vyro_admins enable row level security;
alter table public.vyro_series enable row level security;
alter table public.vyro_episodes enable row level security;

revoke all on public.vyro_admins, public.vyro_series, public.vyro_episodes from anon, authenticated;
grant select on public.vyro_admins to authenticated;
grant select on public.vyro_series, public.vyro_episodes to anon, authenticated;
grant insert, update on public.vyro_series, public.vyro_episodes to authenticated;

drop policy if exists vyro_admin_self on public.vyro_admins;
create policy vyro_admin_self on public.vyro_admins for select to authenticated using (user_id = (select auth.uid()));

drop policy if exists vyro_series_read on public.vyro_series;
create policy vyro_series_read on public.vyro_series for select to anon, authenticated using (true);
drop policy if exists vyro_series_insert on public.vyro_series;
create policy vyro_series_insert on public.vyro_series for insert to authenticated
  with check (exists (select 1 from public.vyro_admins where user_id = (select auth.uid())));
drop policy if exists vyro_series_update on public.vyro_series;
create policy vyro_series_update on public.vyro_series for update to authenticated
  using (exists (select 1 from public.vyro_admins where user_id = (select auth.uid())))
  with check (exists (select 1 from public.vyro_admins where user_id = (select auth.uid())));

drop policy if exists vyro_episodes_read on public.vyro_episodes;
create policy vyro_episodes_read on public.vyro_episodes for select to anon, authenticated using (true);
drop policy if exists vyro_episodes_insert on public.vyro_episodes;
create policy vyro_episodes_insert on public.vyro_episodes for insert to authenticated
  with check (exists (select 1 from public.vyro_admins where user_id = (select auth.uid())));
drop policy if exists vyro_episodes_update on public.vyro_episodes;
create policy vyro_episodes_update on public.vyro_episodes for update to authenticated
  using (exists (select 1 from public.vyro_admins where user_id = (select auth.uid())))
  with check (exists (select 1 from public.vyro_admins where user_id = (select auth.uid())));

-- Public playback is intentional for FREE episodes only.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('vyro-free-episodes', 'vyro-free-episodes', true, 52428800, array['video/mp4'])
on conflict (id) do nothing;

drop policy if exists vyro_free_video_insert on storage.objects;
create policy vyro_free_video_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'vyro-free-episodes'
    and name ~ '^[a-z0-9-]+/[1-4]/[a-f0-9-]+[.]mp4$'
    and exists (select 1 from public.vyro_admins where user_id = (select auth.uid())));

insert into public.vyro_series (slug, title_en, title_sr, description_en, description_sr)
values ('forbidden-love', 'Forbidden Love', 'Forbidden Love', 'Every love has a secret.', 'Svaka ljubav ima tajnu.')
on conflict (slug) do nothing;

insert into public.vyro_episodes (series_slug, episode_number, title_en, title_sr, description_en, description_sr)
values
('forbidden-love',1,'The First Lie','Prva laž','A chance meeting changes everything. Two strangers feel an unexpected connection — but one of them is hiding the truth.','Slučajan susret menja sve. Dvoje stranaca osećaju neočekivanu povezanost — ali jedno od njih krije istinu.'),
('forbidden-love',2,'Close Enough','Dovoljno blizu','Some feelings are impossible to hide. Every look brings them closer to a line they promised never to cross.','Neka osećanja ne mogu da se sakriju. Svaki pogled približava ih granici koju su obećali da nikada neće preći.'),
('forbidden-love',3,'The Warning','Upozorenje','A message arrives at the worst possible time, revealing that someone knows more than they should.','Poruka stiže u najgorem mogućem trenutku i otkriva da neko zna više nego što bi smeo.'),
('forbidden-love',4,'No Turning Back','Nema povratka','One decision brings them closer to the edge. After tonight, nothing can return to the way it was.','Jedna odluka približava ih ivici. Posle ove noći ništa više ne može biti kao pre.')
on conflict (series_slug, episode_number) do nothing;
commit;
