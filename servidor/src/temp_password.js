import { randomInt } from 'node:crypto';

// Sem caracteres ambíguos (0/O, 1/l/I) para o admin ditar a senha por WhatsApp/telefone.
const ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789';

/** Senha temporária aleatória (criptograficamente segura) para reset feito pelo admin. */
export function generateTempPassword(length = 10) {
  let out = '';
  for (let i = 0; i < length; i += 1) out += ALPHABET[randomInt(ALPHABET.length)];
  return out;
}
