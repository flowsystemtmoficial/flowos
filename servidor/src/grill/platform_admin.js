import { GRILL_PLAN_ENUM, GRILL_PLAN_AMOUNT, grillPlanKeyFromEnum } from '../grill_plans.js';
import { currentGrillPrices } from './plan_prices.js';
import { buildGrillOperation } from '../mentor/grill-operation.js';

// Gerenciar restaurante (Growth Restaurante › Triforce › Clientes): leitura e edição de um cliente GrillFlow
// pelo admin da plataforma. Equivalente ao `imob:adminGetTenant` / `imob:adminUpdateTenant` do ImobGrowth.
//
// Onde cada dado mora:
// - organizations (banco GrillFlow): nome, marca, contato, status (suspensão) e ajustes de cobrança.
// - auth_users do dono (banco global): plano (`grill_os_plan`) e validade do acesso (`grill_os_paid_until`).

export const GRILL_ORG_STATUSES = new Set(['active', 'suspended']);
export const GRILL_PAYMENT_OVERRIDES = new Set(['em_dia', 'atrasado', 'teste', 'expirado']);
const HEX_COLOR = /^#[0-9a-f]{6}$/i;

// Colunas aditivas em organizations. Seguras para rodar com o código antigo em produção.
const ORG_COLUMNS = [
  "status VARCHAR(20) DEFAULT 'active'",
  'billing_monthly_fee NUMERIC(10,2)',
  'billing_setup_fee NUMERIC(10,2)',
  'billing_day INTEGER',
  'billing_notes TEXT',
  'payment_override VARCHAR(20)',
  'whatsapp VARCHAR(40)',
  'city VARCHAR(120)',
  'onboarding_done TEXT[]',
];

let schemaReady = null;

export function ensureGrillAdminSchema(grillPool) {
  if (!schemaReady) {
    schemaReady = (async () => {
      for (const col of ORG_COLUMNS) {
        await grillPool.query(`ALTER TABLE organizations ADD COLUMN IF NOT EXISTS ${col}`);
      }
    })().catch(err => {
      schemaReady = null; // tenta de novo na próxima chamada
      throw err;
    });
  }
  return schemaReady;
}

const text = (v, max) => {
  const s = String(v ?? '').trim();
  return s.length > max ? s.slice(0, max) : s;
};

const money = v => {
  if (v === null || v === undefined || v === '') return null;
  const n = Number(String(v).replace(',', '.'));
  if (!Number.isFinite(n) || n < 0) throw new Error('Valor em R$ inválido.');
  return Math.round(n * 100) / 100;
};

/**
 * Converte o payload do admin em colunas de `organizations`, e plano/validade do dono.
 * Só entra no resultado o que veio no payload (ausente = não mexe; null = limpa quando permitido).
 */
export function parseRestaurantPatch(args = {}) {
  const has = k => Object.prototype.hasOwnProperty.call(args, k);
  const org = {};
  const owner = {};

  if (has('name')) {
    const name = text(args.name, 255);
    if (!name) throw new Error('O nome do restaurante é obrigatório.');
    org.name = name;
  }
  if (has('appName')) org.app_name = text(args.appName, 100) || null;
  if (has('logoUrl')) org.logo_url = text(args.logoUrl, 512) || null;
  if (has('loginVideoUrl')) org.login_video_url = text(args.loginVideoUrl, 512) || null;
  for (const [key, col] of [['primaryColor', 'primary_color'], ['secondaryColor', 'secondary_color']]) {
    if (!has(key)) continue;
    const c = text(args[key], 7);
    if (c && !HEX_COLOR.test(c)) throw new Error('Cor inválida. Use o formato #RRGGBB.');
    org[col] = c || null;
  }
  if (has('whatsapp')) org.whatsapp = text(args.whatsapp, 40) || null;
  if (has('city')) org.city = text(args.city, 120) || null;

  if (has('status')) {
    if (!GRILL_ORG_STATUSES.has(args.status)) throw new Error('Status inválido.');
    org.status = args.status;
  }
  if (has('monthlyFee')) org.billing_monthly_fee = money(args.monthlyFee);
  if (has('setupFee')) org.billing_setup_fee = money(args.setupFee);
  if (has('billingDay')) {
    if (args.billingDay === null || args.billingDay === '') {
      org.billing_day = null;
    } else {
      const d = Number(args.billingDay);
      if (!Number.isInteger(d) || d < 1 || d > 31) throw new Error('Dia de vencimento deve ficar entre 1 e 31.');
      org.billing_day = d;
    }
  }
  if (has('billingNotes')) org.billing_notes = text(args.billingNotes, 2000) || null;
  if (has('paymentStatus')) {
    const p = args.paymentStatus;
    if (p === null || p === '' || p === 'auto') org.payment_override = null;
    else if (GRILL_PAYMENT_OVERRIDES.has(p)) org.payment_override = p;
    else throw new Error('Situação de pagamento inválida.');
  }

  if (has('plan')) {
    if (!Object.values(GRILL_PLAN_ENUM).includes(args.plan)) throw new Error('Plano inválido.');
    owner.grill_os_plan = args.plan;
  }
  if (has('accessUntil')) {
    if (args.accessUntil === null || args.accessUntil === '') {
      owner.grill_os_paid_until = null;
    } else {
      const d = new Date(args.accessUntil);
      if (Number.isNaN(d.getTime())) throw new Error('Data de acesso inválida.');
      owner.grill_os_paid_until = d.toISOString();
    }
  }
  return { org, owner };
}

