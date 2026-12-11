// ============================================================
// alinhamento_cardapio_routes.js — Triforce: Itens & Cardápio 🍽️
//   Itens (alimentos): em falta?, dieta, categoria, qtd a comprar, tabela nutricional por porção
//   (kcal, carbs, proteína, gorduras totais/saturadas/trans, fibra, sódio, açúcar) e benefícios.
//   Refeições & Receitas: compostas por itens (porções) — macros somados automaticamente.
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { httpError, requireOwner, optionalDate, todayStr } from './alinhamento_routes.js';
import { statsGratidao } from './alinhamento_gratidao_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const texto = (v) => String(v ?? '').trim() || null;

export const CATEGORIAS_ITEM = [
  'proteina', 'carboidrato', 'gordura', 'fruta', 'vegetal', 'leguminosa', 'laticinio', 'bebida', 'tempero', 'suplemento', 'doce', 'outro',
];
export const DIETAS = ['livre', 'low_carb', 'cetogenica', 'high_protein', 'vegetariana', 'vegana', 'sem_gluten', 'sem_lactose', 'detox'];
export const TIPOS_REFEICAO = ['cafe_manha', 'lanche_manha', 'almoco', 'lanche_tarde', 'jantar', 'ceia', 'pre_treino', 'pos_treino', 'receita'];
export const NUTRIENTES = ['kcal', 'carbs', 'proteina', 'gordTotais', 'saturadas', 'trans', 'fibra', 'sodio', 'acucar'];
const COL = { gordTotais: 'gord_totais' };
const col = (k) => COL[k] || k;
const r1 = (n) => Math.round(n * 10) / 10;

const ITEM_COLS = `id, nome, icone, em_falta, dieta, categoria, qtd_comprar, porcao,
  ${NUTRIENTES.map((n) => `${col(n)}::float8 AS ${col(n)}`).join(', ')}, beneficios, created_at`;

function itemOut(r) {
  const o = toConvex(r);
  o.dieta = String(r.dieta || '').split(',').filter(Boolean);
  return o;
}

function nutrientes(args) {
  const out = {};
  for (const k of NUTRIENTES) {
    const v = args[k];
    if (v === undefined) continue;
    if (v === null || v === '') {
      out[col(k)] = null;
      continue;
    }
    const n = Number(String(v).replace(',', '.'));
    if (!Number.isFinite(n) || n < 0) throw httpError(`Valor inválido em ${k}.`);
    out[col(k)] = Math.round(n * 100) / 100;
  }
  return out;
}

// Soma dos nutrientes de uma refeição (porções × valores do item).
function totais(itens) {
  const t = Object.fromEntries(NUTRIENTES.map((k) => [k, 0]));
  for (const it of itens) for (const k of NUTRIENTES) t[k] += (Number(it[k]) || 0) * (Number(it.porcoes) || 0);
  return Object.fromEntries(Object.entries(t).map(([k, v]) => [k, r1(v)]));
}

// Status dos macros (distribuição calórica) frente à dieta da refeição — ou às faixas equilibradas.
function statusMacros(pct, dieta) {
  if (!pct) return '⚪ Sem ingredientes';
  const { carbs, proteina, gordura } = pct;
  if (dieta.includes('cetogenica')) return carbs <= 10 ? '🟢 Dentro da cetogênica' : `🔴 Carbs ${carbs}% (cetogênica ≤ 10%)`;
  if (dieta.includes('low_carb')) return carbs <= 26 ? '🟢 Dentro do low carb' : `🟡 Carbs ${carbs}% (low carb ≤ 26%)`;
  if (dieta.includes('high_protein') && proteina < 30) return `🟡 Proteína ${proteina}% (high protein ≥ 30%)`;
  const fora = [];
  if (carbs > 65) fora.push(`carbs ${carbs}%`);
  if (gordura > 35) fora.push(`gordura ${gordura}%`);
  if (proteina < 15) fora.push(`proteína só ${proteina}%`);
  return fora.length ? `🟡 Desequilibrado: ${fora.join(', ')}` : '🟢 Equilibrado';
}

