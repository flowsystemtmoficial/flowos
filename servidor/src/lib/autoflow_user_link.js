// Vínculo de um usuário AutoFlow (auth_users) com a sua revenda (db_autoflow).
// Os pools vêm por parâmetro para permitir teste sem banco.

export class AutoflowLinkError extends Error {
  constructor(message, status = 400) {
    super(message);
    this.status = status;
  }
}

export function isAutoflowRole(role) {
  return role === 'autoflow_admin' || role === 'autoflow_employee';
}

// Papel dentro da revenda (auto_users.role). 'auto_admin' é o nome usado no cadastro público.
export function autoflowLocalRole(role) {
  return role === 'autoflow_admin' || role === 'auto_admin' ? 'admin' : 'employee';
}

async function findAgencyBySlug(autoPool, slug) {
  const res = await autoPool.query('SELECT id, slug, name FROM auto_agencies WHERE slug = $1 LIMIT 1', [slug]);
  return res.rows[0] || null;
}

/**
 * Decide em qual revenda o novo usuário entra. Só valida: nada é gravado aqui.
 * Retorna { id, slug, name }, com id nulo quando a revenda ainda precisa ser criada.
 */
export async function resolveAutoflowAgency({ autoPool, creator, organizationSlug, agencyName }) {
  // Administrador de revenda só cria na própria revenda, seja qual for o slug enviado.
  if (creator.role === 'autoflow_admin') {
    const res = await autoPool.query(
      `SELECT a.id, a.slug, a.name FROM auto_users u
       JOIN auto_agencies a ON a.id = u.agency_id
       WHERE u.email = $1 LIMIT 1`,
      [creator.email]
    );
    if (!res.rows[0]) throw new AutoflowLinkError('Sua conta não está vinculada a uma revenda.', 403);
    return res.rows[0];
  }

  const slug = String(organizationSlug || '').trim().toLowerCase();
  if (!slug) throw new AutoflowLinkError('Selecione a revenda do usuário.');

  const name = String(agencyName || '').trim();
  const existing = await findAgencyBySlug(autoPool, slug);

  if (!name) {
    if (!existing) throw new AutoflowLinkError('Revenda não encontrada.', 404);
    return existing;
  }

  if (existing) throw new AutoflowLinkError('Este endereço de revenda já está em uso.', 409);
  if (!/^[a-z0-9]+(-[a-z0-9]+)*$/.test(slug) || slug === 'autoflow') {
    throw new AutoflowLinkError('Endereço da revenda inválido: use letras sem acento, números e hífen.');
  }
  return { id: null, slug, name };
}

/** Grava o vínculo. Se algo falhar, desfaz o que criou no db_autoflow e repassa o erro. */
export async function linkAutoflowUser({ pool, autoPool, authUser, role, agency }) {
  let createdAgencyId = null;
  try {
    let agencyId = agency.id;
    if (!agencyId) {
      const res = await autoPool.query(
        `INSERT INTO auto_agencies (name, slug, status) VALUES ($1, $2, 'active') RETURNING id`,
        [agency.name, agency.slug]
      );
      agencyId = createdAgencyId = res.rows[0].id;
    }

    await autoPool.query(
      `INSERT INTO auto_users (token_identifier, name, email, role, agency_id)
       VALUES ($1, $2, $3, $4, $5)
       ON CONFLICT (email) DO UPDATE SET token_identifier = EXCLUDED.token_identifier,
         name = EXCLUDED.name, role = EXCLUDED.role, agency_id = EXCLUDED.agency_id`,
      [String(authUser.id), authUser.username, authUser.email, autoflowLocalRole(role), agencyId]
    );

    await pool.query(
      `INSERT INTO user_app_access (user_id, app, role, organization_slug)
       VALUES ($1, 'autoflow', $2, $3)
       ON CONFLICT (user_id, app) DO UPDATE SET role = EXCLUDED.role, organization_slug = EXCLUDED.organization_slug`,
      [authUser.id, role, agency.slug]
    );
  } catch (err) {
    await autoPool.query('DELETE FROM auto_users WHERE email = $1', [authUser.email]).catch(() => {});
    if (createdAgencyId) {
      await autoPool.query('DELETE FROM auto_agencies WHERE id = $1', [createdAgencyId]).catch(() => {});
    }
    throw err;
  }
}
