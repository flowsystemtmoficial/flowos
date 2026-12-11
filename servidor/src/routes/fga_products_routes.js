// ============================================================
// fga_products_routes.js — Catálogo de produtos do FGA Admin
// (tela "Produtos" do painel flowos) — antes era uma lista fixa
// no Flutter + overrides em SharedPreferences; agora vive no
// Postgres para ficar consistente entre dispositivos/admins.
// ============================================================
import { pool } from '../db.js';
import { getUserEmailFromRequest, isTrackerAdmin } from './convex_emu_core.js';

// Seeds dos produtos já existentes hoje (mesmos valores que estavam
// hardcoded em frontend/lib/features/dashboard/data/products_repository.dart),
// + AutoFlow. `is_custom = false` só identifica a origem; a tabela é a
// única fonte de verdade depois da migração — editar um destes pelo
// formulário do admin funciona normalmente (UPDATE na própria linha).
const SEED_PRODUCTS = [
  {
    id: 'barberflow',
    name: 'Agenda OS',
    description: 'Gestão completa de agendamentos, comissões, e controle financeiro integrado.',
    eyebrow: 'GESTÃO & AGENDAMENTOS',
    color_index: 0,
    icon_key: 'cut',
    features: ['Agendamentos', 'Gestão de Comissões', 'Financeiro e Relatórios'],
    monthly_price: 149.90,
    setup_fee: 0.0,
    margin_percent: 0.85,
    cover_path: 'assets/capas/barberflow/cover_dashboard.jpg',
    logo_asset: 'assets/logos/agendaos/logo-agendaos.png',
  },
  {
    id: 'grillflow',
    name: 'GrillFlow',
    description: 'Sistema robusto para churrascarias e restaurantes com PDV, gestão de mesas e comandas.',
    eyebrow: 'PDV & RESTAURANTES',
    color_index: 1,
    icon_key: 'fire',
    features: ['PDV Ágil', 'Gestão de Mesas/Comandas', 'Controle de Estoque e Cozinha'],
    monthly_price: 199.90,
    setup_fee: 300.0,
    margin_percent: 0.70,
    cover_path: 'assets/capas/grillflow/comandas.jpg',
    logo_asset: null,
  },
  {
    id: 'guardian',
    name: 'Sentinela GPS',
    description: 'Rastreamento veicular de alta precisão com bloqueio remoto e histórico de rotas.',
    eyebrow: 'RASTREAMENTO VEICULAR',
    color_index: 2,
    icon_key: 'shield',
    features: ['Rastreamento em Tempo Real', 'Bloqueio Remoto', 'Gestão de Frotas'],
    monthly_price: 69.90,
    setup_fee: 150.0,
    margin_percent: 0.60,
    cover_path: 'assets/capas/guardian/cover_map.jpg',
    logo_asset: 'assets/logos/sentinelagps/sentinelagps.png',
  },
  {
    id: 'fitflow',
    name: 'FitFlow',
    description: 'Gestão completa de academias, check-ins de alunos, planos de mensalidade e controle de acesso.',
    eyebrow: 'GESTÃO FITNESS & ACADEMIAS',
    color_index: 3,
    icon_key: 'fitness',
    features: ['Check-ins & Frequência', 'Planos de Mensalidade', 'Gestão de Alunos/Matrículas'],
    monthly_price: 129.90,
    setup_fee: 0.0,
    margin_percent: 0.80,
    cover_path: 'assets/images/Login.jpeg',
    logo_asset: 'assets/images/logo-atualizada.png',
  },
  {
    id: 'autoflow',
    name: 'AutoFlow',
    description: 'Gestão completa de revenda de veículos: estoque, consulta FIPE, vendas parceladas e cobrança.',
    eyebrow: 'GESTÃO DE REVENDAS',
    color_index: 9,
    icon_key: 'store',
    features: ['Estoque & Consulta FIPE', 'Vendas Parceladas', 'Cobrança e Financeiro'],
    monthly_price: 149.90,
    setup_fee: 0.0,
    margin_percent: 0.80,
    cover_path: null,
    logo_asset: null,
  },
];

export async function ensureFgaProductsTable() {
  await pool.query('CREATE EXTENSION IF NOT EXISTS "uuid-ossp"');
  await pool.query(`
    CREATE TABLE IF NOT EXISTS fga_products (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      description TEXT,
      eyebrow TEXT,
      color_index INT NOT NULL DEFAULT 0,
      icon_key TEXT NOT NULL DEFAULT 'apps',
      features TEXT[] DEFAULT '{}',
      monthly_price NUMERIC DEFAULT 0,
      setup_fee NUMERIC DEFAULT 0,
      margin_percent NUMERIC DEFAULT 0,
      cover_path TEXT,
      logo_asset TEXT,
      status TEXT NOT NULL DEFAULT 'active',
      is_custom BOOLEAN NOT NULL DEFAULT true,
      created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
    )
  `);

  for (const p of SEED_PRODUCTS) {
    await pool.query(
      `INSERT INTO fga_products (id, name, description, eyebrow, color_index, icon_key, features, monthly_price, setup_fee, margin_percent, cover_path, logo_asset, is_custom)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,false)
       ON CONFLICT (id) DO NOTHING`,
      [p.id, p.name, p.description, p.eyebrow, p.color_index, p.icon_key, p.features, p.monthly_price, p.setup_fee, p.margin_percent, p.cover_path, p.logo_asset]
    );
  }
}