const buildUpdate = (table, fields, whereSql, whereParams, touch) => {
  const cols = Object.keys(fields);
  const sets = cols.map((c, i) => `${c} = $${i + 1}`);
  if (touch) sets.push('updated_at = NOW()');
  const params = [...cols.map(c => fields[c]), ...whereParams];
  const where = whereSql.replace(/\$(\d+)/g, (_, n) => `$${cols.length + Number(n)}`);
  return { sql: `UPDATE ${table} SET ${sets.join(', ')} WHERE ${where}`, params };
};

async function loadRestaurant({ grillPool, pool, slug }) {
  const [prices, op, orgRes, ownerRes] = await Promise.all([
    currentGrillPrices(grillPool).catch(() => GRILL_PLAN_AMOUNT),
    buildGrillOperation({ grillflow: grillPool, guardian: pool }),
    grillPool.query('SELECT * FROM organizations WHERE slug = $1 LIMIT 1', [slug]),
    pool.query(
      `SELECT email, grill_os_plan, grill_os_paid_until::text AS paid_until
         FROM auth_users
        WHERE organization_slug = $1 AND role = 'grill_admin' AND active = true
        ORDER BY grill_os_paid_until DESC NULLS LAST LIMIT 1`,
      [slug],
    ),
  ]);
  const org = orgRes.rows[0];
  if (!org) throw new Error('Restaurante não encontrado.');
  const summary = op.restaurantes.find(r => r.slug === slug) || { slug, nome: org.name };
  const owner = ownerRes.rows[0] || null;
  const num = v => (v === null || v === undefined ? null : Number(v));
  return {
    ...summary,
    status: org.status || 'active',
    logoUrl: org.logo_url || '',
    loginVideoUrl: org.login_video_url || '',
    primaryColor: org.primary_color || '#FF4500',
    secondaryColor: org.secondary_color || '#FFB300',
    whatsapp: org.whatsapp || '',
    city: org.city || '',
    loginEmail: owner?.email || null,
    planEnum: owner?.grill_os_plan || GRILL_PLAN_ENUM.basic,
    acessoAte: owner?.paid_until || null,
    tablePrice: prices[grillPlanKeyFromEnum(owner?.grill_os_plan || GRILL_PLAN_ENUM.basic)] ?? 0,
    billing: {
      monthlyFee: num(org.billing_monthly_fee),
      setupFee: num(org.billing_setup_fee),
      billingDay: org.billing_day ?? null,
      notes: org.billing_notes || '',
      paymentOverride: org.payment_override || null,
    },
    planOptions: Object.entries(GRILL_PLAN_ENUM).map(([key, value]) => ({ key, value, price: prices[key] })),
  };
}

const DAYS = 30;

/**
 * Extras da tela Clientes (Salão de comando): contato e tendência de vendas. Fica fora de
 * `buildGrillOperation`, que também alimenta a IA e não deve receber telefone.
 * `serie30d` é a receita por dia, do mais antigo para hoje. Se a consulta falhar, a lista sai sem os extras.
 */
