import { pool } from '../db.js';
import { toConvex, getUserEmailFromRequest, isTrackerAdmin } from './convex_emu_core.js';

export async function ensurePlatformCostsTable() {
  await pool.query('CREATE EXTENSION IF NOT EXISTS "uuid-ossp"');
  await pool.query(`
    CREATE TABLE IF NOT EXISTS fga_platform_costs (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      platform TEXT NOT NULL,
      nome TEXT NOT NULL,
      categoria TEXT,
      valor NUMERIC(12,2) NOT NULL DEFAULT 0,
      recorrencia TEXT NOT NULL DEFAULT 'mensal',
      ativo BOOLEAN NOT NULL DEFAULT TRUE,
      observacoes TEXT,
      created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
    )
  `);
  await pool.query('CREATE INDEX IF NOT EXISTS fga_platform_costs_platform ON fga_platform_costs(platform, ativo)');
  await pool.query("ALTER TABLE fga_platform_costs ADD COLUMN IF NOT EXISTS platforms TEXT[] NOT NULL DEFAULT '{}'");
  await pool.query("ALTER TABLE fga_platform_costs ADD COLUMN IF NOT EXISTS domain_id TEXT");
  await pool.query("ALTER TABLE fga_platform_costs ADD COLUMN IF NOT EXISTS domain_name TEXT");

  await pool.query(`
    CREATE TABLE IF NOT EXISTS fga_platform_inventory_items (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      platform TEXT NOT NULL,
      nome TEXT NOT NULL,
      unidade TEXT NOT NULL DEFAULT 'un',
      quantidade_atual NUMERIC(12,2) NOT NULL DEFAULT 0,
      estoque_minimo NUMERIC(12,2) NOT NULL DEFAULT 3,
      custo_unitario NUMERIC(12,2) NOT NULL DEFAULT 0,
      fornecedor TEXT,
      link_recompra TEXT,
      kit_por_produto NUMERIC(12,2) NOT NULL DEFAULT 1,
      essencial BOOLEAN NOT NULL DEFAULT TRUE,
      observacoes TEXT,
      created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
    )
  `);
  await pool.query(
    'CREATE INDEX IF NOT EXISTS fga_platform_inventory_platform_idx ON fga_platform_inventory_items(platform, essencial)'
  );

  await pool.query(`
    CREATE TABLE IF NOT EXISTS fga_platform_investments (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      platform TEXT NOT NULL,
      inventory_item_id UUID REFERENCES fga_platform_inventory_items(id) ON DELETE SET NULL,
      tipo TEXT NOT NULL DEFAULT 'compra',
      nome TEXT NOT NULL,
      fornecedor TEXT,
      link_produto TEXT,
      quantidade NUMERIC(12,2) NOT NULL DEFAULT 1,
      valor_total NUMERIC(12,2) NOT NULL DEFAULT 0,
      custo_unitario NUMERIC(12,2) NOT NULL DEFAULT 0,
      data_compra DATE NOT NULL DEFAULT CURRENT_DATE,
      observacoes TEXT,
      created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
    )
  `);
  await pool.query(
    'CREATE INDEX IF NOT EXISTS fga_platform_investments_platform_idx ON fga_platform_investments(platform, data_compra DESC)'
  );
  await pool.query("ALTER TABLE fga_platform_investments ADD COLUMN IF NOT EXISTS platforms TEXT[] NOT NULL DEFAULT '{}'");
}

function normalizePlatforms(platform, platforms) {
  const list = Array.isArray(platforms)
    ? platforms.map((p) => String(p || '').trim().toLowerCase()).filter(Boolean)
    : [];
  const primary = String(platform || '').trim().toLowerCase();
  if (primary && !list.includes(primary)) list.unshift(primary);
  return [...new Set(list)];
}

async function requireAdmin(req) {
  const email = await getUserEmailFromRequest(req);
  if (!email || !(await isTrackerAdmin(email))) {
    throw new Error('Não autorizado');
  }
}

