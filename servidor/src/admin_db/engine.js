// Motor do "Banco de dados" do painel de gestão: ver, editar, criar e excluir linhas, só para administrador.
// Tabela e coluna vêm sempre da lista do produto; o que chega do cliente nunca entra no texto do SQL.

export const auditSql = (table) => `
CREATE TABLE IF NOT EXISTS ${table} (
  id BIGSERIAL PRIMARY KEY,
  admin_email VARCHAR(255) NOT NULL,
  action VARCHAR(10) NOT NULL,
  table_name VARCHAR(40) NOT NULL,
  row_id TEXT NOT NULL,
  before JSONB,
  changes JSONB,
  created_at TIMESTAMPTZ DEFAULT NOW()
);
`;

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

function httpError(message, statusCode = 400) {
  const err = new Error(message);
  err.statusCode = statusCode;
  return err;
}

// ── Colunas ─────────────────────────────────────────────────────────────────
// Padrão: editável e aceita na criação. `ro` = só leitura. `createOnly` = só na criação.
export const col = (key, label, type = 'text', extra = {}) => ({ key, label, type, ...extra });
export const ro = (key, label, type = 'text', extra = {}) => col(key, label, type, { ...extra, ro: true });
export const money = (key, label, extra = {}) => col(key, label, 'money', { zero: true, ...extra });
export const intZero = (key, label, extra = {}) => col(key, label, 'int', { zero: true, ...extra });
export const createdAt = () => ro('created_at', 'Criado em', 'datetime');
export const selectWith = (labels) => (key, label, set, extra = {}) =>
  col(key, label, 'select', { ...extra, options: [...set].map((value) => ({ value, label: labels[value] || value })) });

export const isEmpty = (v) => v === null || v === undefined || (typeof v === 'string' && !v.trim());

