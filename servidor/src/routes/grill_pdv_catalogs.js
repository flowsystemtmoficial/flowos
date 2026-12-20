import { grillPool } from '../db_grill.js';
import { unauthorizedError } from '../grill/auth_error.js';
import { isStoreAdminRole } from '../grill/store_admin.js';
import { toConvex, getGrillUserFromRequest } from './convex_emu_core.js';
import { ensureGrillPdvSchema } from './grill_pdv_schema.js';
import {
  DEFAULT_CANCEL_REASONS, DEFAULT_SALE_STATUSES, DEFAULT_SHIFTS,
  normalizeCancelReason, normalizeSaleStatus, normalizeShift,
} from '../grill/store_catalogs.js';

function requireOrg(grillUser) {
  if (!grillUser?.orgSlug) throw unauthorizedError('Não autenticado ou organização não associada.');
  return grillUser.orgSlug;
}

function requireStoreAdmin(grillUser) {
  if (!isStoreAdminRole(grillUser?.role)) throw new Error('Sem permissão para alterar o cadastro da loja.');
}

/**
 * Gera list/create/update/remove de um cadastro simples da loja.
 * `table` e `cols` são constantes internas (nunca vêm da requisição).
 * - list: qualquer usuário da loja (o caixa precisa dos motivos ao cancelar); semeia os padrões na 1ª consulta.
 * - create/update/remove: só administrador. Remover só desativa (registros antigos guardam o nome).
 * - Linhas `is_default` não podem ser removidas nem renomeadas.
 */
function buildCatalog({ prefix, table, label, defaults, normalize, cols = [] }) {
  const colSql = cols.map(([, col]) => col);
  const valuesOf = (n) => cols.map(([key]) => n[key]);

  const list = async (req) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    await ensureGrillPdvSchema();
    const existing = await grillPool.query(`SELECT 1 FROM ${table} WHERE organization_slug = $1 LIMIT 1`, [orgSlug]);
    if (existing.rowCount === 0) {
      for (const [i, d] of defaults.entries()) {
        const row = typeof d === 'string' ? { name: d } : d;
        const extra = cols.map(([key]) => row[key] ?? null);
        await grillPool.query(
          `INSERT INTO ${table} (organization_slug, name, sort_order, is_default${colSql.map((c) => `, ${c}`).join('')})
           VALUES ($1, $2, $3, $4${cols.map((_, j) => `, $${5 + j}`).join('')})
           ON CONFLICT DO NOTHING`,
          [orgSlug, row.name, i, Boolean(row.protected), ...extra]
        );
      }
    }
    const { rows } = await grillPool.query(
      `SELECT * FROM ${table} WHERE organization_slug = $1 AND active = true ORDER BY sort_order, lower(name)`,
      [orgSlug]
    );
    return rows.map(toConvex);
  };

  const create = async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const n = normalize(args);
    const { rows } = await grillPool.query(
      `INSERT INTO ${table} (organization_slug, name, sort_order${colSql.map((c) => `, ${c}`).join('')})
       VALUES ($1, $2, (SELECT COALESCE(MAX(sort_order), 0) + 1 FROM ${table} WHERE organization_slug = $1)${cols.map((_, j) => `, $${3 + j}`).join('')})
       ON CONFLICT (organization_slug, lower(name)) DO UPDATE
         SET active = true, name = EXCLUDED.name${colSql.map((c) => `, ${c} = EXCLUDED.${c}`).join('')}
       RETURNING id`,
      [orgSlug, n.name, ...valuesOf(n)]
    );
    return rows[0].id;
  };

  const update = async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const id = typeof args?.id === 'string' ? args.id.trim() : '';
    if (!id) throw new Error(`${label} inválido`);
    const n = normalize(args);
    try {
      const res = await grillPool.query(
        `UPDATE ${table} SET name = CASE WHEN is_default THEN name ELSE $3 END${colSql.map((c, j) => `, ${c} = $${4 + j}`).join('')}
         WHERE id::text = $1 AND organization_slug = $2`,
        [id, orgSlug, n.name, ...valuesOf(n)]
      );
      if (res.rowCount === 0) throw new Error(`${label} não encontrado`);
    } catch (err) {
      if (err?.code === '23505') throw new Error(`Já existe ${label.toLowerCase()} com esse nome`);
      throw err;
    }
    return id;
  };

  const remove = async (req, args) => {
    const grillUser = await getGrillUserFromRequest(req);
    const orgSlug = requireOrg(grillUser);
    requireStoreAdmin(grillUser);
    await ensureGrillPdvSchema();
    const id = typeof args?.id === 'string' ? args.id.trim() : '';
    if (!id) throw new Error(`${label} inválido`);
    const res = await grillPool.query(
      `UPDATE ${table} SET active = false WHERE id::text = $1 AND organization_slug = $2 AND is_default = false`,
      [id, orgSlug]
    );
    if (res.rowCount === 0) throw new Error(`${label} não encontrado ou protegido (padrão do sistema)`);
    return id;
  };

  return {
    queries: { [`${prefix}:list`]: list },
    mutations: { [`${prefix}:create`]: create, [`${prefix}:update`]: update, [`${prefix}:remove`]: remove },
  };
}

const catalogs = [
  buildCatalog({
    prefix: 'grill:cancelReasons', table: 'grill_cancel_reasons', label: 'Motivo',
    defaults: DEFAULT_CANCEL_REASONS, normalize: normalizeCancelReason,
  }),
  buildCatalog({
    prefix: 'grill:saleStatuses', table: 'grill_sale_statuses', label: 'Status',
    defaults: DEFAULT_SALE_STATUSES.map((s) => ({ ...s, protected: true })), normalize: normalizeSaleStatus,
    cols: [['color', 'color']],
  }),
  buildCatalog({
    prefix: 'grill:shifts', table: 'grill_shifts', label: 'Turno',
    defaults: DEFAULT_SHIFTS, normalize: normalizeShift,
    cols: [['startTime', 'start_time'], ['endTime', 'end_time']],
  }),
];

export const grillCatalogQueries = Object.assign({}, ...catalogs.map((c) => c.queries));
export const grillCatalogMutations = Object.assign({}, ...catalogs.map((c) => c.mutations));
