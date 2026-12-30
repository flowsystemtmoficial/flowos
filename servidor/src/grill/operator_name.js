import { pool } from '../db.js';

/** Nome de quem opera o caixa, gravado junto do turno. Sem cadastro, a parte antes do @. */
export async function operatorName(email) {
  if (!email) return null;
  try {
    const { rows } = await pool.query('SELECT username FROM auth_users WHERE email = $1 LIMIT 1', [email]);
    const username = String(rows[0]?.username ?? '').trim();
    if (username && !username.includes('@')) return username;
  } catch (e) {
    console.error('[Grill] Nome do operador indisponível:', e.message);
  }
  return String(email).split('@')[0];
}