export const platformCostsQueries = {
  'platform_costs:list': async (req, args) => {
    await requireAdmin(req);
    const platform = String(args?.platform || '').trim().toLowerCase();
    const res = platform && platform !== 'all'
      ? await pool.query(
          'SELECT * FROM fga_platform_costs WHERE LOWER(platform) = $1 OR $1 = ANY(platforms) ORDER BY ativo DESC, valor DESC, nome ASC',
          [platform]
        )
      : await pool.query('SELECT * FROM fga_platform_costs ORDER BY platform ASC, ativo DESC, valor DESC, nome ASC');
    return res.rows.map((row) => toConvex(row));
  },

  'platform_inventory:overview': async (req, args) => {
    await requireAdmin(req);
    const platform = String(args?.platform || '').trim().toLowerCase();
    if (!platform) throw new Error('Plataforma é obrigatória');

    const [itemsRes, invRes] = await Promise.all([
      pool.query(
        'SELECT * FROM fga_platform_inventory_items WHERE LOWER(platform) = $1 ORDER BY essencial DESC, nome ASC',
        [platform]
      ),
      pool.query(
        `SELECT inv.*, it.nome AS item_nome
         FROM fga_platform_investments inv
         LEFT JOIN fga_platform_inventory_items it ON it.id = inv.inventory_item_id
         WHERE LOWER(inv.platform) = $1 OR $1 = ANY(inv.platforms)
         ORDER BY inv.data_compra DESC, inv.created_at DESC
         LIMIT 200`,
        [platform]
      ),
    ]);

    const items = itemsRes.rows.map((r) => toConvex(r));
    const investments = invRes.rows.map((r) => toConvex(r));

    let totalInvestido = 0;
    for (const inv of invRes.rows) {
      if (inv.tipo === 'compra' || inv.tipo === 'investimento') {
        // Compra dividida entre infras: cada uma conta a sua parte.
        totalInvestido += (Number(inv.valor_total) || 0) / (inv.platforms?.length || 1);
      }
    }

    let valorEmEstoque = 0;
    let custoUnitarioKit = 0;
    let itensCriticos = 0;
    const kitCapacities = [];

    for (const it of itemsRes.rows) {
      const qty = Number(it.quantidade_atual) || 0;
      const min = Number(it.estoque_minimo) || 0;
      const unitCost = Number(it.custo_unitario) || 0;
      const perKit = Number(it.kit_por_produto) || 0;
      valorEmEstoque += qty * unitCost;
      if (qty <= min) itensCriticos += 1;
      if (it.essencial !== false && perKit > 0) {
        custoUnitarioKit += unitCost * perKit;
        kitCapacities.push(Math.floor(qty / perKit));
      }
    }

    const kitsDisponiveis = kitCapacities.length > 0 ? Math.min(...kitCapacities) : 0;

    return {
      items,
      investments,
      summary: {
        totalInvestido: Number(totalInvestido.toFixed(2)),
        valorEmEstoque: Number(valorEmEstoque.toFixed(2)),
        custoUnitarioKit: Number(custoUnitarioKit.toFixed(2)),
        kitsDisponiveis,
        itensCriticos,
      },
    };
  },
};

