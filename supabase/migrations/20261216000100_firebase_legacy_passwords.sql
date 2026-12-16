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
  imported_at    timestamptz not null default now()
);

alter table public.firebase_legacy_passwords enable row level security;
revoke all on public.firebase_legacy_passwords from anon, authenticated;
