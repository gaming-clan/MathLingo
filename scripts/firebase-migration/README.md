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
   In the same Authentication section, under **URL Configuration → Redirect URLs**,
   add the password-reset deep link:
   ```
   mathlingo://reset-password
   ```
   Without it, Supabase drops the `redirectTo` and the reset email links to the
   Site URL instead, so "Forgot password" can't finish. See
   [Password reset](#password-reset) below.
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

## Password reset

"Forgot password" on the parent sign-in screen calls `resetPasswordForEmail`
with `redirectTo: mathlingo://reset-password`
(`PasswordRecoveryLinkHandler.redirectUrl`). The email link opens the app,
which then:

1. starts Supabase if it isn't running yet. Cloud is only started after
   parental consent, so a link that opens the app cold initialises it only when
   consent on that device is still valid. Otherwise the parent sees "link no
   longer valid";
2. exchanges the link for a recovery session and waits for
   `AuthChangeEvent.passwordRecovery`;
3. opens **Vendos fjalëkalim të ri** (`SetNewPasswordScreen`). That screen
   applies the same rule as sign-up (at least 8 characters including a digit)
   and calls `auth.updateUser(UserAttributes(password: ...))`. The parent stays
   signed in afterwards.

The deep link is registered in `android/app/src/main/AndroidManifest.xml`
(intent filter) and `ios/Runner/Info.plist` (`CFBundleURLTypes`). Flutter's own
deep-link routing is turned off on both, because `app_links` handles the link.

Supabase uses the PKCE flow, so the link only works on the device that asked
for it. Opened anywhere else, or after it expires, the app says the link is no
longer valid and the parent can request a new one. A parent migrated from
Firebase who resets their password simply gets a new Supabase password. The
legacy-hash fallback is no longer needed for them.
