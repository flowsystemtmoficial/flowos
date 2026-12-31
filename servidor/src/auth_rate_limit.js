// Limite das rotas /auth. Os apps web chegam pela Vercel, então muitos usuários
// dividem o mesmo IP: o limite apertado conta por IP + conta, e um teto maior por IP
// segura quem tenta várias contas. Nenhum cabeçalho enviado pelo cliente é confiado.
import crypto from 'node:crypto';
import express from 'express';
import jwt from 'jsonwebtoken';
import { rateLimit, ipKeyGenerator } from 'express-rate-limit';

const WINDOW_MS = 15 * 60 * 1000;
const message = { error: 'Muitas tentativas. Aguarde alguns minutos e tente de novo.' };

function signedUser(req, secret) {
  const header = req.headers.authorization;
  if (typeof header !== 'string' || !header.startsWith('Bearer ')) return null;
  try {
    return jwt.verify(header.substring(7), secret)?.sub || null;
  } catch {
    return null;
  }
}

export function authIdentity(req, secret) {
  const user = signedUser(req, secret);
  if (user) return `u:${user}`;
  const { login, email, refreshToken, staffId } = req.body || {};
  const account = login || email || staffId;
  if (typeof account === 'string' && account.trim()) return `a:${account.trim().toLowerCase()}`;
  if (typeof refreshToken === 'string' && refreshToken) {
    return `r:${crypto.createHash('sha256').update(refreshToken).digest('hex')}`;
  }
  return '';
}

export function authRateLimit({ secret, perAccount = 60, perIp = 600 }) {
  const options = { windowMs: WINDOW_MS, standardHeaders: 'draft-8', legacyHeaders: false, message };
  return [
    // O corpo precisa ser lido antes, para saber de qual conta é a tentativa.
    express.json({ limit: '100kb' }),
    // Teto por IP para pedidos sem sessão válida.
    rateLimit({
      ...options,
      limit: perIp,
      identifier: 'auth-ip',
      skip: req => signedUser(req, secret) !== null,
      keyGenerator: req => ipKeyGenerator(req.ip),
    }),
    rateLimit({
      ...options,
      limit: perAccount,
      identifier: 'auth-conta',
      keyGenerator: req => `${ipKeyGenerator(req.ip)}|${authIdentity(req, secret)}`,
    }),
  ];
}