async function requireAdmin(req) {
  const email = await getUserEmailFromRequest(req);
  if (!email || !(await isTrackerAdmin(email))) {
    const err = new Error('Não autorizado');
    err.statusCode = 403;
    throw err;
  }
}

// Mapeia a linha do banco para o formato que o Flutter já consumia
// (chaves mistas propositalmente: monthly_price/setup_fee/margin_percent em
// snake_case, colorIndex/iconKey/coverPath/logoAsset em camelCase — o mesmo
// formato que products_repository.dart já esperava antes desta migração).
function mapProductRow(row) {
  return {
    id: row.id,
    name: row.name,
    description: row.description,
    eyebrow: row.eyebrow,
    status: row.status,
    colorIndex: row.color_index,
    iconKey: row.icon_key,
    features: row.features || [],
    monthly_price: row.monthly_price != null ? Number(row.monthly_price) : 0,
    setup_fee: row.setup_fee != null ? Number(row.setup_fee) : 0,
    margin_percent: row.margin_percent != null ? Number(row.margin_percent) : 0,
    coverPath: row.cover_path,
    logoAsset: row.logo_asset,
  };
}

function slugify(name) {
  let base = String(name || '')
    .toLowerCase()
    .trim()
    .normalize('NFD').replace(/[̀-ͯ]/g, '')
    .replace(/[^a-z0-9]+/g, '_')
    .replace(/^_+|_+$/g, '');
  return base || 'produto';
}

export const fgaProductsQueries = {
  'fga_products:list': async (req, args) => {
    await requireAdmin(req);
    const res = await pool.query('SELECT * FROM fga_products ORDER BY created_at ASC');
    return res.rows.map(mapProductRow);
  },
};

export const fgaProductsMutations = {
  'fga_products:create': async (req, args) => {
    await requireAdmin(req);
    const { name, description, eyebrow, status, colorIndex, iconKey, monthly_price, setup_fee, margin_percent, features, coverPath, logoAsset } = args || {};
    if (!name) throw new Error('Nome do produto é obrigatório');

    const existing = await pool.query('SELECT id FROM fga_products');
    const existingIds = new Set(existing.rows.map((r) => r.id));
    let baseId = slugify(name);
    let id = baseId;
    let suffix = 1;
    while (existingIds.has(id)) {
      id = `${baseId}_${suffix++}`;
    }

    const res = await pool.query(
      `INSERT INTO fga_products (id, name, description, eyebrow, status, color_index, icon_key, monthly_price, setup_fee, margin_percent, features, cover_path, logo_asset, is_custom)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,true) RETURNING *`,
      [
        id,
        name,
        description || null,
        eyebrow || 'PRODUTO',
        status || 'active',
        colorIndex ?? 0,
        iconKey || 'apps',
        monthly_price != null ? parseFloat(monthly_price) : 0,
        setup_fee != null ? parseFloat(setup_fee) : 0,
        margin_percent != null ? parseFloat(margin_percent) : 0,
        features || [],
        coverPath || null,
        logoAsset || null,
      ]
    );
    return mapProductRow(res.rows[0]);
  },

  'fga_products:update': async (req, args) => {
    await requireAdmin(req);
    const { id, ...updates } = args || {};
    if (!id) throw new Error('ID do produto é obrigatório');

    const columnMap = {
      colorIndex: 'color_index',
      iconKey: 'icon_key',
      monthly_price: 'monthly_price',
      setup_fee: 'setup_fee',
      margin_percent: 'margin_percent',
      coverPath: 'cover_path',
      logoAsset: 'logo_asset',
      name: 'name',
      description: 'description',
      eyebrow: 'eyebrow',
      status: 'status',
      features: 'features',
    };

    const sets = [];
    const params = [];
    for (const [key, value] of Object.entries(updates)) {
      const column = columnMap[key];
      if (!column) continue;
      params.push(value);
      sets.push(`${column} = $${params.length}`);
    }
    if (sets.length === 0) throw new Error('Nenhum campo para atualizar');
    sets.push('updated_at = NOW()');
    params.push(id);

    const res = await pool.query(
      `UPDATE fga_products SET ${sets.join(', ')} WHERE id = $${params.length} RETURNING *`,
      params
    );
    if (res.rows.length === 0) throw new Error('Produto não encontrado');
    return mapProductRow(res.rows[0]);
  },

  'fga_products:delete': async (req, args) => {
    await requireAdmin(req);
    const { id } = args || {};
    if (!id) throw new Error('ID do produto é obrigatório');
    await pool.query('DELETE FROM fga_products WHERE id = $1', [id]);
    return true;
  },
};
