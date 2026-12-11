import { pool } from '../db.js';
import { toConvex, getUserEmailFromRequest } from './convex_emu_core.js';

function asArray(value) {
  if (Array.isArray(value)) return value;
  if (value == null) return [];
  return [];
}

function asStringList(value) {
  return asArray(value).map((v) => String(v)).filter((v) => v.length > 0);
}

function asIndexList(value) {
  return asArray(value)
    .map((v) => parseInt(v, 10))
    .filter((n) => Number.isFinite(n) && n >= 0);
}

function normalizeDayKey(value) {
  const raw = (value || '').toString().trim();
  if (/^\d{4}-\d{2}-\d{2}$/.test(raw)) return raw;
  const d = new Date();
  const y = d.getFullYear();
  const m = String(d.getMonth() + 1).padStart(2, '0');
  const day = String(d.getDate()).padStart(2, '0');
  return `${y}-${m}-${day}`;
}

function mapDayRow(row) {
  if (!row) return null;
  const mapped = toConvex(row);
  return {
    ...mapped,
    dayKey: row.day_key instanceof Date
      ? row.day_key.toISOString().slice(0, 10)
      : String(row.day_key).slice(0, 10),
    dayStarted: !!row.day_started,
    doneSteps: asStringList(row.done_steps),
    contactedKeys: asStringList(row.contacted_keys),
    dayLeads: asArray(row.day_leads),
    niche: row.niche || 'barbearias',
    city: row.city || 'Itapipoca',
    searchResults: asArray(row.search_results),
    selectedIndexes: asIndexList(row.selected_indexes),
  };
}

export async function ensureSitesDaySchema() {
  await pool.query(`
    CREATE TABLE IF NOT EXISTS gt_sites_day (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      day_key DATE NOT NULL,
      user_email VARCHAR(255) NOT NULL,
      day_started BOOLEAN NOT NULL DEFAULT FALSE,
      done_steps JSONB NOT NULL DEFAULT '[]'::jsonb,
      contacted_keys JSONB NOT NULL DEFAULT '[]'::jsonb,
      day_leads JSONB NOT NULL DEFAULT '[]'::jsonb,
      niche VARCHAR(200) NOT NULL DEFAULT 'barbearias',
      city VARCHAR(200) NOT NULL DEFAULT 'Itapipoca',
      search_results JSONB NOT NULL DEFAULT '[]'::jsonb,
      selected_indexes JSONB NOT NULL DEFAULT '[]'::jsonb,
      created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      UNIQUE (day_key, user_email)
    )
  `);
  await pool.query(`
    CREATE INDEX IF NOT EXISTS idx_gt_sites_day_user_day
    ON gt_sites_day(user_email, day_key DESC)
  `);
  await pool.query(`
    CREATE TABLE IF NOT EXISTS gt_sites_abordagem_history (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      user_email VARCHAR(255) NOT NULL,
      empresa VARCHAR(255) NOT NULL DEFAULT '',
      nicho VARCHAR(200) NOT NULL DEFAULT '',
      cidade VARCHAR(200) NOT NULL DEFAULT '',
      objetivo VARCHAR(200) NOT NULL DEFAULT '',
      phone VARCHAR(50) NOT NULL DEFAULT '',
      created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
    )
  `);
  await pool.query(`
    ALTER TABLE gt_sites_abordagem_history
    ADD COLUMN IF NOT EXISTS status VARCHAR(30) NOT NULL DEFAULT 'enviado'
  `);
  await pool.query(`
    ALTER TABLE gt_sites_abordagem_history
    ADD COLUMN IF NOT EXISTS abordagem_date DATE NOT NULL DEFAULT CURRENT_DATE
  `);
  await pool.query(`
    CREATE INDEX IF NOT EXISTS idx_gt_sites_abordagem_history_user
    ON gt_sites_abordagem_history(user_email, created_at DESC)
  `);
}

const ABORDAGEM_STATUSES = ['enviado', 'respondeu', 'sem_resposta', 'convertido', 'recusado'];

function mapAbordagemRow(row) {
  const mapped = toConvex(row);
  return {
    ...mapped,
    createdAt: row.created_at instanceof Date ? row.created_at.toISOString() : row.created_at,
    abordagemDate: row.abordagem_date instanceof Date
      ? row.abordagem_date.toISOString().slice(0, 10)
      : row.abordagem_date,
  };
}