export async function enrichRestaurantList({ grillPool }, restaurantes) {
  try {
    await ensureGrillAdminSchema(grillPool);
    const [contacts, sales] = await Promise.all([
      grillPool.query('SELECT slug, whatsapp, city FROM organizations'),
      grillPool.query(
        `SELECT organization_slug AS slug, (CURRENT_DATE - created_at::date) AS dias_atras,
                COUNT(*)::int AS vendas, COALESCE(SUM(total), 0)::float8 AS receita
           FROM grill_sales
          WHERE status = 'closed' AND created_at >= CURRENT_DATE - ${DAYS * 2 - 1}
          GROUP BY 1, 2`,
      ),
    ]);
    const contactBy = new Map(contacts.rows.map(r => [r.slug, r]));
    const trendBy = new Map();
    for (const row of sales.rows) {
      const t = trendBy.get(row.slug) || { serie: Array(DAYS).fill(0), vendas: 0, receita: 0 };
      const ago = Math.max(0, Number(row.dias_atras));
      if (ago < DAYS) {
        t.serie[DAYS - 1 - ago] += row.receita;
      } else {
        t.vendas += row.vendas;
        t.receita += row.receita;
      }
      trendBy.set(row.slug, t);
    }
    return restaurantes.map(r => {
      const trend = trendBy.get(r.slug);
      return {
        ...r,
        whatsapp: contactBy.get(r.slug)?.whatsapp || null,
        city: contactBy.get(r.slug)?.city || null,
        serie30d: trend?.serie || Array(DAYS).fill(0),
        vendasAnteriores30d: trend?.vendas || 0,
        receitaAnterior30d: Math.round((trend?.receita || 0) * 100) / 100,
      };
    });
  } catch (err) {
    console.error('[GrillFlow Server] Lista de clientes sem contato/tendência:', err.message);
    return restaurantes;
  }
}

export function createGrillAdminHandlers({ grillPool, pool, requireAdmin }) {
  return {
    queries: {
      'grill:adminGetOnboarding': async (req, args = {}) => {
        await requireAdmin(req);
        await ensureGrillAdminSchema(grillPool);
        const res = await grillPool.query('SELECT onboarding_done FROM organizations WHERE slug = $1 LIMIT 1', [text(args.slug, 255)]);
        if (!res.rows[0]) throw new Error('Restaurante não encontrado.');
        return res.rows[0].onboarding_done || [];
      },
      'grill:adminGetRestaurant': async (req, args = {}) => {
        await requireAdmin(req);
        const slug = text(args.slug, 255);
        if (!slug) throw new Error('slug é obrigatório.');
        await ensureGrillAdminSchema(grillPool);
        return loadRestaurant({ grillPool, pool, slug });
      },
    },
    mutations: {
      'grill:adminSetOnboardingStep': async (req, args = {}) => {
        await requireAdmin(req);
        // A etapa é a linha inteira do plano de onboarding: cortar faria o check não bater.
        const step = text(args.step, 10000);
        if (!step) throw new Error('Etapa obrigatória.');
        await ensureGrillAdminSchema(grillPool);
        const res = await grillPool.query(
          `UPDATE organizations SET onboarding_done = CASE
                WHEN $3 THEN ARRAY(SELECT DISTINCT unnest(array_append(COALESCE(onboarding_done, '{}'), $2::text)))
                ELSE array_remove(COALESCE(onboarding_done, '{}'), $2::text) END
            WHERE slug = $1 RETURNING onboarding_done`,
          [text(args.slug, 255), step, args.done === true],
        );
        if (!res.rows[0]) throw new Error('Restaurante não encontrado.');
        return res.rows[0].onboarding_done || [];
      },
      'grill:adminUpdateRestaurant': async (req, args = {}) => {
        await requireAdmin(req);
        const slug = text(args.slug, 255);
        if (!slug) throw new Error('slug é obrigatório.');
        const { org, owner } = parseRestaurantPatch(args);
        await ensureGrillAdminSchema(grillPool);

        const exists = await grillPool.query('SELECT 1 FROM organizations WHERE slug = $1 LIMIT 1', [slug]);
        if (!exists.rows[0]) throw new Error('Restaurante não encontrado.');

        if (Object.keys(owner).length) {
          const found = await pool.query(
            `SELECT id FROM auth_users
              WHERE organization_slug = $1 AND role = 'grill_admin' AND active = true LIMIT 1`,
            [slug],
          );
          if (!found.rows[0]) throw new Error('Este restaurante não tem usuário dono para receber plano/acesso.');
          const q = buildUpdate('auth_users', owner, 'id = $1', [found.rows[0].id], false);
          await pool.query(q.sql, q.params);
        }
        if (Object.keys(org).length) {
          const q = buildUpdate('organizations', org, 'slug = $1', [slug], false); // organizations pode não ter updated_at
          await grillPool.query(q.sql, q.params);
        }
        return loadRestaurant({ grillPool, pool, slug });
      },
    },
  };
}
