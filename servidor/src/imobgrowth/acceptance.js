// ImobGrowth — prova do aceite eletrônico, usada pelo termo de adesão e pelos contratos digitais.

import crypto from 'node:crypto';
import { imobError } from './core.js';

export const sha256 = (value) => crypto.createHash('sha256').update(String(value), 'utf8').digest('hex');

export function cleanSignature({ name, document, accepted } = {}) {
  const fullName = String(name ?? '').trim().replace(/\s+/g, ' ').slice(0, 160);
  if (fullName.split(' ').length < 2) throw imobError('Informe o nome completo.');
  const digits = String(document ?? '').replace(/\D/g, '');
  if ((digits.length !== 11 && digits.length !== 14) || /^(\d)\1+$/.test(digits)) {
    throw imobError('Informe um CPF (11 dígitos) ou CNPJ (14 dígitos) válido.');
  }
  if (accepted !== true) throw imobError('Marque que leu e aceita o texto.');
  return { name: fullName, document: digits };
}

/** IP e aparelho de quem confirmou. `req.ip` respeita o `trust proxy` do servidor. */
export const proofOf = (req) => ({
  ip: String(req.ip || '').slice(0, 64) || null,
  userAgent: String(req.headers?.['user-agent'] || '').slice(0, 400) || null,
});

/** 12345678901 → ***.456.789-** (mostrado em página aberta por link). */
export function maskDocument(document) {
  const d = String(document || '');
  if (d.length === 11) return `***.${d.slice(3, 6)}.${d.slice(6, 9)}-**`;
  if (d.length === 14) return `**.${d.slice(2, 5)}.${d.slice(5, 8)}/${d.slice(8, 12)}-**`;
  return null;
}
