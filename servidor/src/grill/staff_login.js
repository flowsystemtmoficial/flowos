// Cards de garçom na tela de login do app: a lista é pública (só nome e foto, nunca e-mail).
import { pool } from '../db.js';
import { grillPool } from '../db_grill.js';

// Mesmo e-mail derivado do nome que grill:getEmployees usa nas contas sem login_email.
function usernameFromName(fullName) {
  const parts = (fullName || '').trim().toLowerCase().split(/\s+/).filter(Boolean);
  if (parts.length === 0) return '';
  const normalize = (value) =>
    value.normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/[^a-z0-9]/g, '');
  let base = normalize(parts[0]);
  if (parts.length > 1) base += `.${normalize(parts[parts.length - 1])}`;
  return base;
}

/** Funcionários ativos com conta de garçom da própria casa. O e-mail fica só no servidor. */
export async function listGrillWaiters(orgSlug) {
  const org = String(orgSlug || '').trim().toLowerCase();
  if (!org) return [];
  const employees = await grillPool.query(
    `SELECT id, nome, login_email, avatar_url FROM grill_employees
      WHERE LOWER(organization_slug) = $1 AND ativo = true ORDER BY nome ASC`,
    [org]
  );
  // Homônimo sem login não herda, pelo nome, o e-mail vinculado a outro funcionário.
  const linked = new Set(employees.rows.map((r) => String(r.login_email || '').toLowerCase()).filter(Boolean));
  const waiters = employees.rows.map((row) => {
    const guess = usernameFromName(row.nome);
    const derived = guess ? `${guess}@${org}.com` : '';
    const email = String(row.login_email || (linked.has(derived) ? '' : derived)).toLowerCase();
    return { id: String(row.id), nome: row.nome, avatarUrl: row.avatar_url || null, email };
  });
  const accounts = await pool.query(
    `SELECT LOWER(email) AS email FROM auth_users
      WHERE LOWER(email) = ANY($1) AND role = 'grill_garcom' AND active = true
        AND LOWER(organization_slug) = $2`,
    [waiters.map((w) => w.email), org]
  );
  const valid = new Set(accounts.rows.map((r) => r.email));
  return waiters.filter((w) => valid.has(w.email));
}