async function listarRefeicoes(owner, id = null) {
  const refs = await q(
    `SELECT id, nome, icone, tipo, preparo, tempo_min, porcoes_rende, dieta, saudavel, beneficios, created_at FROM aln_refeicoes
      WHERE owner_email = $1 ${id ? 'AND id = $2' : ''} ORDER BY tipo, nome`,
    id ? [owner, id] : [owner]
  );
  if (!refs.length) return [];
  const itens = await q(
    `SELECT ri.refeicao_id, ri.porcoes::float8 AS porcoes, a.id AS alimento_id, a.nome, a.icone, a.porcao, a.em_falta,
            ${NUTRIENTES.map((n) => `a.${col(n)}::float8 AS ${col(n)}`).join(', ')}
       FROM aln_refeicao_itens ri JOIN aln_alimentos a ON a.id = ri.alimento_id
      WHERE ri.refeicao_id = ANY($1::uuid[]) ORDER BY ri.ordem, a.nome`,
    [refs.map((r) => r.id)]
  );
  const dias = await q(
    'SELECT refeicao_id, dia::text AS dia FROM aln_refeicao_dias WHERE owner_email = $1 AND refeicao_id = ANY($2::uuid[]) ORDER BY dia DESC',
    [owner, refs.map((r) => r.id)]
  );
  const today = todayStr();
  return refs.map((r) => {
    const doRef = itens.filter((i) => i.refeicao_id === r.id).map((i) => ({ ...toConvex(i), porcoes: i.porcoes }));
    const datas = dias.filter((d) => d.refeicao_id === r.id).map((d) => d.dia);
    const st = statsGratidao(datas, today);
    const dieta = String(r.dieta || '').split(',').filter(Boolean);
    const tot = totais(doRef);
    const emFalta = doRef.filter((i) => i.emFalta).map((i) => i.nome);
    const kc = tot.carbs * 4 + tot.proteina * 4 + tot.gordTotais * 9;
    const macrosPct = kc
      ? { carbs: Math.round((tot.carbs * 400) / kc), proteina: Math.round((tot.proteina * 400) / kc), gordura: Math.round((tot.gordTotais * 900) / kc) }
      : null;
    return {
      ...toConvex(r),
      dieta,
      // Datas em que foi comida (conexão com os Dias) e frequência.
      datas,
      vezes: st.total,
      ultimaVez: st.ultimaVez,
      diasDesde: st.diasDesde,
      frequenciaSemanal: st.frequenciaSemanal,
      frequenciaMensal: st.frequenciaMensal,
      statusMacros: statusMacros(macrosPct, dieta),
      itens: doRef.map(({ refeicaoId, ...rest }) => rest),
      totais: tot,
      porPorcao: r.porcoes_rende > 1 ? Object.fromEntries(Object.entries(tot).map(([k, v]) => [k, r1(v / r.porcoes_rende)])) : null,
      emFalta,
      // Distribuição calórica dos macros (4/4/9 kcal por grama).
      macrosPct,
    };
  });
}

// Refeições do dia (Dias ↔ Refeições): lista com marcado + kcal/quantidade/saudáveis comidas.
export async function refeicoesDoDia(owner, dia) {
  const refs = await listarRefeicoes(owner);
  const lista = refs.map((r) => ({
    _id: r._id,
    nome: r.nome,
    icone: r.icone,
    tipo: r.tipo,
    saudavel: r.saudavel,
    kcal: r.porPorcao ? r.porPorcao.kcal : r.totais.kcal,
    marcado: r.datas.includes(dia),
  }));
  const comidas = lista.filter((r) => r.marcado);
  return {
    refeicoes: lista.sort((a, b) => Number(b.marcado) - Number(a.marcado)),
    auto: comidas.length
      ? {
          n: comidas.length,
          saudaveis: comidas.filter((r) => r.saudavel).length,
          kcal: Math.round(comidas.reduce((a, r) => a + (r.kcal || 0), 0)),
        }
      : null,
  };
}

// Por dia num intervalo: { dia → { n, saudaveis, kcal } } (para a lista de Dias).
export async function refeicoesPorDia(owner, de, ate) {
  const marcas = await q(
    'SELECT refeicao_id, dia::text AS dia FROM aln_refeicao_dias WHERE owner_email = $1 AND dia BETWEEN $2::date AND $3::date',
    [owner, de, ate]
  );
  const out = new Map();
  if (!marcas.length) return out;
  const refs = new Map((await listarRefeicoes(owner)).map((r) => [r._id, r]));
  for (const m of marcas) {
    const r = refs.get(m.refeicao_id);
    if (!r) continue;
    const a = out.get(m.dia) || { n: 0, saudaveis: 0, kcal: 0 };
    a.n += 1;
    if (r.saudavel) a.saudaveis += 1;
    a.kcal += Math.round(r.porPorcao ? r.porPorcao.kcal : r.totais.kcal);
    out.set(m.dia, a);
  }
  return out;
}

