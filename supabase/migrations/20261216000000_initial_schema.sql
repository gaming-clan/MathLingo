-- MathLingo — skema fillestare Supabase (zëvendëson Firestore).
--
-- Çdo rresht i përket një prindi (`parent_id` = auth.users.id). RLS lejon
-- vetëm pronarin të lexojë/shkruajë. Fshirja e llogarisë (auth.users) fshin
-- automatikisht të gjitha të dhënat me `on delete cascade` (GDPR Neni 17).
--
-- `child_id` është ID-ja që gjeneron aplikacioni lokalisht (Hive), prandaj
-- është `text` dhe unik vetëm brenda një prindi.

-- ─── children (ish users/{uid}/children/{id}/info/profile) ─────────────────
create table public.children (
  parent_id     uuid        not null default auth.uid()
                            references auth.users (id) on delete cascade,
  id            text        not null,
  pseudonym     text        not null,
  avatar_index  integer     not null default 0,
  created_at    timestamptz not null default now(),
  last_sync_at  timestamptz not null default now(),
  primary key (parent_id, id)
);

-- ─── child_progress (ish .../progress/{date}) ──────────────────────────────
create table public.child_progress (
  parent_id           uuid        not null default auth.uid()
                                  references auth.users (id) on delete cascade,
  child_id            text        not null,
  date                date        not null,
  total_points        integer     not null default 0,
  accuracy            double precision not null default 0,
  completed_sessions  integer     not null default 0,
  module_scores       jsonb       not null default '{}'::jsonb,
  last_sync_at        timestamptz not null default now(),
  primary key (parent_id, child_id, date)
);

-- ─── daily_stats (ish .../daily_stats/{yyyy-MM-dd}) ────────────────────────
create table public.daily_stats (
  parent_id       uuid        not null default auth.uid()
                              references auth.users (id) on delete cascade,
  child_id        text        not null,
  date            date        not null,
  total_points    integer     not null default 0,
  sessions_count  integer     not null default 0,
  avg_accuracy    double precision not null default 0,
  modules         jsonb       not null default '{}'::jsonb,
  last_update     timestamptz not null default now(),
  primary key (parent_id, child_id, date)
);

-- Query-i javor: 7 ditët e fundit të një fëmije.
create index daily_stats_child_date_idx
  on public.daily_stats (parent_id, child_id, date desc);

-- ─── Row Level Security ────────────────────────────────────────────────────
alter table public.children       enable row level security;
alter table public.child_progress enable row level security;
alter table public.daily_stats    enable row level security;

revoke all on public.children, public.child_progress, public.daily_stats from anon;
grant select, insert, update, delete
  on public.children, public.child_progress, public.daily_stats to authenticated;

create policy "children: owner only" on public.children
  for all to authenticated
  using (parent_id = (select auth.uid()))
  with check (parent_id = (select auth.uid()));

create policy "child_progress: owner only" on public.child_progress
  for all to authenticated
  using (parent_id = (select auth.uid()))
  with check (parent_id = (select auth.uid()));

create policy "daily_stats: owner only" on public.daily_stats
  for all to authenticated
  using (parent_id = (select auth.uid()))
  with check (parent_id = (select auth.uid()));

-- ─── record_session: agregat ditor atomik ──────────────────────────────────
-- Zëvendëson transaksionin Firestore + FieldValue.increment.
-- `security invoker` → RLS zbatohet; prindi shkruan vetëm rreshtat e vet.
-- Saktësia progresive: avgNew = (avgOld * n + newAcc) / (n + 1)
create or replace function public.record_session(
  p_child_id   text,
  p_date       date,
  p_points     integer,
  p_accuracy   double precision,
  p_module_key text default null
)
returns void
language sql
security invoker
set search_path = ''
as $$
  insert into public.daily_stats as d
    (parent_id, child_id, date, total_points, sessions_count, avg_accuracy, modules, last_update)
  values (
    auth.uid(), p_child_id, p_date, p_points, 1, round(p_accuracy::numeric, 4)::double precision,
    case when p_module_key is null then '{}'::jsonb
         else jsonb_build_object(p_module_key, p_points) end,
    now()
  )
  on conflict (parent_id, child_id, date) do update set
    total_points   = d.total_points + excluded.total_points,
    sessions_count = d.sessions_count + 1,
    avg_accuracy   = round(
      (((d.avg_accuracy * d.sessions_count) + p_accuracy) / (d.sessions_count + 1))::numeric, 4
    )::double precision,
    modules = case
      when p_module_key is null then d.modules
      else d.modules || jsonb_build_object(
        p_module_key, coalesce((d.modules ->> p_module_key)::integer, 0) + p_points)
    end,
    last_update = now();
$$;

revoke execute on function public.record_session(text, date, integer, double precision, text)
  from public, anon;
grant execute on function public.record_session(text, date, integer, double precision, text)
  to authenticated;

-- ─── delete_my_account: GDPR Neni 17 ───────────────────────────────────────
-- Klienti nuk mund të fshijë veten nga auth.users me çelësin publik, prandaj
-- ky funksion është `security definer`. Fshin VETËM përdoruesin e kyçur;
-- `on delete cascade` pastron children / child_progress / daily_stats.
create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'not authenticated';
  end if;
  delete from auth.users where id = auth.uid();
end;
$$;

revoke execute on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
