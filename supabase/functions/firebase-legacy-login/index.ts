// Edge Function: migrim "lazy" i fjalëkalimeve nga Firebase Auth.
//
// Aplikacioni e thërret VETËM kur `signInWithPassword` kthen
// `invalid_credentials`. Nëse email-i ka një hash të vjetër Firebase dhe
// fjalëkalimi përputhet, fjalëkalimi vendoset në Supabase Auth, hash-i fshihet,
// dhe aplikacioni riprovon hyrjen.
//
// Secrets (supabase secrets set …), nga Firebase Console → Authentication →
// Users → ⋮ → "Password hash parameters":
//   FIREBASE_HASH_SIGNER_KEY, FIREBASE_HASH_SALT_SEPARATOR,
//   FIREBASE_HASH_ROUNDS, FIREBASE_HASH_MEM_COST
// SUPABASE_URL dhe SUPABASE_SERVICE_ROLE_KEY jepen automatikisht.
import { createClient } from "npm:@supabase/supabase-js@2";
import { verifyFirebasePassword } from "./firebase_scrypt.ts";

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  let email: unknown, password: unknown;
  try {
    ({ email, password } = await req.json());
  } catch {
    return json({ error: "bad_request" }, 400);
  }
  if (
    typeof email !== "string" || typeof password !== "string" ||
    email.length > 320 || password.length < 1 || password.length > 1024
  ) {
    return json({ error: "bad_request" }, 400);
  }

  const cfg = {
    signerKey: Deno.env.get("FIREBASE_HASH_SIGNER_KEY") ?? "",
    saltSeparator: Deno.env.get("FIREBASE_HASH_SALT_SEPARATOR") ?? "",
    rounds: Number(Deno.env.get("FIREBASE_HASH_ROUNDS")),
    memCost: Number(Deno.env.get("FIREBASE_HASH_MEM_COST")),
  };
  if (!cfg.signerKey || !cfg.saltSeparator || !cfg.rounds || !cfg.memCost) {
    console.error("firebase-legacy-login: hash params not configured");
    return json({ error: "not_configured" }, 500);
  }

  const admin = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    { auth: { persistSession: false, autoRefreshToken: false } },
  );

  // Numëron tentativën atomikisht dhe kthen hash-in vetëm nëse llogaria nuk
  // është e bllokuar (shih migrimin 20261216000100). Kjo funksion anashkalon
  // rate-limit-in e Supabase Auth, prandaj kufiri vendoset këtu.
  const { data: rows, error } = await admin.rpc("firebase_legacy_begin_attempt", {
    p_email: email,
  });
  if (error) {
    console.error("firebase-legacy-login: lookup failed", error.message);
    return json({ error: "server_error" }, 500);
  }
  const row = Array.isArray(rows) ? rows[0] : undefined;
  // Përgjigje e njëjtë për "s'ka hash", "e bllokuar" dhe "fjalëkalim i gabuar".
  if (!row) return json({ migrated: false });

  const ok = await verifyFirebasePassword(
    password,
    row.password_hash,
    row.password_salt,
    cfg,
  );
  if (!ok) return json({ migrated: false });

  const { error: updErr } = await admin.auth.admin.updateUserById(row.user_id, {
    password,
  });
  if (updErr) {
    console.error("firebase-legacy-login: password update failed", updErr.message);
    return json({ error: "server_error" }, 500);
  }
  await admin.from("firebase_legacy_passwords").delete().eq("user_id", row.user_id);

  return json({ migrated: true });
});
