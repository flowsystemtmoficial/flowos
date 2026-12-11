const PBKDF2_ITERATIONS = 210_000;
const SALT_LENGTH = 16;
const HASH_LENGTH = 32;
const LEGACY_PREFIX = "sha256$";

function bytesToHex(bytes: Uint8Array): string {
  return Array.from(bytes)
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function bytesToBase64(bytes: Uint8Array): string {
  let binary = "";
  for (const byte of bytes) {
    binary += String.fromCharCode(byte);
  }
  return btoa(binary);
}

function bytesFromBase64(value: string): Uint8Array {
  const binary = atob(value);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

async function derivePbkdf2(
  password: string,
  salt: Uint8Array,
): Promise<Uint8Array> {
  const encoder = new TextEncoder();
  const keyMaterial = await crypto.subtle.importKey(
    "raw",
    encoder.encode(password),
    "PBKDF2",
    false,
    ["deriveBits"],
  );
  const derived = await crypto.subtle.deriveBits(
    {
      name: "PBKDF2",
      salt: salt as Uint8Array<ArrayBuffer>,
      iterations: PBKDF2_ITERATIONS,
      hash: "SHA-256",
    },
    keyMaterial,
    HASH_LENGTH * 8,
  );
  return new Uint8Array(derived);
}

async function legacySha256Hash(password: string): Promise<string> {
  const encoder = new TextEncoder();
  const data = encoder.encode(password);
  const hashBuffer = await crypto.subtle.digest("SHA-256", data);
  return bytesToHex(new Uint8Array(hashBuffer));
}

export async function hashPassword(password: string): Promise<string> {
  const salt = crypto.getRandomValues(new Uint8Array(SALT_LENGTH));
  const hash = await derivePbkdf2(password, salt);
  return `pbkdf2-sha256$${PBKDF2_ITERATIONS}$${bytesToBase64(salt)}$${bytesToBase64(hash)}`;
}

export async function verifyPassword(
  password: string,
  stored: string,
): Promise<{ valid: boolean; needsRehash: boolean }> {
  if (stored.startsWith("pbkdf2-sha256$")) {
    const parts = stored.split("$");
    if (parts.length !== 4) {
      return { valid: false, needsRehash: false };
    }
    const iterations = Number(parts[1]);
    const salt = bytesFromBase64(parts[2]!);
    const expectedHash = bytesFromBase64(parts[3]!);
    const actualHash = await derivePbkdf2(password, salt);
    if (iterations !== PBKDF2_ITERATIONS) {
      const valid =
        actualHash.length === expectedHash.length &&
        actualHash.every((byte, index) => byte === expectedHash[index]);
      return { valid, needsRehash: valid };
    }
    const valid =
      actualHash.length === expectedHash.length &&
      actualHash.every((byte, index) => byte === expectedHash[index]);
    return { valid, needsRehash: false };
  }

  if (stored.startsWith(LEGACY_PREFIX)) {
    const legacy = `${LEGACY_PREFIX}${await legacySha256Hash(password)}`;
    const valid = legacy === stored;
    return { valid, needsRehash: valid };
  }

  const legacy = await legacySha256Hash(password);
  const valid = stored === legacy;
  return { valid, needsRehash: valid };
}

export function generateSecureToken() {
  return Array.from(crypto.getRandomValues(new Uint8Array(32)))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}