export const platformCostsMutations = {
  'platform_costs:create': async (req, args) => {
    await requireAdmin(req);
    const { platform, platforms, nome, categoria, valor, recorrencia, ativo, observacoes, domainId, domainName } = args || {};
    const cleanPlatforms = normalizePlatforms(platform, platforms);
    const cleanPlatform = cleanPlatforms[0] || '';
    const cleanNome = String(nome || '').trim();
    if (!cleanPlatform || !cleanNome) {
      throw new Error('Plataforma e nome do custo são obrigatórios');
    }
    const cleanValor = Math.max(0, Number(valor) || 0);
    const cleanRec = ['mensal', 'anual', 'unico'].includes(recorrencia) ? recorrencia : 'mensal';
    const cleanDomainId = domainId ? String(domainId).trim() : null;
    const cleanDomainName = domainName ? String(domainName).trim() : null;
    const res = await pool.query(
      `INSERT INTO fga_platform_costs (platform, platforms, nome, categoria, valor, recorrencia, ativo, observacoes, domain_id, domain_name)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10) RETURNING *`,
      [cleanPlatform, cleanPlatforms, cleanNome, categoria || null, cleanValor, cleanRec, ativo !== false, observacoes || null, cleanDomainId, cleanDomainName]
    );
    return toConvex(res.rows[0]);
  },

  'platform_costs:update': async (req, args) => {
    await requireAdmin(req);
    const { costId, platform, platforms, nome, categoria, valor, recorrencia, ativo, observacoes, domainId, domainName } = args || {};
    if (!costId) throw new Error('ID do custo é obrigatório');
    const cleanNome = String(nome || '').trim();
    if (!cleanNome) throw new Error('Nome do custo é obrigatório');
    const cleanPlatforms = normalizePlatforms(platform, platforms);
    const cleanPlatform = cleanPlatforms[0] || '';
    const cleanValor = Math.max(0, Number(valor) || 0);
    const cleanRec = ['mensal', 'anual', 'unico'].includes(recorrencia) ? recorrencia : 'mensal';
    const cleanDomainId = domainId ? String(domainId).trim() : null;
    const cleanDomainName = domainName ? String(domainName).trim() : null;
    const res = await pool.query(
      `UPDATE fga_platform_costs
       SET platform = COALESCE(NULLIF($2, ''), platform),
           platforms = CASE WHEN cardinality($3::text[]) > 0 THEN $3 ELSE platforms END,
           nome = $4,
           categoria = $5,
           valor = $6,
           recorrencia = $7,
           ativo = $8,
           observacoes = $9,
           domain_id = $10,
           domain_name = $11,
           updated_at = NOW()
       WHERE id = $1 RETURNING *`,
      [costId, cleanPlatform, cleanPlatforms, cleanNome, categoria || null, cleanValor, cleanRec, ativo !== false, observacoes || null, cleanDomainId, cleanDomainName]
    );
    if (!res.rows.length) throw new Error('Custo não encontrado');
    return toConvex(res.rows[0]);
  },

  'platform_costs:delete': async (req, args) => {
    await requireAdmin(req);
    const { costId } = args || {};
    if (!costId) throw new Error('ID do custo é obrigatório');
    await pool.query('DELETE FROM fga_platform_costs WHERE id = $1', [costId]);
    return true;
  },

  'platform_inventory:upsertItem': async (req, args) => {
    await requireAdmin(req);
    const {
      itemId,
      platform,
      nome,
      unidade,
      quantidadeAtual,
      estoqueMinimo,
      custoUnitario,
      fornecedor,
      linkRecompra,
      kitPorProduto,
      essencial,
      observacoes,
    } = args || {};
    const cleanPlatform = String(platform || '').trim().toLowerCase();
    const cleanNome = String(nome || '').trim();
    if (!cleanPlatform || !cleanNome) {
      throw new Error('Plataforma e nome do insumo são obrigatórios');
    }
    const cleanUn = String(unidade || 'un').trim() || 'un';
    const qty = Math.max(0, Number(quantidadeAtual) || 0);
    const min = Math.max(0, Number(estoqueMinimo) || 0);
    const unitCost = Math.max(0, Number(custoUnitario) || 0);
    const perKit = Math.max(0, Number(kitPorProduto ?? 1) || 0);
    const cleanForn = fornecedor ? String(fornecedor).trim() : null;
    const cleanLink = linkRecompra ? String(linkRecompra).trim() : null;
    const cleanObs = observacoes ? String(observacoes).trim() : null;

    if (itemId) {
      const res = await pool.query(
        `UPDATE fga_platform_inventory_items
         SET nome = $2,
             unidade = $3,
             quantidade_atual = $4,
             estoque_minimo = $5,
             custo_unitario = $6,
             fornecedor = $7,
             link_recompra = $8,
             kit_por_produto = $9,
             essencial = $10,
             observacoes = $11,
             updated_at = NOW()
         WHERE id = $1 RETURNING *`,
        [itemId, cleanNome, cleanUn, qty, min, unitCost, cleanForn, cleanLink, perKit, essencial !== false, cleanObs]
      );
      if (!res.rows.length) throw new Error('Insumo não encontrado');
      return toConvex(res.rows[0]);
    }

    const res = await pool.query(
      `INSERT INTO fga_platform_inventory_items
        (platform, nome, unidade, quantidade_atual, estoque_minimo, custo_unitario, fornecedor, link_recompra, kit_por_produto, essencial, observacoes)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)
       RETURNING *`,
      [cleanPlatform, cleanNome, cleanUn, qty, min, unitCost, cleanForn, cleanLink, perKit, essencial !== false, cleanObs]
    );
    return toConvex(res.rows[0]);
  },

  'platform_inventory:deleteItem': async (req, args) => {
    await requireAdmin(req);
    const { itemId } = args || {};
    if (!itemId) throw new Error('ID do insumo é obrigatório');
    await pool.query('DELETE FROM fga_platform_inventory_items WHERE id = $1', [itemId]);
    return true;
  },

  'platform_inventory:registerPurchase': async (req, args) => {
    await requireAdmin(req);
    const {
      platform,
      inventoryItemId,
      createNewItem,
      novoItemNome,
      unidade,
      estoqueMinimo,
      kitPorProduto,
      essencial,
      tipo,
      nome,
      fornecedor,
      linkProduto,
      quantidade,
      valorTotal,
      dataCompra,
      observacoes,
      platforms,
    } = args || {};

    const cleanPlatform = String(platform || '').trim().toLowerCase();
    const cleanNome = String(nome || '').trim();
    if (!cleanPlatform || !cleanNome) {
      throw new Error('Plataforma e descrição da compra são obrigatórias');
    }
    const cleanTipo = ['compra', 'investimento'].includes(tipo) ? tipo : 'compra';
    const qty = Math.max(0.01, Number(quantidade) || 1);
    const total = Math.max(0, Number(valorTotal) || 0);
    const unitCost = Number((total / qty).toFixed(2));
    const cleanForn = fornecedor ? String(fornecedor).trim() : null;
    const cleanLink = linkProduto ? String(linkProduto).trim() : null;
    const cleanObs = observacoes ? String(observacoes).trim() : null;
    const cleanDate = dataCompra && /^\d{4}-\d{2}-\d{2}$/.test(String(dataCompra))
      ? String(dataCompra)
      : new Date().toISOString().slice(0, 10);

    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      let resolvedItemId = inventoryItemId ? String(inventoryItemId).trim() : null;

      if (cleanTipo === 'compra') {
        if (!resolvedItemId && createNewItem) {
          const itemNome = String(novoItemNome || cleanNome).trim();
          const newItemRes = await client.query(
            `INSERT INTO fga_platform_inventory_items
              (platform, nome, unidade, quantidade_atual, estoque_minimo, custo_unitario, fornecedor, link_recompra, kit_por_produto, essencial)
             VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
             RETURNING id`,
            [
              cleanPlatform,
              itemNome,
              String(unidade || 'un').trim() || 'un',
              qty,
              Math.max(0, Number(estoqueMinimo ?? 3) || 0),
              unitCost,
              cleanForn,
              cleanLink,
              Math.max(0, Number(kitPorProduto ?? 1) || 0),
              essencial !== false,
            ]
          );
          resolvedItemId = newItemRes.rows[0].id;
        } else if (resolvedItemId) {
          await client.query(
            `UPDATE fga_platform_inventory_items
             SET quantidade_atual = quantidade_atual + $2,
                 custo_unitario = CASE WHEN $3 > 0 THEN $3 ELSE custo_unitario END,
                 fornecedor = COALESCE($4, fornecedor),
                 link_recompra = COALESCE($5, link_recompra),
                 updated_at = NOW()
             WHERE id = $1`,
            [resolvedItemId, qty, unitCost, cleanForn, cleanLink]
          );
        }
      }

      const invRes = await client.query(
        `INSERT INTO fga_platform_investments
          (platform, inventory_item_id, tipo, nome, fornecedor, link_produto, quantidade, valor_total, custo_unitario, data_compra, observacoes, platforms)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)
         RETURNING *`,
        [cleanPlatform, resolvedItemId, cleanTipo, cleanNome, cleanForn, cleanLink, qty, total, unitCost, cleanDate, cleanObs,
          normalizePlatforms(cleanPlatform, platforms)]
      );

      await client.query('COMMIT');
      return toConvex(invRes.rows[0]);
    } catch (e) {
      await client.query('ROLLBACK');
      throw e;
    } finally {
      client.release();
    }
  },

  'platform_inventory:consumeStock': async (req, args) => {
    await requireAdmin(req);
    const { platform, mode, inventoryItemId, quantidade, observacoes } = args || {};
    const cleanPlatform = String(platform || '').trim().toLowerCase();
    const qty = Math.max(0.01, Number(quantidade) || 1);
    const cleanObs = observacoes ? String(observacoes).trim() : null;
    if (!cleanPlatform) throw new Error('Plataforma é obrigatória');

    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      if (mode === 'kit') {
        const itemsRes = await client.query(
          'SELECT * FROM fga_platform_inventory_items WHERE LOWER(platform) = $1 AND essencial = TRUE AND kit_por_produto > 0 FOR UPDATE',
          [cleanPlatform]
        );
        if (!itemsRes.rows.length) {
          throw new Error('Nenhum insumo essencial configurado para montar kits.');
        }
        let kitCost = 0;
        for (const it of itemsRes.rows) {
          const needed = qty * (Number(it.kit_por_produto) || 1);
          const available = Number(it.quantidade_atual) || 0;
          if (available < needed) {
            throw new Error(`Estoque insuficiente de "${it.nome}" (disponível: ${available}, necessário: ${needed}).`);
          }
          kitCost += (Number(it.custo_unitario) || 0) * (Number(it.kit_por_produto) || 1);
        }
        for (const it of itemsRes.rows) {
          const needed = qty * (Number(it.kit_por_produto) || 1);
          await client.query(
            'UPDATE fga_platform_inventory_items SET quantidade_atual = quantidade_atual - $2, updated_at = NOW() WHERE id = $1',
            [it.id, needed]
          );
        }
        await client.query(
          `INSERT INTO fga_platform_investments
            (platform, tipo, nome, quantidade, valor_total, custo_unitario, observacoes)
           VALUES ($1, 'baixa', $2, $3, $4, $5, $6)`,
          [cleanPlatform, `Saída de ${qty} kit(s) montado(s)`, qty, Number((kitCost * qty).toFixed(2)), Number(kitCost.toFixed(2)), cleanObs]
        );
      } else {
        if (!inventoryItemId) throw new Error('Selecione o insumo para dar baixa');
        const itRes = await client.query(
          'SELECT * FROM fga_platform_inventory_items WHERE id = $1 FOR UPDATE',
          [inventoryItemId]
        );
        if (!itRes.rows.length) throw new Error('Insumo não encontrado');
        const it = itRes.rows[0];
        const available = Number(it.quantidade_atual) || 0;
        if (available < qty) {
          throw new Error(`Estoque insuficiente de "${it.nome}" (disponível: ${available}, necessário: ${qty}).`);
        }
        await client.query(
          'UPDATE fga_platform_inventory_items SET quantidade_atual = quantidade_atual - $2, updated_at = NOW() WHERE id = $1',
          [it.id, qty]
        );
        const unitCost = Number(it.custo_unitario) || 0;
        await client.query(
          `INSERT INTO fga_platform_investments
            (platform, inventory_item_id, tipo, nome, quantidade, valor_total, custo_unitario, observacoes)
           VALUES ($1, $2, 'baixa', $3, $4, $5, $6, $7)`,
          [cleanPlatform, it.id, `Baixa avulsa: ${it.nome}`, qty, Number((unitCost * qty).toFixed(2)), unitCost, cleanObs]
        );
      }
      await client.query('COMMIT');
      return true;
    } catch (e) {
      await client.query('ROLLBACK');
      throw e;
    } finally {
      client.release();
    }
  },

  'platform_inventory:updateInvestment': async (req, args) => {
    await requireAdmin(req);
    const { investmentId, tipo, nome, fornecedor, linkProduto, quantidade, valorTotal, dataCompra, observacoes, platforms } = args || {};
    const cleanNome = String(nome || '').trim();
    if (!investmentId) throw new Error('ID do lançamento é obrigatório');
    if (!cleanNome) throw new Error('Descrição da compra é obrigatória');
    const qty = Math.max(0.01, Number(quantidade) || 1);
    const total = Math.max(0, Number(valorTotal) || 0);
    const unitCost = Number((total / qty).toFixed(2));
    const cleanDate = dataCompra && /^\d{4}-\d{2}-\d{2}$/.test(String(dataCompra)) ? String(dataCompra) : null;

    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      const found = await client.query('SELECT * FROM fga_platform_investments WHERE id = $1 FOR UPDATE', [investmentId]);
      if (!found.rows.length) throw new Error('Lançamento não encontrado');
      const old = found.rows[0];
      if (old.tipo === 'baixa') throw new Error('Baixa de estoque não pode ser editada. Exclua e lance de novo.');
      // Lançamento ligado a insumo não troca de tipo: o saldo do estoque depende dele.
      const cleanTipo = !old.inventory_item_id && ['compra', 'investimento'].includes(tipo) ? tipo : old.tipo;

      // Sem `platforms` (app Flutter) o rateio fica como está. A infra do insumo nunca sai.
      let primary = old.platform;
      let shared = old.platforms;
      const chosen = normalizePlatforms('', platforms);
      if (chosen.length) {
        if (!old.inventory_item_id && !chosen.includes(primary)) primary = chosen[0];
        shared = normalizePlatforms(primary, chosen);
      }

      const res = await client.query(
        `UPDATE fga_platform_investments
         SET tipo = $2, nome = $3, fornecedor = $4, link_produto = $5, quantidade = $6,
             valor_total = $7, custo_unitario = $8, data_compra = COALESCE($9, data_compra), observacoes = $10,
             platform = $11, platforms = $12
         WHERE id = $1 RETURNING *`,
        [
          investmentId, cleanTipo, cleanNome,
          fornecedor ? String(fornecedor).trim() : null,
          linkProduto ? String(linkProduto).trim() : null,
          qty, total, unitCost, cleanDate,
          observacoes ? String(observacoes).trim() : null,
          primary, shared,
        ]
      );

      if (old.tipo === 'compra' && old.inventory_item_id) {
        // Saldo acompanha a diferença; o custo do insumo só muda se esta for a compra mais recente dele.
        await client.query(
          `UPDATE fga_platform_inventory_items
           SET quantidade_atual = GREATEST(0, quantidade_atual + $2),
               custo_unitario = CASE
                 WHEN $3 > 0 AND $4 = (
                   SELECT id FROM fga_platform_investments
                   WHERE inventory_item_id = $1 AND tipo = 'compra'
                   ORDER BY data_compra DESC, created_at DESC LIMIT 1
                 ) THEN $3 ELSE custo_unitario END,
               updated_at = NOW()
           WHERE id = $1`,
          [old.inventory_item_id, qty - Number(old.quantidade), unitCost, investmentId]
        );
      }

      await client.query('COMMIT');
      return toConvex(res.rows[0]);
    } catch (e) {
      await client.query('ROLLBACK');
      throw e;
    } finally {
      client.release();
    }
  },

  'platform_inventory:deleteInvestment': async (req, args) => {
    await requireAdmin(req);
    const { investmentId, revertStock } = args || {};
    if (!investmentId) throw new Error('ID do lançamento é obrigatório');

    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      const res = await client.query('SELECT * FROM fga_platform_investments WHERE id = $1 FOR UPDATE', [investmentId]);
      if (res.rows.length) {
        const inv = res.rows[0];
        if (revertStock !== false && inv.inventory_item_id) {
          const qty = Number(inv.quantidade) || 0;
          if (inv.tipo === 'compra') {
            await client.query(
              'UPDATE fga_platform_inventory_items SET quantidade_atual = GREATEST(0, quantidade_atual - $2), updated_at = NOW() WHERE id = $1',
              [inv.inventory_item_id, qty]
            );
          } else if (inv.tipo === 'baixa') {
            await client.query(
              'UPDATE fga_platform_inventory_items SET quantidade_atual = quantidade_atual + $2, updated_at = NOW() WHERE id = $1',
              [inv.inventory_item_id, qty]
            );
          }
        }
        await client.query('DELETE FROM fga_platform_investments WHERE id = $1', [investmentId]);
      }
      await client.query('COMMIT');
      return true;
    } catch (e) {
      await client.query('ROLLBACK');
      throw e;
    } finally {
      client.release();
    }
  },
};