export const alinhamentoCardapioQueries = {
  // Itens com as refeições/receitas em que aparecem + lista de compras.
  'alinhamento:listAlimentos': async (req) => {
    const owner = await requireOwner(req);
    const [itens, usos] = await Promise.all([
      q(`SELECT ${ITEM_COLS} FROM aln_alimentos WHERE owner_email = $1 ORDER BY categoria NULLS LAST, nome`, [owner]),
      q(
        `SELECT ri.alimento_id, r.id, r.nome, r.icone FROM aln_refeicao_itens ri JOIN aln_refeicoes r ON r.id = ri.refeicao_id
          WHERE r.owner_email = $1`,
        [owner]
      ),
    ]);
    const lista = itens.map((r) => ({
      ...itemOut(r),
      refeicoes: usos.filter((u) => u.alimento_id === r.id).map((u) => ({ _id: u.id, nome: u.nome, icone: u.icone })),
    }));
    return {
      itens: lista,
      resumo: { total: lista.length, emFalta: lista.filter((i) => i.emFalta).length },
    };
  },

  'alinhamento:listRefeicoes': async (req) => {
    const owner = await requireOwner(req);
    return { refeicoes: await listarRefeicoes(owner) };
  },

  'alinhamento:getRefeicao': async (req, args) => {
    const owner = await requireOwner(req);
    const r = (await listarRefeicoes(owner, args.id))[0];
    if (!r) throw httpError('Refeição não encontrada.', 404);
    return r;
  },
};

