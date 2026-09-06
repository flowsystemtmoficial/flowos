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
};
