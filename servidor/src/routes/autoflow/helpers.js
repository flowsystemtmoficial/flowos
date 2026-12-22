import { autoPool } from '../../db_auto.js';
import { pool } from '../../db.js';
import { toConvex, getUserEmailFromRequest, getBaseUrl } from '../convex_emu_core.js';
import { autoflowLocalRole } from '../../lib/autoflow_user_link.js';
import { ruleError } from '../../autoflow/rules.js';

export { ruleError };

export const autoRow = (row) => toConvex(row);

export async function resolveAgencyBySlug(slug) {
  if (!slug) return null;
  const res = await autoPool.query('SELECT * FROM auto_agencies WHERE slug = $1 LIMIT 1', [slug.toLowerCase().trim()]);
  return res.rows[0] || null;
}

// Um registro por revenda por dia (Triforce › Empresa › Infraestruturas mostra o uso). Não espera
// nem derruba o request.
const usoRegistrado = new Map();
function registrarUso(agencyId) {
  if (!agencyId) return;
  const dia = new Date().toLocaleDateString('sv-SE', { timeZone: 'America/Sao_Paulo' });
  if (usoRegistrado.get(agencyId) === dia) return;
  usoRegistrado.set(agencyId, dia);
  autoPool.query('INSERT INTO auto_usage_days (agency_id, dia) VALUES ($1, $2) ON CONFLICT DO NOTHING', [agencyId, dia])
    .catch((err) => {
      usoRegistrado.delete(agencyId);
      console.error('[AutoFlow] Erro ao registrar uso:', err.message);
    });
}

// Resolve o usuário AutoFlow autenticado a partir do JWT compartilhado do FlowOS,
// sincronizando com auth_users/user_app_access (mesmo padrão de getFitflowUser).
export async function getAutoflowUser(req) {
  const email = await getUserEmailFromRequest(req);
  if (!email) return null;

  const orgSlugFromHeader = req.headers['x-org-slug'] || null;

  const result = await autoPool.query('SELECT * FROM auto_users WHERE email = $1 LIMIT 1', [email]);
  let user = result.rows[0];

  if (!user) {
    try {
      const authUserRes = await pool.query('SELECT id FROM auth_users WHERE email = $1 LIMIT 1', [email]);
      const authUser = authUserRes.rows[0];
      if (authUser) {
        const accessRes = await pool.query(
          "SELECT role, organization_slug FROM user_app_access WHERE user_id = $1 AND app = 'autoflow' LIMIT 1",
          [authUser.id]
        );
        const access = accessRes.rows[0];
        if (access && access.organization_slug) {
          const agency = await resolveAgencyBySlug(access.organization_slug);
          if (agency) {
            const insertRes = await autoPool.query(
              `INSERT INTO auto_users (token_identifier, name, email, role, agency_id)
               VALUES ($1, $2, $3, $4, $5) RETURNING *`,
              [authUser.id.toString(), email.split('@')[0], email, autoflowLocalRole(access.role), agency.id]
            );
            user = insertRes.rows[0];
          }
        }
      }
    } catch (err) {
      console.error('[AutoFlow] Erro ao sincronizar usuário global:', err.message);
    }
  }

  // Fallback: admin global do FlowOS (admin@flowos.com) sem revenda vinculada ainda —
  // associa automaticamente à primeira revenda para não travar ações administrativas.
  if (email === 'admin@flowos.com' && (!user || !user.agency_id)) {
    const agencyRes = await autoPool.query('SELECT id FROM auto_agencies ORDER BY created_at ASC LIMIT 1');
    const fallbackAgencyId = agencyRes.rows[0]?.id || null;
    if (!user) {
      user = { id: null, name: 'FlowOS Admin', email, agency_id: fallbackAgencyId, role: 'admin' };
    } else if (fallbackAgencyId) {
      user.agency_id = fallbackAgencyId;
    }
  }

  if (!user) return null;

  if (user.agency_id && orgSlugFromHeader && orgSlugFromHeader !== 'autoflow') {
    const agencyRes = await autoPool.query('SELECT slug, status FROM auto_agencies WHERE id = $1 LIMIT 1', [user.agency_id]);
    const agency = agencyRes.rows[0];
    if (!agency || agency.status === 'inactive' || agency.slug !== orgSlugFromHeader) return null;
  }

  if (email !== 'admin@flowos.com') registrarUso(user.agency_id);
  return user;
}

export function requireAgency(user) {
  if (!user || !user.agency_id) throw ruleError('Não autorizado.', 401);
  return user.agency_id;
}

export function requireAdmin(user) {
  const agencyId = requireAgency(user);
  if (user.role !== 'admin') throw ruleError('Apenas administradores da revenda podem executar esta ação.', 403);
  return agencyId;
}

export const agencyOf = async (req) => requireAgency(await getAutoflowUser(req));
export const adminOf = async (req) => requireAdmin(await getAutoflowUser(req));

export async function withTx(work) {
  const client = await autoPool.connect();
  try {
    await client.query('BEGIN');
    const result = await work(client);
    await client.query('COMMIT');
    return result;
  } catch (err) {
    await client.query('ROLLBACK').catch(() => {});
    throw err;
  } finally {
    client.release();
  }
}

// Busca uma linha da revenda; 404 se não existir. `table` é sempre literal do código.
export async function findOwned(db, table, id, agencyId, message, lock = false) {
  const res = await db.query(
    `SELECT * FROM ${table} WHERE id = $1 AND agency_id = $2${lock ? ' FOR UPDATE' : ''}`,
    [id, agencyId]
  );
  if (!res.rows[0]) throw ruleError(message, 404);
  return res.rows[0];
}

// Monta SET apenas com os campos permitidos. columns: { campoDoApp: 'coluna' }.
export function buildSet(args, columns) {
  const sets = [];
  const params = [];
  for (const [field, column] of Object.entries(columns)) {
    if (args[field] === undefined) continue;
    params.push(args[field] === '' ? null : args[field]);
    sets.push(`${column} = $${params.length}`);
  }
  return { sets, params };
}

export function fileUrl(req, storageId) {
  if (!storageId) return null;
  if (/^https?:\/\//.test(storageId)) return storageId;
  return `${getBaseUrl(req)}/uploads/${storageId}`;
}

export function pageArgs(args) {
  const limit = Math.min(Math.max(parseInt(args?.limit, 10) || 20, 1), 100);
  const offset = Math.max(parseInt(args?.offset, 10) || 0, 0);
  return { limit, offset };
}

export const page = (rows, limit) => ({ items: rows.slice(0, limit), hasMore: rows.length > limit });

export async function notifyAdmins(agencyId, { title, message, link }) {
  await autoPool.query(
    `INSERT INTO auto_notifications (user_email, agency_id, title, message, type, link)
     SELECT email, agency_id, $2, $3, 'alert', $4 FROM auto_users WHERE agency_id = $1 AND role = 'admin'`,
    [agencyId, title, message, link || null]
  );
}