export const sitesQueries = {
  'gt_sites:getDay': async (req, args) => {
    const email = getUserEmailFromRequest(req) || args.userEmail || 'admin';
    const dayKey = normalizeDayKey(args.dayKey);
    const result = await pool.query(
      `SELECT * FROM gt_sites_day
       WHERE user_email = $1 AND day_key = $2::date
       LIMIT 1`,
      [email, dayKey]
    );
    if (result.rows.length === 0) {
      return {
        dayKey,
        dayStarted: false,
        doneSteps: [],
        contactedKeys: [],
        dayLeads: [],
        niche: 'barbearias',
        city: 'Itapipoca',
        searchResults: [],
        selectedIndexes: [],
      };
    }
    return mapDayRow(result.rows[0]);
  },

  'gt_sites:listAbordagemHistory': async (req, args) => {
    const email = getUserEmailFromRequest(req) || args.userEmail || 'admin';
    const limit = Math.min(Math.max(parseInt(args.limit, 10) || 30, 1), 100);
    const result = await pool.query(
      `SELECT * FROM gt_sites_abordagem_history
       WHERE user_email = $1
       ORDER BY created_at DESC
       LIMIT $2`,
      [email, limit]
    );
    return result.rows.map(mapAbordagemRow);
  },

  'gt_sites:listFollowUps': async (req, args) => {
    const email = getUserEmailFromRequest(req) || args.userEmail || 'admin';
    const limit = Math.min(Math.max(parseInt(args.limit, 10) || 50, 1), 200);
    const result = await pool.query(
      `SELECT * FROM gt_sites_abordagem_history
       WHERE user_email = $1
         AND status IN ('enviado', 'sem_resposta')
         AND abordagem_date <= CURRENT_DATE - INTERVAL '2 days'
       ORDER BY abordagem_date ASC
       LIMIT $2`,
      [email, limit]
    );
    return result.rows.map(mapAbordagemRow);
  },

  'gt_sites:abordagemFunnelStats': async (req, args) => {
    const email = getUserEmailFromRequest(req) || args.userEmail || 'admin';
    const result = await pool.query(
      `SELECT status, COUNT(*)::int AS count
       FROM gt_sites_abordagem_history
       WHERE user_email = $1
       GROUP BY status`,
      [email]
    );
    const counts = { enviado: 0, sem_resposta: 0, respondeu: 0, convertido: 0, recusado: 0 };
    let total = 0;
    for (const row of result.rows) {
      const n = Number(row.count) || 0;
      total += n;
      if (Object.prototype.hasOwnProperty.call(counts, row.status)) counts[row.status] = n;
    }
    return {
      total,
      enviado: counts.enviado,
      semResposta: counts.sem_resposta,
      respondeu: counts.respondeu,
      convertido: counts.convertido,
      recusado: counts.recusado,
    };
  },
};

export const sitesMutations = {
  'gt_sites:saveDay': async (req, args) => {
    const email = getUserEmailFromRequest(req) || args.userEmail || 'admin';
    const dayKey = normalizeDayKey(args.dayKey);
    const dayStarted = args.dayStarted === true;
    const doneSteps = asStringList(args.doneSteps);
    const contactedKeys = asStringList(args.contactedKeys);
    const dayLeads = asArray(args.dayLeads);
    const niche = (args.niche || 'barbearias').toString().trim() || 'barbearias';
    const city = (args.city || 'Itapipoca').toString().trim() || 'Itapipoca';
    const searchResults = asArray(args.searchResults);
    const selectedIndexes = asIndexList(args.selectedIndexes);

    const result = await pool.query(
      `INSERT INTO gt_sites_day (
         id, day_key, user_email, day_started, done_steps, contacted_keys,
         day_leads, niche, city, search_results, selected_indexes, created_at, updated_at
       ) VALUES (
         uuid_generate_v4(), $1::date, $2, $3, $4::jsonb, $5::jsonb,
         $6::jsonb, $7, $8, $9::jsonb, $10::jsonb, NOW(), NOW()
       )
       ON CONFLICT (day_key, user_email) DO UPDATE SET
         day_started = EXCLUDED.day_started,
         done_steps = EXCLUDED.done_steps,
         contacted_keys = EXCLUDED.contacted_keys,
         day_leads = EXCLUDED.day_leads,
         niche = EXCLUDED.niche,
         city = EXCLUDED.city,
         search_results = EXCLUDED.search_results,
         selected_indexes = EXCLUDED.selected_indexes,
         updated_at = NOW()
       RETURNING *`,
      [
        dayKey,
        email,
        dayStarted,
        JSON.stringify(doneSteps),
        JSON.stringify(contactedKeys),
        JSON.stringify(dayLeads),
        niche,
        city,
        JSON.stringify(searchResults),
        JSON.stringify(selectedIndexes),
      ]
    );
    return mapDayRow(result.rows[0]);
  },

  'gt_sites:logAbordagem': async (req, args) => {
    const email = getUserEmailFromRequest(req) || args.userEmail || 'admin';
    const empresa = (args.empresa || '').toString().trim();
    const nicho = (args.nicho || '').toString().trim();
    const cidade = (args.cidade || '').toString().trim();
    const objetivo = (args.objetivo || '').toString().trim();
    const phone = (args.phone || '').toString().trim();

    const result = await pool.query(
      `INSERT INTO gt_sites_abordagem_history (
         id, user_email, empresa, nicho, cidade, objetivo, phone, created_at
       ) VALUES (
         uuid_generate_v4(), $1, $2, $3, $4, $5, $6, NOW()
       )
       RETURNING *`,
      [email, empresa, nicho, cidade, objetivo, phone]
    );
    return mapAbordagemRow(result.rows[0]);
  },

  'gt_sites:updateAbordagem': async (req, args) => {
    const email = getUserEmailFromRequest(req) || args.userEmail || 'admin';
    const id = (args.id || '').toString().trim();
    if (!id) throw new Error('id é obrigatório');

    const status = (args.status || '').toString().trim();
    if (!ABORDAGEM_STATUSES.includes(status)) {
      throw new Error(`status inválido. Use um de: ${ABORDAGEM_STATUSES.join(', ')}`);
    }
    const abordagemDate = normalizeDayKey(args.abordagemDate);

    const result = await pool.query(
      `UPDATE gt_sites_abordagem_history
       SET status = $1, abordagem_date = $2::date
       WHERE id = $3 AND user_email = $4
       RETURNING *`,
      [status, abordagemDate, id, email]
    );
    if (result.rows.length === 0) throw new Error('Abordagem não encontrada');
    return mapAbordagemRow(result.rows[0]);
  },
};
