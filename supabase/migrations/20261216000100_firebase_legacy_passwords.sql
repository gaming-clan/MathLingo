-- Migrim nga Firebase Auth: hash-et e vjetra të fjalëkalimeve.
--
-- Supabase Auth nuk pranon hash-et scrypt të Firebase, prandaj migrimi bëhet
-- "lazy": në hyrjen e parë, Edge Function `firebase-legacy-login` verifikon
-- fjalëkalimin kundrejt hash-it këtu, i vendos fjalëkalimin në Supabase Auth
-- dhe FSHIN rreshtin. Kur tabela të jetë bosh (ose pas afatit të migrimit),
-- mund të hiqet me një migrim të ri.
--
-- E paarritshme nga klienti: RLS aktiv pa asnjë policy + revoke. Vetëm
-- service_role (Edge Function, skripti i importit) e lexon/shkruan.
create table public.firebase_legacy_passwords (
  user_id        uuid        primary key references auth.users (id) on delete cascade,
  email          text        not null unique,   -- lowercase
  password_hash  text        not null,          -- base64
  password_salt  text        not null,          -- base64
  firebase_uid   text        not null unique,
  imported_at    timestamptz not null default now(),
  -- Kufizim tentativash (Edge Function anashkalon rate-limit-in e Supabase Auth)
  failed_attempts integer     not null default 0,
  locked_until    timestamptz
);

alter table public.firebase_legacy_passwords enable row level security;
revoke all on public.firebase_legacy_passwords from anon, authenticated;

-- ─── Kufizim tentativash për verifikuesin publik ───────────────────────────
-- Edge Function thirret pa JWT, pra pa rate-limit-in e Supabase Auth. Çdo
-- tentativë numërohet PARAPRAKISHT dhe atomikisht (update … returning), që
-- edhe kërkesat e njëkohshme të mos e anashkalojnë kufirin. Pas 5 tentativave
-- llogaria bllokohet: 30 s, 1 min, 2 min … deri në 1 orë. Suksesi e fshin
-- rreshtin, kështu numëruesi nuk ka më rëndësi.
--
-- Kthen hash-in vetëm nëse tentativa lejohet; zero rreshta = s'ka hash ose
-- e bllokuar (Edge Function u përgjigjet të dyjave njësoj).
create or replace function public.firebase_legacy_begin_attempt(p_email text)
returns table (user_id uuid, password_hash text, password_salt text)
language sql
set search_path = ''
as $$
  update public.firebase_legacy_passwords f
  set failed_attempts = f.failed_attempts + 1,
      locked_until = case
        when f.failed_attempts + 1 >= 5 then now() + least(
          interval '30 seconds' * power(2, least(f.failed_attempts + 1 - 5, 7)),
          interval '1 hour')
        else f.locked_until
      end
  where f.email = lower(trim(p_email))
    and (f.locked_until is null or f.locked_until <= now())
  returning f.user_id, f.password_hash, f.password_salt;
$$;

revoke execute on function public.firebase_legacy_begin_attempt(text)
  from public, anon, authenticated;
grant execute on function public.firebase_legacy_begin_attempt(text) to service_role;