export const alinhamentoCardapioMutations = {
  // { id?, nome, icone?, emFalta?, dieta: [..], categoria?, qtdComprar?, porcao?, kcal…acucar, beneficios? }
  'alinhamento:salvarAlimento': async (req, args) => {
    const owner = await requireOwner(req);
    const nome = texto(args.nome);
    if (!nome) throw httpError('Dê um nome ao item.');
    if (args.categoria && !CATEGORIAS_ITEM.includes(args.categoria)) throw httpError('Categoria inválida.');
    const dieta = (Array.isArray(args.dieta) ? args.dieta : []).filter((d) => DIETAS.includes(d));
    const vals = {
      nome: nome.slice(0, 160),
      icone: texto(args.icone)?.slice(0, 16) || null,
      em_falta: !!args.emFalta,
      dieta: dieta.join(',') || null,
      categoria: args.categoria || null,
      qtd_comprar: texto(args.qtdComprar)?.slice(0, 60) || null,
      porcao: texto(args.porcao)?.slice(0, 60) || null,
      beneficios: texto(args.beneficios),
      ...nutrientes(args),
    };
    const cols = Object.keys(vals);
    if (args.id) {
      const r = await q(
        `UPDATE aln_alimentos SET ${cols.map((c, i) => `${c} = $${i + 3}`).join(', ')} WHERE id = $1 AND owner_email = $2 RETURNING id`,
        [args.id, owner, ...cols.map((c) => vals[c])]
      );
      if (!r[0]) throw httpError('Item não encontrado.', 404);
      return { id: r[0].id };
    }
    const r = await q(
      `INSERT INTO aln_alimentos (owner_email, ${cols.join(', ')}) VALUES ($1, ${cols.map((_, i) => `$${i + 2}`).join(', ')}) RETURNING id`,
      [owner, ...cols.map((c) => vals[c])]
    );
    return { id: r[0].id };
  },

  // Lista de compras: { id, emFalta, qtdComprar? }
  'alinhamento:marcarFalta': async (req, args) => {
    const owner = await requireOwner(req);
    const r = await q(
      `UPDATE aln_alimentos SET em_falta = $1, qtd_comprar = CASE WHEN $2::text IS NULL THEN qtd_comprar ELSE NULLIF($2, '') END
        WHERE id = $3 AND owner_email = $4 RETURNING id`,
      [args.emFalta !== false, args.qtdComprar === undefined ? null : String(args.qtdComprar ?? '').trim(), args.id, owner]
    );
    if (!r[0]) throw httpError('Item não encontrado.', 404);
    return { success: true };
  },

  'alinhamento:excluirAlimento': async (req, args) => {
    const owner = await requireOwner(req);
    await q('DELETE FROM aln_alimentos WHERE id = $1 AND owner_email = $2', [args.id, owner]);
    return { success: true };
  },

  // { id?, nome, icone?, tipo, preparo?, tempoMin?, porcoesRende?, itens: [{ alimentoId, porcoes }] }
  'alinhamento:salvarRefeicao': async (req, args) => {
    const owner = await requireOwner(req);
    const nome = texto(args.nome);
    if (!nome) throw httpError('Dê um nome à refeição/receita.');
    const tipo = TIPOS_REFEICAO.includes(args.tipo) ? args.tipo : 'receita';
    const tempo = args.tempoMin == null || args.tempoMin === '' ? null : Math.max(0, Math.round(Number(args.tempoMin) || 0));
    const rende = Math.max(1, Math.round(Number(args.porcoesRende) || 1));
    const dieta = (Array.isArray(args.dieta) ? args.dieta : []).filter((d) => DIETAS.includes(d)).join(',') || null;
    const saudavel = args.saudavel == null ? null : !!args.saudavel;
    const vals = [
      nome.slice(0, 160), texto(args.icone)?.slice(0, 16) || null, tipo, texto(args.preparo), tempo, rende, dieta, saudavel,
      texto(args.beneficios),
    ];
    let id = args.id;
    if (id) {
      const r = await q(
        `UPDATE aln_refeicoes SET nome = $1, icone = $2, tipo = $3, preparo = $4, tempo_min = $5, porcoes_rende = $6,
           dieta = $7, saudavel = $8, beneficios = $9
          WHERE id = $10 AND owner_email = $11 RETURNING id`,
        [...vals, id, owner]
      );
      if (!r[0]) throw httpError('Refeição não encontrada.', 404);
    } else {
      id = (
        await q(
          `INSERT INTO aln_refeicoes (owner_email, nome, icone, tipo, preparo, tempo_min, porcoes_rende, dieta, saudavel, beneficios)
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10) RETURNING id`,
          [owner, ...vals]
        )
      )[0].id;
    }
    if (Array.isArray(args.itens)) {
      const ids = args.itens.map((i) => i.alimentoId).filter(Boolean);
      const meus = new Set(
        ids.length ? (await q('SELECT id FROM aln_alimentos WHERE owner_email = $1 AND id = ANY($2::uuid[])', [owner, ids])).map((r) => r.id) : []
      );
      await q('DELETE FROM aln_refeicao_itens WHERE refeicao_id = $1', [id]);
      let ordem = 0;
      for (const it of args.itens) {
        if (!meus.has(it.alimentoId)) continue;
        const p = Math.max(0.05, Math.min(100, Number(String(it.porcoes ?? 1).replace(',', '.')) || 1));
        await q(
          `INSERT INTO aln_refeicao_itens (refeicao_id, alimento_id, porcoes, ordem) VALUES ($1, $2, $3, $4)
           ON CONFLICT (refeicao_id, alimento_id) DO UPDATE SET porcoes = EXCLUDED.porcoes`,
          [id, it.alimentoId, p, ordem++]
        );
      }
    }
    return { id };
  },

  'alinhamento:excluirRefeicao': async (req, args) => {
    const owner = await requireOwner(req);
    await q('DELETE FROM aln_refeicoes WHERE id = $1 AND owner_email = $2', [args.id, owner]);
    return { success: true };
  },

  // Conexão Dias ↔ Refeições: { refeicaoId, dia?, marcado } — "comi isso neste dia".
  'alinhamento:marcarRefeicaoDia': async (req, args) => {
    const owner = await requireOwner(req);
    const dia = optionalDate(args.dia, 'Dia') || todayStr();
    if (dia > todayStr()) throw httpError('Esse dia ainda não chegou.');
    const r = await q('SELECT id FROM aln_refeicoes WHERE id = $1 AND owner_email = $2', [args.refeicaoId, owner]);
    if (!r[0]) throw httpError('Refeição não encontrada.', 404);
    if (args.marcado === false) {
      await q('DELETE FROM aln_refeicao_dias WHERE refeicao_id = $1 AND dia = $2::date', [r[0].id, dia]);
    } else {
      await q('INSERT INTO aln_refeicao_dias (refeicao_id, owner_email, dia) VALUES ($1, $2, $3) ON CONFLICT DO NOTHING', [r[0].id, owner, dia]);
    }
    return { success: true };
  },

  // Coloca na lista de compras tudo o que falta para uma refeição/receita.
  'alinhamento:comprarRefeicao': async (req, args) => {
    const owner = await requireOwner(req);
    const r = await q(
      `UPDATE aln_alimentos SET em_falta = TRUE WHERE owner_email = $1
          AND id IN (SELECT alimento_id FROM aln_refeicao_itens WHERE refeicao_id = $2) RETURNING id`,
      [owner, args.id]
    );
    return { itens: r.length };
  },
};
