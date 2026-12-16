# Firebase → Supabase migration runbook

One-time move of MathLingo parents (Firebase Auth) and their synced data
(Firestore) into Supabase project `zmvtpzyyobqpprcqzcox`.

Passwords can't be converted directly. Supabase Auth doesn't accept Firebase's
scrypt hashes. So each password migrates **the first time that parent signs in**:
the app's sign-in falls back to the `firebase-legacy-login` Edge Function, which
checks the password against the old Firebase hash and sets it in Supabase.
Parents keep their password and notice nothing.

## Order

1. **Apply the schema**: `supabase/migrations/*.sql` (both files).
2. **Deploy the Edge Function and its secrets.** Get the values from Firebase
   Console → Authentication → Users → ⋮ → *Password hash parameters*:
   ```sh
   supabase functions deploy firebase-legacy-login --no-verify-jwt
   supabase secrets set FIREBASE_HASH_SIGNER_KEY=... FIREBASE_HASH_SALT_SEPARATOR=... \
     FIREBASE_HASH_ROUNDS=8 FIREBASE_HASH_MEM_COST=14
   ```
3. **Turn off "Confirm email"**: Supabase Dashboard → Authentication → Sign In / Providers → Email.
4. **Run the import.** Do a dry run first. It's safe to re-run: it upserts and
   reuses existing users.
   ```sh
   cd scripts/firebase-migration
   npm install
   # Firebase Console → Project settings → Service accounts → Generate new private key
   export GOOGLE_APPLICATION_CREDENTIALS=/path/outside/repo/firebase-service.json
   export SUPABASE_URL=https://zmvtpzyyobqpprcqzcox.supabase.co
   export SUPABASE_SERVICE_ROLE_KEY=...   # Dashboard → Project Settings → API keys (secret)
   npm run dry-run
   npm run import
   ```
   Keep the service-account JSON and the secret key **outside the repo**. Never
   ship either in the app.
5. **Ship the app update.** Build with:
   ```sh
   flutter build apk --release --dart-define-from-file=supabase.env.json
   ```
   (`supabase.env.json` is git-ignored; copy `supabase.env.example.json`.)
   For CI, set `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` as the Codemagic
   `supabase` group, or as GitHub repository variables.
6. **Freeze Firebase.** Once the update is out, keep the Firebase project
   read-only for a while, then delete it. Do the same with
   `public.firebase_legacy_passwords` once it's empty, or after a cutoff date.
   Parents who never signed in by then can use "Forgot password".

## Notes

- New Supabase users get new UUIDs. The old Firebase UID is kept in
  `auth.users.raw_app_meta_data.firebase_uid` and in `firebase_legacy_passwords`.
- Data written to Firebase between the import and a parent installing the update
  isn't copied. Run the import again just before cutover, or accept that gap.
  Local Hive data on each device stays the source of truth, either way.
