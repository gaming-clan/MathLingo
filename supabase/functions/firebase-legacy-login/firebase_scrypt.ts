// Verifikim i hash-eve të fjalëkalimeve Firebase Auth (scrypt i modifikuar).
//
// Algoritmi (github.com/firebase/scrypt):
//   key  = scrypt(password, salt ‖ saltSeparator, N = 2^memCost, r = rounds, p = 1, 32 bytes)
//   hash = AES-256-CTR(key, iv = 0¹⁶).encrypt(signerKey)
// Përdor vetëm `node:crypto`, që punon si në Deno (Edge Functions) ashtu edhe në Node.
import { createCipheriv, scrypt, timingSafeEqual } from "node:crypto";

export interface FirebaseHashConfig {
  signerKey: string; // base64_signer_key
  saltSeparator: string; // base64_salt_separator
  rounds: number;
  memCost: number;
}

export async function verifyFirebasePassword(
  password: string,
  passwordHash: string, // base64, nga eksporti i përdoruesve
  passwordSalt: string, // base64
  cfg: FirebaseHashConfig,
): Promise<boolean> {
  const salt = Buffer.concat([
    Buffer.from(passwordSalt, "base64"),
    Buffer.from(cfg.saltSeparator, "base64"),
  ]);
  const N = 2 ** cfg.memCost;
  const derived: Buffer = await new Promise((resolve, reject) =>
    scrypt(
      Buffer.from(password, "utf8"),
      salt,
      32,
      { N, r: cfg.rounds, p: 1, maxmem: 256 * N * cfg.rounds },
      (err, key) => (err ? reject(err) : resolve(key)),
    )
  );
  const cipher = createCipheriv("aes-256-ctr", derived, Buffer.alloc(16, 0));
  const computed = Buffer.concat([
    cipher.update(Buffer.from(cfg.signerKey, "base64")),
    cipher.final(),
  ]);
  const expected = Buffer.from(passwordHash, "base64");
  return expected.length === computed.length && timingSafeEqual(expected, computed);
}
