#!/usr/bin/env node
// Import një-herësh: Firebase Auth + Firestore → Supabase.
//
//   node import.mjs --dry-run     # vetëm numëron, nuk shkruan asgjë
//   node import.mjs               # importon
//
// Env (shih README.md):
//   GOOGLE_APPLICATION_CREDENTIALS  rruga te çelësi i service account Firebase
//   SUPABASE_URL                    https://<ref>.supabase.co
//   SUPABASE_SERVICE_ROLE_KEY       çelësi sekret (sb_secret_… ose service_role)
//
// Idempotent: përdoruesit ekzistues (sipas email-it) ripërdoren; të dhënat
// shkruhen me upsert. Mund të riprovohet pa dublikime.
import { initializeApp, applicationDefault } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { getFirestore, Timestamp } from "firebase-admin/firestore";
import { createClient } from "@supabase/supabase-js";

const DRY = process.argv.includes("--dry-run");
const { SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY } = process.env;
if (!SUPABASE_URL || !SUPABASE_SERVICE_ROLE_KEY || !process.env.GOOGLE_APPLICATION_CREDENTIALS) {
  console.error("Mungojnë GOOGLE_APPLICATION_CREDENTIALS / SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY.");
  process.exit(1);
}

initializeApp({ credential: applicationDefault() });
const fbAuth = getAuth();
const db = getFirestore();
const sb = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, {
  auth: { persistSession: false, autoRefreshToken: false },
});

const iso = (v) => (v instanceof Timestamp ? v.toDate().toISOString() : v ?? undefined);
const mask = (s) => `${String(s).slice(0, 6)}…`;
const stats = { users: 0, created: 0, reused: 0, hashes: 0, noHash: 0, children: 0, progress: 0, daily: 0 };

// ─── Përdoruesit ekzistues në Supabase (email → id) ────────────────────────
async function existingSupabaseUsers() {
  const map = new Map();
  for (let page = 1; ; page++) {
    const { data, error } = await sb.auth.admin.listUsers({ page, perPage: 1000 });
    if (error) throw error;
    for (const u of data.users) if (u.email) map.set(u.email.toLowerCase(), u.id);
    if (data.users.length < 1000) return map;
  }
}

async function* firebaseUsers() {
  let token;
  do {
    const res = await fbAuth.listUsers(1000, token);
    yield* res.users;
    token = res.pageToken;
  } while (token);
}

async function upsert(table, rows, onConflict) {
  if (!rows.length || DRY) return;
  const { error } = await sb.from(table).upsert(rows, { onConflict });
  if (error) throw new Error(`${table}: ${error.message}`);
}

// ─── Të dhënat Firestore të një prindi ─────────────────────────────────────
async function importData(fbUid, parentId) {
  // listDocuments() përfshin edhe dokumentet "phantom" (pa fusha, vetëm me
  // nënkoleksione) — kështu i shkruan aplikacioni fëmijët.
  const childRefs = await db.collection(`users/${fbUid}/children`).listDocuments();
  for (const childRef of childRefs) {
    const childId = childRef.id;

    const info = (await childRef.collection("info").doc("profile").get()).data();
    if (info) {
      await upsert("children", [{
        parent_id: parentId,
        id: childId,
        pseudonym: info.pseudonym ?? "",
        avatar_index: info.avatarIndex ?? 0,
        last_sync_at: iso(info.lastSyncAt),
      }], "parent_id,id");
      stats.children++;
    }

    const progress = (await childRef.collection("progress").get()).docs.map((d) => {
      const p = d.data();
      return {
        parent_id: parentId,
        child_id: childId,
        date: d.id,
        total_points: p.totalPoints ?? 0,
        accuracy: p.accuracy ?? 0,
        completed_sessions: p.completedSessions ?? 0,
        module_scores: p.moduleScores ?? {},
        last_sync_at: iso(p.lastSyncAt),
      };
    });
    await upsert("child_progress", progress, "parent_id,child_id,date");
    stats.progress += progress.length;

    const daily = (await childRef.collection("daily_stats").get()).docs.map((d) => {
      const s = d.data();
      return {
        parent_id: parentId,
        child_id: childId,
        date: s.date ?? d.id,
        total_points: s.totalPoints ?? 0,
        sessions_count: s.sessionsCount ?? 0,
        avg_accuracy: s.avgAccuracy ?? 0,
        modules: s.modules ?? {},
        last_update: iso(s.lastUpdate),
      };
    });
    await upsert("daily_stats", daily, "parent_id,child_id,date");
    stats.daily += daily.length;
  }
}

// ─── Main ──────────────────────────────────────────────────────────────────
const existing = await existingSupabaseUsers();

for await (const u of firebaseUsers()) {
  stats.users++;
  if (!u.email) {
    console.warn(`Kapërcehet ${mask(u.uid)}: pa email.`);
    continue;
  }
  const email = u.email.toLowerCase();

  let parentId = existing.get(email);
  if (parentId) {
    stats.reused++;
  } else if (DRY) {
    parentId = "00000000-0000-0000-0000-000000000000";
    stats.created++;
  } else {
    const { data, error } = await sb.auth.admin.createUser({
      email,
      email_confirm: true, // email-i ishte tashmë në përdorim në Firebase
      app_metadata: { firebase_uid: u.uid },
      ban_duration: u.disabled ? "876000h" : undefined,
    });
    if (error) throw new Error(`createUser ${mask(email)}: ${error.message}`);
    parentId = data.user.id;
    existing.set(email, parentId);
    stats.created++;
  }

  if (u.passwordHash && u.passwordSalt) {
    if (!DRY) {
      const { error } = await sb.from("firebase_legacy_passwords").upsert({
        user_id: parentId,
        email,
        password_hash: u.passwordHash,
        password_salt: u.passwordSalt,
        firebase_uid: u.uid,
      }, { onConflict: "user_id" });
      if (error) throw new Error(`hash ${mask(email)}: ${error.message}`);
    }
    stats.hashes++;
  } else {
    stats.noHash++;
  }

  await importData(u.uid, parentId);
}

console.log(DRY ? "DRY RUN — asgjë nuk u shkrua." : "Importi përfundoi.");
console.table(stats);
if (stats.noHash) {
  console.warn(
    `${stats.noHash} përdorues pa hash fjalëkalimi: service account-i ka nevojë për ` +
      `lejen firebaseauth.configs.getHashConfig, ose këta prindër duhet të përdorin "Harrova fjalëkalimin".`,
  );
}
