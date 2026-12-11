import 'dotenv/config'; // garante o .env carregado antes de ler os segredos (imports ESM rodam antes do dotenv.config() do server.js)
import crypto from 'node:crypto';

// Valores públicos/conhecidos nunca são aceitos como segredo de assinatura.
const KNOWN_WEAK = new Set([
  'CHANGE_ME_IN_PRODUCTION',
  'CHANGE_ME_REFRESH_IN_PRODUCTION',
  'triforce',
  'flowos_super_secret_jwt_key_2025',
  'triforce-spotify-state-secret',
]);
const MIN_LENGTH = 32;

/**
 * Lê um segredo de assinatura do ambiente. Se estiver ausente, curto ou for um
 * valor conhecido do repositório, NÃO usa fallback previsível: gera um segredo
 * aleatório só para este processo (tokens deixam de valer a cada reinício) e
 * avisa alto no log. Também grava em process.env para os demais módulos
 * usarem o mesmo valor.
 */
export function resolveSecret(name) {
  const value = process.env[name];
  if (value && value.length >= MIN_LENGTH && !KNOWN_WEAK.has(value)) return value;
  const ephemeral = crypto.randomBytes(48).toString('hex');
  console.error(
    `[SEGURANÇA] ${name} ausente, curto (<${MIN_LENGTH}) ou inseguro. ` +
    'Usando segredo temporário: sessões caem a cada reinício. ' +
    `Defina ${name} no .env com: openssl rand -hex 48`,
  );
  process.env[name] = ephemeral;
  return ephemeral;
}

export const JWT_SECRET = resolveSecret('JWT_SECRET');
export const JWT_REFRESH_SECRET = resolveSecret('JWT_REFRESH_SECRET');