/** Valor vindo do app → valor para o banco. `null` significa "vazio". */
export function cleanCell(c, raw) {
  if (c.type === 'bool') return raw === true || raw === 'true';
  if (c.type === 'urls') {
    const lines = String(raw ?? '').split('\n').map((l) => l.trim()).filter(Boolean);
    if (lines.some((l) => !/^https?:\/\//i.test(l))) throw httpError(`${c.label}: cada linha precisa começar com http.`);
    if (lines.length > 40) throw httpError(`${c.label}: no máximo 40.`);
    return JSON.stringify(lines);
  }
  if (isEmpty(raw)) {
    if (c.required) throw httpError(`Preencha ${c.label}.`);
    return c.zero ? 0 : null;
  }
  const s = String(raw).trim();
  if (c.clean) return c.clean(s);
  switch (c.type) {
    case 'int':
    case 'number':
    case 'money': {
      // Aceita "1.500,50", "1.500" e "1500.50" (as colunas têm no máximo 2 casas).
      const br = s.includes(',') || /^\d{1,3}(\.\d{3})+$/.test(s);
      const n = Number(br ? s.replace(/\./g, '').replace(',', '.') : s);
      if (!Number.isFinite(n) || n < 0) throw httpError(`Valor inválido em ${c.label}.`);
      if (c.type === 'int' && !Number.isInteger(n)) throw httpError(`${c.label} deve ser um número inteiro.`);
      if ((c.min !== undefined && n < c.min) || (c.maxValue !== undefined && n > c.maxValue)) {
        throw httpError(`${c.label} deve ficar entre ${c.min} e ${c.maxValue}.`);
      }
      return n;
    }
    case 'date':
      if (!/^\d{4}-\d{2}-\d{2}$/.test(s) || Number.isNaN(Date.parse(s))) throw httpError(`Data inválida em ${c.label}.`);
      return s;
    case 'month':
      if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(s)) throw httpError(`${c.label}: use o formato AAAA-MM.`);
      return s;
    case 'select':
      if (!c.options.some((o) => o.value === s)) throw httpError(`Valor inválido em ${c.label}.`);
      return s;
    case 'relation':
      if (!UUID_RE.test(s)) throw httpError(`Valor inválido em ${c.label}.`);
      return s;
    case 'color':
      if (!/^#[0-9a-fA-F]{6}$/.test(s)) throw httpError(`${c.label}: use o formato #RRGGBB.`);
      return s.toUpperCase();
    case 'url':
      if (!/^(https?:\/\/|\/)/i.test(s)) throw httpError(`${c.label} deve começar com http.`);
      return s.slice(0, c.max || 2000);
    default: {
      let out = s.slice(0, c.max || 255);
      if (c.lower) out = out.toLowerCase();
      if (c.upper) out = out.toUpperCase();
      return out;
    }
  }
}

/** Valor do banco → célula. DATE chega como texto (`::text` no SELECT). */
function toCell(c, v) {
  if (v === null || v === undefined) return null;
  if (c.type === 'date') return String(v).slice(0, 10);
  if (v instanceof Date) return v.toISOString();
  if (c.type === 'urls') return Array.isArray(v) ? v.join('\n') : String(v);
  if (c.type === 'json') return JSON.stringify(v, null, 2);
  if (c.type === 'money' || c.type === 'number' || c.type === 'int') return Number(v);
  return v;
}

/** Coluna que identifica a linha (`id`, salvo quando a tabela usa outra, como o slug). */
const idColumn = (def) => def.idColumn || 'id';

const selectList = (def) =>
  [
    idColumn(def) === 'id' ? 't.id' : `t.${idColumn(def)} AS id`,
    ...def.columns.map((c) => (c.type === 'date' ? `t.${c.key}::text AS ${c.key}` : `t.${c.key}`)),
  ].join(', ');

const whereSql = (clauses) => (clauses.length ? `WHERE ${clauses.join(' AND ')}` : '');

/**
 * @param {object} deps
 * @param {Record<string, object>} deps.tables tabelas liberadas, por segmento da URL
 * @param {(def) => {query: Function, connect?: Function}} deps.dbFor banco de cada tabela
 * @param {(req) => Promise<{email: string}>} deps.requireAdmin
 * @param {string} deps.auditTable criada com `auditSql` em todo banco que recebe escrita
 * @param {() => Promise<void>} [deps.ready] garante o schema antes da primeira consulta
 * @param {Record<string, {options: Function, sql: (column: string) => string}>} [deps.relations] colunas `relation`
 * @param {object} [deps.hooks] regras específicas do produto
 */
export function createAdminDatabase({ tables, dbFor, requireAdmin, auditTable, ready, relations = {}, hooks = {} }) {
  async function admit(req) {
    const admin = await requireAdmin(req);
    if (ready) await ready();
    return admin;
  }

  function tableDef(key) {
    if (!Object.hasOwn(tables, key)) throw httpError('Tabela desconhecida.', 404);
    return tables[key];
  }

  function rowId(def, id) {
    const s = String(id ?? '').trim();
    const pattern = def.idType === 'int' ? /^\d{1,9}$/ : def.idType === 'text' ? /^\S{1,255}$/ : UUID_RE;
    if (!pattern.test(s)) throw httpError('Identificador inválido.');
    return s;
  }

  async function transaction(db, fn) {
    if (!db.connect) return fn(db);
    const client = await db.connect();
    try {
      await client.query('BEGIN');
      const result = await fn(client);
      await client.query('COMMIT');
      return result;
    } catch (err) {
      await client.query('ROLLBACK').catch(() => {});
      throw err;
    } finally {
      client.release();
    }
  }

  const audit = (q, admin, action, def, id, before, changes) =>
    q.query(
      `INSERT INTO ${auditTable} (admin_email, action, table_name, row_id, before, changes)
       VALUES ($1, $2, $3, $4, $5, $6)`,
      [admin.email, action, def.table, String(id), before ? JSON.stringify(before) : null, changes ? JSON.stringify(changes) : null],
    );

  async function findRow(q, def, id) {
    const clauses = [`t.${idColumn(def)} = $1`, ...(def.where ? [def.where] : [])];
    const res = await q.query(`SELECT ${selectList(def)} FROM ${def.table} t ${whereSql(clauses)} LIMIT 1`, [id]);
    if (!res.rows[0]) throw httpError('Registro não encontrado.', 404);
    return res.rows[0];
  }

  /** Texto pelo qual uma coluna é buscada e ordenada: relações usam o nome, não o id. */
  const displaySql = (c) => (c.ref && relations[c.ref] ? relations[c.ref].sql(c.key) : `t.${c.key}`);

  async function relationOptions(def) {
    const refs = [...new Set(def.columns.map((c) => c.ref).filter(Boolean))];
    const out = {};
    for (const ref of refs) out[ref] = await relations[ref].options();
    return out;
  }

  async function adminDbTables(req) {
    await admit(req);
    return Promise.all(Object.entries(tables).map(async ([key, def]) => {
      const res = await dbFor(def).query(`SELECT COUNT(*)::int AS n FROM ${def.table} t ${whereSql(def.where ? [def.where] : [])}`);
      return { key, label: def.label, count: res.rows[0]?.n ?? 0 };
    }));
  }

  async function adminDbRows(req, args = {}) {
    await admit(req);
    const def = tableDef(args.table);
    const db = dbFor(def);
    const clauses = def.where ? [def.where] : [];
    const params = [];
    const search = String(args.search ?? '').trim();
    if (search) {
      params.push(`%${search}%`);
      const fields = def.columns.filter((c) => c.type !== 'json').map((c) => `${displaySql(c)}::text`);
      clauses.push(`CONCAT_WS(' ', ${fields.join(', ')}) ILIKE $${params.length}`);
    }
    const sortColumn = def.columns.find((c) => c.key === args.sort);
    const order = sortColumn
      ? `${displaySql(sortColumn)} ${args.desc === true ? 'DESC' : 'ASC'} NULLS LAST, t.${idColumn(def)}`
      : def.order;
    const pageSize = Math.min(Math.max(Math.round(Number(args.pageSize) || 50), 1), 200);
    const page = Math.max(Math.round(Number(args.page) || 0), 0);
    const where = whereSql(clauses);

    const total = await db.query(`SELECT COUNT(*)::int AS n FROM ${def.table} t ${where}`, params);
    const res = await db.query(
      `SELECT ${selectList(def)} FROM ${def.table} t ${where} ORDER BY ${order} LIMIT ${pageSize} OFFSET ${page * pageSize}`,
      params,
    );
    const refs = await relationOptions(def);

    return {
      key: args.table,
      label: def.label,
      note: def.note || null,
      createMode: def.createMode || (def.canCreate ? 'row' : null),
      canDelete: Boolean(def.canDelete),
      total: total.rows[0]?.n ?? 0,
      page,
      pageSize,
      columns: def.columns.map((c) => ({
        key: c.key,
        label: c.label,
        type: c.type,
        editable: !c.ro && !c.createOnly,
        creatable: !c.ro,
        required: Boolean(c.required),
        options: c.ref ? refs[c.ref] || [] : c.options || [],
      })),
      // Células em lista, na ordem das colunas: o app não depende de nomes de chave.
      rows: res.rows.map((r) => ({
        id: String(r.id),
        title: String(r[def.title] ?? '') || def.label,
        locked: Boolean(def.lockedWhen?.(r)),
        cells: def.columns.map((c) => toCell(c, r[c.key])),
      })),
    };
  }

  /** Só as chaves conhecidas e permitidas; qualquer outra derruba o pedido. */
  function cleanValues(def, values, creating) {
    if (!values || typeof values !== 'object' || Array.isArray(values)) throw httpError('Nada para salvar.');
    const out = {};
    for (const [key, raw] of Object.entries(values)) {
      const c = def.columns.find((x) => x.key === key);
      if (!c || c.ro || (c.createOnly && !creating)) throw httpError(`O campo "${key}" não pode ser alterado.`);
      out[key] = cleanCell(c, raw);
    }
    return out;
  }

  async function createRow(q, admin, def, values) {
    const fields = cleanValues(def, values, true);
    for (const c of def.columns) {
      if (c.required && c.type !== 'select' && (fields[c.key] === undefined || fields[c.key] === null)) {
        throw httpError(`Preencha ${c.label}.`);
      }
    }
    // Vazios ficam de fora para valer o padrão do banco.
    for (const [k, v] of Object.entries(fields)) if (v === null) delete fields[k];
    Object.assign(fields, def.fixed);
    await hooks.prepareCreate?.(q, admin, def, fields);

    const cols = Object.keys(fields);
    const res = await q.query(
      `INSERT INTO ${def.table} (${cols.join(', ')}) VALUES (${cols.map((_, i) => `$${i + 1}`).join(', ')}) RETURNING ${idColumn(def)} AS id`,
      cols.map((k) => fields[k]),
    );
    const id = String(res.rows[0].id);
    await audit(q, admin, 'create', def, id, null, fields);
    return { id };
  }

  async function updateRow(q, admin, def, id, values) {
    const fields = cleanValues(def, values, false);
    if (!Object.keys(fields).length) throw httpError('Nada para atualizar.');
    const before = await findRow(q, def, id);
    if (def.lockedWhen?.(before)) throw httpError(def.lockedMessage || 'Este registro não pode ser alterado.', 409);
    await hooks.prepareUpdate?.(q, def, fields, before);

    const cols = Object.keys(fields);
    const set = cols.map((c, i) => `${c} = $${i + 2}`).join(', ');
    // `def.where` se repete na escrita: uma linha de outro produto não é alcançada nem por engano.
    const scope = def.where ? ` AND ${def.where.replace(/\bt\./g, `${def.table}.`)}` : '';
    const res = await q.query(
      `UPDATE ${def.table} SET ${set}${def.touch ? ', updated_at = NOW()' : ''} WHERE ${idColumn(def)} = $1${def.updateGuard || ''}${scope} RETURNING ${idColumn(def)} AS id`,
      [id, ...cols.map((k) => fields[k])],
    );
    if (!res.rows[0]) throw httpError('O registro mudou enquanto você editava. Atualize a tela.', 409);
    await audit(q, admin, 'update', def, id, before, fields);
    return { id };
  }

  async function adminDbSave(req, args = {}) {
    const admin = await admit(req);
    const def = tableDef(args.table);
    const creating = isEmpty(args.id);
    if (creating && !def.canCreate) {
      throw httpError(def.createMode === 'tenant' ? 'Crie o cliente pelo cadastro de cliente.' : 'Esta tabela não aceita novos registros.', 403);
    }
    if (!def.columns.some((c) => !c.ro)) throw httpError('Esta tabela é somente leitura.', 403);
    try {
      return await transaction(dbFor(def), (q) =>
        creating ? createRow(q, admin, def, args.values) : updateRow(q, admin, def, rowId(def, args.id), args.values));
    } catch (err) {
      if (err?.code === '23505') throw httpError(hooks.uniqueMessage?.(err) || 'Já existe um registro com esses dados.', 409);
      if (err?.code === '23503') throw httpError(hooks.missingRefMessage || 'O registro relacionado não existe mais.', 409);
      throw err;
    }
  }

  /** O que some junto com a linha, o que impede a exclusão e o que precisa ser digitado para confirmar. */
  async function deletePlan(q, def, id) {
    if (!def.canDelete) throw httpError('Esta tabela não permite excluir.', 403);
    const row = await findRow(q, def, id);
    const plan = { row, title: String(row[def.title] ?? ''), blocked: null, warning: null, requireText: null, cascade: [], children: {} };
    if (def.lockedWhen?.(row)) plan.blocked = def.lockedDeleteMessage || 'Este registro não pode ser excluído.';
    await hooks.deletePlan?.(q, def, id, plan);
    return plan;
  }

  async function adminDbDeletePreview(req, args = {}) {
    await admit(req);
    const def = tableDef(args.table);
    const { title, blocked, warning, requireText, cascade } = await deletePlan(dbFor(def), def, rowId(def, args.id));
    return { title, blocked, warning, requireText, cascade };
  }

  async function adminDbDelete(req, args = {}) {
    const admin = await admit(req);
    const def = tableDef(args.table);
    const id = rowId(def, args.id);
    return transaction(dbFor(def), async (q) => {
      const plan = await deletePlan(q, def, id);
      if (plan.blocked) throw httpError(plan.blocked, 409);
      if (plan.requireText && String(args.confirm ?? '').trim() !== plan.requireText.trim()) {
        throw httpError(`Digite "${plan.requireText}" para confirmar.`);
      }
      await audit(q, admin, 'delete', def, id, { row: plan.row, ...plan.children }, null);

      const scope = def.where ? ` AND ${def.where.replace(/\bt\./g, `${def.table}.`)}` : '';
      const res = await q.query(
        `DELETE FROM ${def.table} WHERE ${idColumn(def)} = $1${def.deleteGuard || ''}${scope} RETURNING ${idColumn(def)} AS id`,
        [id],
      );
      if (!res.rows[0]) throw httpError('O registro mudou enquanto você excluía. Atualize a tela.', 409);
      await hooks.afterDelete?.(q, def, plan);
      return { ok: true };
    });
  }

  return { adminDbTables, adminDbRows, adminDbDeletePreview, adminDbSave, adminDbDelete };
}
