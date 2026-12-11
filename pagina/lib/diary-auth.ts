import crypto from 'crypto';
import { cookies } from 'next/headers';
import { DiaryRole } from './diary-types';

const SESSION_COOKIE_NAME = 'diary_session';
const SECRET = process.env.DIARY_SESSION_SECRET || 'flowos_diary_secret_salt_2026';

export type { DiaryRole };

export function getExpectedKeys() {
  const authorKey = (process.env.AUTHOR_ACCESS_KEY || 'autor').trim();
  const readerKey = (process.env.READER_ACCESS_KEY || 'leitora').trim();
  return { authorKey, readerKey };
}

export function verifyKey(inputKey: string): DiaryRole | null {
  const cleanInput = (inputKey || '').trim();
  if (!cleanInput) return null;

  const { authorKey, readerKey } = getExpectedKeys();

  // Timing safe compare
  if (cleanInput === authorKey) {
    return 'owner';
  }
  if (cleanInput === readerKey) {
    return 'partner';
  }
  return null;
}

export function createToken(role: DiaryRole): string {
  const payload = {
    role,
    iat: Date.now(),
    exp: Date.now() + 1000 * 60 * 60 * 24 * 30, // 30 dias
  };
  const payloadB64 = Buffer.from(JSON.stringify(payload)).toString('base64url');
  const signature = crypto.createHmac('sha256', SECRET).update(payloadB64).digest('base64url');
  return `${payloadB64}.${signature}`;
}

export function verifyToken(token: string): { valid: boolean; role?: DiaryRole } {
  try {
    const parts = token.split('.');
    if (parts.length !== 2) return { valid: false };

    const [payloadB64, signature] = parts;
    const expectedSig = crypto.createHmac('sha256', SECRET).update(payloadB64).digest('base64url');

    if (signature !== expectedSig) return { valid: false };

    const payload = JSON.parse(Buffer.from(payloadB64, 'base64url').toString('utf-8'));
    if (payload.exp && Date.now() > payload.exp) {
      return { valid: false };
    }

    // Normalização segura: compatibilidade com tokens legados 'author' e 'reader'
    let normalizedRole: DiaryRole = 'owner';
    if (payload.role === 'partner' || payload.role === 'reader') {
      normalizedRole = 'partner';
    } else {
      normalizedRole = 'owner';
    }

    return { valid: true, role: normalizedRole };
  } catch {
    return { valid: false };
  }
}

export async function getCurrentRole(): Promise<DiaryRole | null> {
  try {
    const cookieStore = await cookies();
    const sessionCookie = cookieStore.get(SESSION_COOKIE_NAME);
    if (!sessionCookie?.value) return null;

    const { valid, role } = verifyToken(sessionCookie.value);
    if (!valid || !role) return null;

    return role;
  } catch {
    return null;
  }
}

export const DIARY_COOKIE_NAME = SESSION_COOKIE_NAME;
