// ============================================================
// alinhamento_meses_routes.js — Triforce: Meses 📅 e Trimestres 🎯 (bancos de revisão)
//   Mês: data/deadline, Semanas e Ano (conexões), foco, análise de performance, efetividade/performance semanal,
//   efetividade mensal, resumo, gratidão por semana, pilares, finanças e balanço, KPIs de YouTube, Produtos e
//   Instagram (com status), e a estrutura: 1 Pilares/Rotina/Vitórias · 2 Conhecimento · 3 Métricas & Finanças ·
//   4 Calendário Editorial · 5 Projetos & Metas · 6 Novo mês.
//   Trimestre (= ciclo de 12 semanas): período, ano, deadline, foco, análise, efetividade, finanças/lucro e os KPIs
//   somados dos meses do período (audiência, views, receitas YT, vendas, lucro, crescimento IG, visitas, engajamento…).
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { requireOwner, httpError, todayStr, optionalDate } from './alinhamento_routes.js';
import { addDaysStr } from './alinhamento_identidade_routes.js';
import { calcFinancas } from './alinhamento_vida_routes.js';
import { segundaDe } from './alinhamento_semana_routes.js';
import { consolidar as consolidarSemana, SEM_COLS, preCarregarDias } from './alinhamento_semanas_routes.js';
import { consolidarMes } from './alinhamento_resultados_routes.js';
import { aderenciaCiclo } from './alinhamento_trimestre_routes.js';
import { metasDoPeriodo } from './alinhamento_metas_planner_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const qs = (sql, params) => q(sql, params).catch(() => []);
const texto = (v, max = 10000) => {
  if (v === undefined || v === null) return null;
  const s = String(v).trim();
  return s ? s.slice(0, max) : null;
};
const num = (v) => {
  if (v === undefined || v === null || v === '') return null;
  const n = Number(String(v).replace(',', '.'));
  return Number.isFinite(n) ? n : null;
};
const pct = (a, b) => (b ? Math.round((a / b) * 100) : null);
const media = (xs) => {
  const v = xs.filter((x) => x != null && !Number.isNaN(Number(x))).map(Number);
  return v.length ? Math.round((v.reduce((a, b) => a + b, 0) / v.length) * 10) / 10 : null;
};
const soma = (xs) => {
  const v = xs.filter((x) => x != null).map(Number);
  return v.length ? Math.round(v.reduce((a, b) => a + b, 0) * 100) / 100 : null;
};
const semaforo = (p) => (p == null ? '⚪' : p >= 80 ? '🟢' : p >= 50 ? '🟡' : '🔴');
const UUID = /^[0-9a-f-]{36}$/i;
const MESES = ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];

// KPIs mensais (todos opcionais). [coluna, tipo]
export const KPIS = {
  receitas: 'num', despesas: 'num',
  ytInscritos: 'int', ytViews: 'int', ytReceita: 'num', ytVideos: 'int',
  prodVendas: 'int', prodFaturamento: 'num', prodLucro: 'num',
  igSeguidores: 'int', igVisitas: 'int', igEngajamento: 'num', igToquesSite: 'int', igPosts: 'int',
};
const snake = (k) => k.replace(/[A-Z]/g, (c) => `_${c.toLowerCase()}`);
const METAS = { ytInscritos: 'int', ytViews: 'int', prodVendas: 'int', prodLucro: 'num', igSeguidores: 'int', igEngajamento: 'num' };

export const ESTRUTURA_MES = [
  { n: 1, chave: 'pilares', emoji: '🏆', titulo: 'Pilares, Rotina & Vitórias', itens: [
    { chave: 'rev_pilares', texto: 'Revise os Pilares da Vida Significativa', rota: '/alinhamento/pilares' },
    { chave: 'rev_habitos', texto: 'Revise Hábitos e Rotina', rota: '/alinhamento/habitos' },
    { chave: 'rev_dias', texto: 'Revise os Dias', rota: '/alinhamento/dias' },
  ] },
  { n: 2, chave: 'conhecimento', emoji: '🧠', titulo: 'Ganho de Conhecimento', listas: ['licoes', 'aprender'], itens: [
    { chave: 'rev_cerebro', texto: 'Revise & atualize o Segundo Cérebro', rota: '/alinhamento/cerebro' },
    { chave: 'sinteses', texto: 'Agende as sínteses do mês (Biblioteca)', rota: '/alinhamento/cerebro' },
    { chave: 'novos_livros', texto: 'Pesquise novos livros 🔍' },
  ] },
  { n: 3, chave: 'metricas', emoji: '💰', titulo: 'Métricas & Finanças', itens: [
    { chave: 'rev_financas', texto: 'Revise & atualize o Planner Financeiro', rota: '/alinhamento/planner-financeiro' },
    { chave: 'rev_kpis', texto: 'Revise Métricas & KPIs (abaixo)' },
  ] },
  { n: 4, chave: 'editorial', emoji: '🎞', titulo: 'Calendário Editorial', canais: ['youtube', 'instagram', 'telegram', 'newsletter'], itens: [
    { chave: 'rev_editorial', texto: 'Revise & atualize o calendário editorial (tarefas de conteúdo)', rota: '/alinhamento/tarefas' },
  ] },
  { n: 5, chave: 'projetos', emoji: '🧭', titulo: 'Projetos & Metas', itens: [
    { chave: 'rev_4semanas', texto: 'Revise as últimas 4 semanas (Revisão de Ciclos)', rota: '/alinhamento/semanas' },
    { chave: 'rev_prioridades', texto: 'Revise e atualize as prioridades dos projetos', rota: '/alinhamento/trimestre' },
    { chave: 'rev_id', texto: 'Revise e atualize o ID Pessoal', rota: '/alinhamento/ids' },
    { chave: 'rev_metas', texto: 'Revise e atualize as metas (Zona de Alinhamento)', rota: '/alinhamento/zona' },
  ] },
];
const CHAVES_MES = ESTRUTURA_MES.flatMap((s) => s.itens.map((i) => i.chave));

const schemaReady = (async () => {
  try {
    for (let i = 0; i < 40; i++) {
      const t = await alinhamentoPool.query("SELECT to_regclass('aln_revisoes_mes') AS m, to_regclass('aln_ciclos') AS c");
      if (t.rows[0].m && t.rows[0].c) break;
      await new Promise((r) => setTimeout(r, 500));
    }
    await alinhamentoPool.query(`
      ALTER TABLE aln_revisoes_mes ADD COLUMN IF NOT EXISTS analise_performance TEXT;
      ALTER TABLE aln_revisoes_mes ADD COLUMN IF NOT EXISTS resumo TEXT;
      ALTER TABLE aln_revisoes_mes ADD COLUMN IF NOT EXISTS licoes JSONB NOT NULL DEFAULT '[]'::jsonb;
      ALTER TABLE aln_revisoes_mes ADD COLUMN IF NOT EXISTS aprender JSONB NOT NULL DEFAULT '[]'::jsonb;
      ALTER TABLE aln_revisoes_mes ADD COLUMN IF NOT EXISTS conteudo JSONB NOT NULL DEFAULT '{}'::jsonb;
      ALTER TABLE aln_revisoes_mes ADD COLUMN IF NOT EXISTS checklist TEXT[] NOT NULL DEFAULT '{}';
      ALTER TABLE aln_ciclos ADD COLUMN IF NOT EXISTS foco_trimestral TEXT;
      ALTER TABLE aln_ciclos ADD COLUMN IF NOT EXISTS analise_performance TEXT;
      CREATE TABLE IF NOT EXISTS aln_kpis_mes (
        owner_email VARCHAR(255) NOT NULL,
        mes DATE NOT NULL,
        receitas NUMERIC(14,2), despesas NUMERIC(14,2),
        yt_inscritos INTEGER, yt_views INTEGER, yt_receita NUMERIC(14,2), yt_videos INTEGER,
        prod_vendas INTEGER, prod_faturamento NUMERIC(14,2), prod_lucro NUMERIC(14,2),
        ig_seguidores INTEGER, ig_visitas INTEGER, ig_engajamento NUMERIC(6,2), ig_toques_site INTEGER, ig_posts INTEGER,
        updated_at TIMESTAMPTZ DEFAULT NOW(),
        PRIMARY KEY (owner_email, mes)
      );
      CREATE TABLE IF NOT EXISTS aln_kpi_metas (
        owner_email VARCHAR(255) PRIMARY KEY,
        yt_inscritos INTEGER, yt_views INTEGER, prod_vendas INTEGER, prod_lucro NUMERIC(14,2), ig_seguidores INTEGER, ig_engajamento NUMERIC(6,2),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
    `);
  } catch (err) {
    console.error('[Alinhamento] Erro ao criar Meses/Trimestres:', err.message);
  }
})();

async function dono(req) {
  await schemaReady;
  return requireOwner(req);
}

const inicioMes = (d) => `${d.slice(0, 7)}-01`;
function fimMes(mes) {
  const [y, m] = mes.split('-').map(Number);
  return new Date(Date.UTC(y, m, 0)).toISOString().slice(0, 10);
}
const nomeMes = (mes) => `${MESES[Number(mes.slice(5, 7)) - 1]} ${mes.slice(0, 4)}`;
const mesesEntre = (de, ate) => {
  const out = [];
  for (let m = inicioMes(de); m <= ate; m = addDaysStr(fimMes(m), 1)) out.push(m);
  return out;
};

const KPI_SELECT = `mes::text AS mes, ${Object.keys(KPIS).map((k) => `${snake(k)}${KPIS[k] === 'num' ? '::float8' : ''} AS ${snake(k)}`).join(', ')}`;

export async function kpisDe(owner, meses) {
  const rows = await qs(`SELECT ${KPI_SELECT} FROM aln_kpis_mes WHERE owner_email = $1 AND mes = ANY($2::date[])`, [owner, meses]);
  return rows.map(toConvex);
}
export async function metasKpi(owner) {
  const r = await qs(
    `SELECT yt_inscritos, yt_views, prod_vendas, prod_lucro::float8 AS prod_lucro, ig_seguidores, ig_engajamento::float8 AS ig_engajamento
       FROM aln_kpi_metas WHERE owner_email = $1`,
    [owner]
  );
  return r[0] ? toConvex(r[0]) : {};
}

// Status de um canal: contra a meta (multiplicada pelos meses) ou contra o período anterior.
function statusCanal(valor, meta, anterior, rotulo) {
  if (valor == null) return '⚪ Sem dados';
  if (meta) {
    const p = pct(valor, meta);
    return `${semaforo(p)} ${p}% da meta de ${rotulo}`;
  }
  if (anterior == null) return `⚪ ${valor} ${rotulo} (sem comparação)`;
  if (valor > anterior) return `🟢 ▲ ${anterior ? Math.round(((valor - anterior) / Math.abs(anterior)) * 100) : 100}% vs anterior`;
  if (valor === anterior) return '🟡 estável vs anterior';
  return `🔴 ▼ ${anterior ? Math.round(((anterior - valor) / Math.abs(anterior)) * 100) : 0}% vs anterior`;
}

// Agrega KPIs de vários meses (somas; engajamento = média).
export function agregar(lista) {
  const s = (k) => soma(lista.map((x) => x[k]));
  const receitas = s('receitas');
  const despesas = s('despesas');
  return {
    receitas,
    despesas,
    balanco: receitas != null || despesas != null ? Math.round(((receitas || 0) - (despesas || 0)) * 100) / 100 : null,
    ytInscritos: s('ytInscritos'), ytViews: s('ytViews'), ytReceita: s('ytReceita'), ytVideos: s('ytVideos'),
    prodVendas: s('prodVendas'), prodFaturamento: s('prodFaturamento'), prodLucro: s('prodLucro'),
    igSeguidores: s('igSeguidores'), igVisitas: s('igVisitas'), igEngajamento: media(lista.map((x) => x.igEngajamento)),
    igToquesSite: s('igToquesSite'), igPosts: s('igPosts'),
    igMediaVisitas: media(lista.map((x) => x.igVisitas)),
    mesesComDados: lista.length,
  };
}

export function statusKpis(a, ant, metas, nMeses = 1) {
  const m = (k) => (metas[k] ? metas[k] * nMeses : null);
  return {
    youtube: statusCanal(a.ytInscritos, m('ytInscritos'), ant?.ytInscritos ?? null, 'inscritos'),
    produtos: statusCanal(a.prodLucro ?? a.prodVendas, a.prodLucro != null ? m('prodLucro') : m('prodVendas'), ant ? ant.prodLucro ?? ant.prodVendas : null, a.prodLucro != null ? 'lucro' : 'vendas'),
    instagram: statusCanal(a.igSeguidores, m('igSeguidores'), ant?.igSeguidores ?? null, 'seguidores'),
  };
}

// ── Mês ──
async function montarMes(req, owner, mes, { detalhe = false } = {}) {
  const today = todayStr();
  const fim = fimMes(mes);
  const ant = inicioMes(addDaysStr(mes, -1));
  const segundas = [];
  for (let s = segundaDe(mes); s <= fim; s = addDaysStr(s, 7)) segundas.push(s);
  const [row, kpis, kpisAnt, metas, semRows, gratidoes, base] = await Promise.all([
    qs(
      `SELECT foco, foco_meta_id, funcionou, nao_funcionou, ajuste, foco_proximo, nota, revisado_em, analise_performance, resumo, licoes, aprender,
              conteudo, checklist FROM aln_revisoes_mes WHERE owner_email = $1 AND mes = $2`,
      [owner, mes]
    ),
    kpisDe(owner, [mes]),
    kpisDe(owner, [ant]),
    metasKpi(owner),
    qs(`SELECT ${SEM_COLS} FROM aln_semanas WHERE owner_email = $1 AND inicio = ANY($2::date[])`, [owner, segundas]),
    qs(
      `SELECT gd.dia::text AS dia FROM aln_gratidao_dias gd WHERE gd.owner_email = $1 AND gd.dia BETWEEN $2::date AND $3::date`,
      [owner, mes, fim]
    ),
    detalhe ? consolidarMes(owner, mes).catch(() => null) : Promise.resolve(null),
  ]);
  const r = row[0] || null;
  // Semanas (conexão) com efetividade e performance.
  const semanas = mes > today ? [] : await Promise.all(
    segundas.filter((s) => s <= today).map((s) => consolidarSemana(req, owner, s, semRows.find((x) => x.inicio === s) || null).then((c) => ({
      inicio: s,
      titulo: c.titulo,
      efetividade: c.efetividade,
      performance: c.performanceDiaria,
      statusVital: c.statusVital,
      foco: c.focoSemana,
      gratidao: gratidoes.filter((g) => g.dia >= s && g.dia <= addDaysStr(s, 6)).length,
      bemEstar: c.bemEstar, aprendizado: c.aprendizado, carreira: c.carreira,
      pilares: c.pilares || [],
      mediaPilares: c.mediaPilares ?? null,
    })))
  );
  const efetSemanal = media(semanas.map((s) => s.efetividade));
  const perfSemanal = media(semanas.map((s) => s.performance));
  const exec = base?.execucao?.pct ?? null;
  const centrais = base?.centrais ? pct(base.centrais.entregues, base.centrais.total) : null;
  const efetMensal = exec == null && centrais == null ? efetSemanal : Math.round((centrais ?? exec) * 0.6 + (exec ?? centrais) * 0.4);
  const pil = {
    carreira: media(semanas.map((s) => s.carreira)),
    aprendizado: media(semanas.map((s) => s.aprendizado)),
    bemEstar: media(semanas.map((s) => s.bemEstar)),
  };
  // Média por Pilar da Vida (as notas das semanas).
  const pilaresMes = [];
  for (const s of semanas) {
    for (const p of s.pilares || []) {
      let e = pilaresMes.find((x) => x._id === p._id);
      if (!e) pilaresMes.push((e = { _id: p._id, nome: p.nome, emoji: p.emoji, notas: [] }));
      if (p.nota != null) e.notas.push(p.nota);
    }
  }
  const pilaresLista = pilaresMes.map((p) => ({ _id: p._id, nome: p.nome, emoji: p.emoji, media: media(p.notas) }));
  const pilMedia = media(pilaresLista.map((p) => p.media)) ?? media([pil.carreira, pil.aprendizado, pil.bemEstar]);
  const k = kpis[0] || {};
  const a = agregar(kpis);
  const aAnt = kpisAnt[0] ? agregar(kpisAnt) : null;
  let financas = null;
  if (detalhe) {
    const f = await calcFinancas(req, owner).catch(() => null);
    financas = f ? { rendaMensal: f.rendaMensal, compromissoMensal: f.compromissoMensal ?? null, score: f.score ?? null, alertas: f.alertas || [] } : null;
  }
  const status = statusKpis(a, aAnt, metas);
  const checklist = r?.checklist || [];
  return {
    mes,
    titulo: nomeMes(mes),
    data: mes,
    deadline: fim,
    diasRestantes: fim >= today ? Math.round((Date.parse(fim) - Date.parse(today)) / 86400000) : null,
    atual: mes === inicioMes(today),
    ano: Number(mes.slice(0, 4)),
    semanas,
    foco: r?.foco || null,
    analisePerformance: r?.analise_performance || null,
    resumo: r?.resumo || null,
    efetividadeSemanal: efetSemanal,
    performanceSemanal: perfSemanal,
    efetividadeMensal: efetMensal,
    gratidaoSemanal: semanas.map((s) => ({ inicio: s.inicio, total: s.gratidao })),
    gratidaoTotal: gratidoes.length,
    pilares: pil,
    pilaresLista,
    mediaPilares: pilMedia,
    statusPilares: pilMedia == null ? '⚪ Avalie os pilares nas semanas' : `${semaforo(pilMedia * 10)} ${pilMedia}/10`,
    financas,
    kpis: k,
    balanco: a.balanco,
    totalVendas: a.prodVendas,
    lucroTotal: a.prodLucro,
    status,
    revisado: !!r?.revisado_em,
    nota: r?.nota ?? null,
    funcionou: r?.funcionou || null,
    naoFuncionou: r?.nao_funcionou || null,
    ajuste: r?.ajuste || null,
    focoProximo: r?.foco_proximo || null,
    licoes: Array.isArray(r?.licoes) ? r.licoes : [],
    aprender: Array.isArray(r?.aprender) ? r.aprender : [],
    conteudo: r?.conteudo || {},
    checklist,
    progressoChecklist: { feitos: checklist.filter((c) => CHAVES_MES.includes(c)).length, total: CHAVES_MES.length },
    vitorias: base?.vitorias || [],
    consolidado: base,
  };
}

// ── Trimestre ──
async function montarTrimestre(req, owner, c) {
  const today = todayStr();
  const meses = mesesEntre(c.inicio, c.fim);
  const durMs = Date.parse(c.fim) - Date.parse(c.inicio);
  const antIni = new Date(Date.parse(c.inicio) - durMs - 86400000).toISOString().slice(0, 10);
  const mesesAnt = mesesEntre(antIni, addDaysStr(c.inicio, -1));
  const [kpis, kpisAnt, metas, aderencia, exec, centrais, financas] = await Promise.all([
    kpisDe(owner, meses),
    kpisDe(owner, mesesAnt),
    metasKpi(owner),
    aderenciaCiclo(owner, c).catch(() => null),
    qs(
      `SELECT COUNT(*)::int AS total, COUNT(*) FILTER (WHERE feita_em IS NOT NULL)::int AS feitas FROM aln_tasks
        WHERE owner_email = $1 AND COALESCE(diaria, FALSE) = FALSE AND COALESCE(status, '') <> 'cancelado'
          AND COALESCE(data_prevista, data_inicio) BETWEEN $2::date AND $3::date`,
      [owner, c.inicio, c.fim < today ? c.fim : today]
    ),
    qs(
      `SELECT COUNT(*)::int AS total, COUNT(*) FILTER (WHERE t.feita_em IS NOT NULL)::int AS entregues FROM aln_semanas s
         JOIN aln_tasks t ON t.id = s.tarefa_central_id WHERE s.owner_email = $1 AND s.inicio BETWEEN $2::date AND $3::date`,
      [owner, c.inicio, c.fim]
    ),
    calcFinancas(req, owner).catch(() => null),
  ]);
  const a = agregar(kpis);
  const aAnt = kpisAnt.length ? agregar(kpisAnt) : null;
  const e = exec[0] || { total: 0, feitas: 0 };
  const ce = centrais[0] || { total: 0, entregues: 0 };
  const partes = [aderencia?.pct, pct(e.feitas, e.total), pct(ce.entregues, ce.total)].filter((x) => x != null);
  const efetividade = partes.length ? Math.round(partes.reduce((x, y) => x + y, 0) / partes.length) : null;
  const status = statusKpis(a, aAnt, metas, meses.length);
  return {
    ciclo: { _id: c.id, titulo: c.titulo },
    periodo: { inicio: c.inicio, fim: c.fim },
    ano: Number(c.inicio.slice(0, 4)),
    deadline: c.fim,
    diasRestantes: c.fim >= today ? Math.round((Date.parse(c.fim) - Date.parse(today)) / 86400000) : null,
    foco: c.foco_trimestral || c.visao || null,
    analisePerformance: c.analise_performance || null,
    nota: c.nota ?? null,
    efetividade,
    efetividadeDetalhe: { aderencia: aderencia?.pct ?? null, execucao: pct(e.feitas, e.total), centrais: pct(ce.entregues, ce.total) },
    financas: financas ? { rendaMensal: financas.rendaMensal, score: financas.score ?? null, alertas: financas.alertas || [] } : null,
    meses: meses.map((m) => ({ mes: m, titulo: nomeMes(m), kpis: kpis.find((k) => k.mes === m) || null })),
    balanco: a.balanco,
    receitas: a.receitas,
    despesas: a.despesas,
    produtos: { vendas: a.prodVendas, faturamento: a.prodFaturamento, lucro: a.prodLucro, status: status.produtos },
    youtube: { audiencia: a.ytInscritos, views: a.ytViews, receitas: a.ytReceita, videos: a.ytVideos, status: status.youtube },
    instagram: {
      crescimento: a.igSeguidores, visitas: a.igVisitas, mediaVisitas: a.igMediaVisitas, engajamento: a.igEngajamento,
      toquesSite: a.igToquesSite, posts: a.igPosts, status: status.instagram,
    },
    anterior: aAnt,
  };
}

export const alinhamentoMesesQueries = {
  // { ano? } — meses do ano (até o próximo mês).
  'alinhamento:listMeses': async (req, args) => {
    const owner = await dono(req);
    const today = todayStr();
    const ano = Number(args?.ano) || Number(today.slice(0, 4));
    const limite = inicioMes(addDaysStr(fimMes(inicioMes(today)), 1));
    const meses = Array.from({ length: 12 }, (_, i) => `${ano}-${String(i + 1).padStart(2, '0')}-01`).filter((m) => m <= limite).reverse();
    await preCarregarDias(req, segundaDe(`${ano}-01-01`), addDaysStr(`${ano}-12-31`, 6));
    const out = await Promise.all(meses.map((m) => montarMes(req, owner, m)));
    return { ano, meses: out };
  },

  'alinhamento:getMes': async (req, args) => {
    const owner = await dono(req);
    const mes = inicioMes(optionalDate(args?.mes, 'Mês') || todayStr());
    const [d, metas, metasCiclo] = await Promise.all([
      montarMes(req, owner, mes, { detalhe: true }),
      metasKpi(owner),
      metasDoPeriodo(owner, 'mensal', mes, fimMes(mes)).catch(() => []),
    ]);
    return {
      ...d,
      metasKpi: metas,
      metas: metasCiclo,
      estrutura: ESTRUTURA_MES,
      anterior: inicioMes(addDaysStr(mes, -1)),
      proximo: addDaysStr(fimMes(mes), 1),
    };
  },

  // { cicloId? } — revisão do trimestre (ciclo ativo por padrão).
  'alinhamento:getTrimestreRevisao': async (req, args) => {
    const owner = await dono(req);
    const sel = `SELECT id, titulo, inicio::text AS inicio, fim::text AS fim, visao, nota, foco_trimestral, analise_performance FROM aln_ciclos`;
    let c = null;
    if (args?.cicloId && UUID.test(String(args.cicloId))) c = (await qs(`${sel} WHERE id = $1 AND owner_email = $2`, [args.cicloId, owner]))[0];
    c = c || (await qs(`${sel} WHERE owner_email = $1 AND status = 'ativo' ORDER BY inicio DESC LIMIT 1`, [owner]))[0];
    c = c || (await qs(`${sel} WHERE owner_email = $1 ORDER BY inicio DESC LIMIT 1`, [owner]))[0];
    if (!c) return { ciclo: null };
    const ciclos = await qs(`SELECT id, titulo, inicio::text AS inicio FROM aln_ciclos WHERE owner_email = $1 ORDER BY inicio DESC LIMIT 12`, [owner]);
    return {
      ...(await montarTrimestre(req, owner, c)),
      metasKpi: await metasKpi(owner),
      metas: await metasDoPeriodo(owner, 'trimestral', c.inicio, c.fim).catch(() => []),
      ciclos: ciclos.map(toConvex),
    };
  },
};

export const alinhamentoMesesMutations = {
  // { mes, foco?, analisePerformance?, resumo?, licoes?, aprender?, conteudo? }
  'alinhamento:salvarMes': async (req, args) => {
    const owner = await dono(req);
    const mes = inicioMes(optionalDate(args?.mes, 'Mês') || todayStr());
    const campos = {};
    for (const [k, c] of Object.entries({ foco: 'foco', analisePerformance: 'analise_performance', resumo: 'resumo' })) {
      if (args[k] !== undefined) campos[c] = texto(args[k]);
    }
    const lista = (v) => JSON.stringify((Array.isArray(v) ? v : []).map((x) => texto(x, 500)).filter(Boolean).slice(0, 10));
    if (args.licoes !== undefined) campos.licoes = lista(args.licoes);
    if (args.aprender !== undefined) campos.aprender = lista(args.aprender);
    if (args.conteudo !== undefined) {
      const c = {};
      for (const canal of ['youtube', 'instagram', 'telegram', 'newsletter']) {
        c[canal] = (Array.isArray(args.conteudo?.[canal]) ? args.conteudo[canal] : []).map((x) => texto(x, 300)).filter(Boolean).slice(0, 10);
      }
      campos.conteudo = JSON.stringify(c);
    }
    const cols = Object.keys(campos);
    if (!cols.length) return { success: true };
    const json = new Set(['licoes', 'aprender', 'conteudo']);
    await q(
      `INSERT INTO aln_revisoes_mes (owner_email, mes, ${cols.join(', ')}) VALUES ($1, $2, ${cols.map((c, i) => `$${i + 3}${json.has(c) ? '::jsonb' : ''}`).join(', ')})
       ON CONFLICT (owner_email, mes) DO UPDATE SET ${cols.map((c) => `${c} = EXCLUDED.${c}`).join(', ')}, updated_at = NOW()`,
      [owner, mes, ...cols.map((c) => campos[c])]
    );
    return { success: true };
  },

  'alinhamento:marcarChecklistMes': async (req, args) => {
    const owner = await dono(req);
    const mes = inicioMes(optionalDate(args?.mes, 'Mês') || todayStr());
    if (!CHAVES_MES.includes(args?.chave)) throw httpError('Item inválido.');
    await q(
      `INSERT INTO aln_revisoes_mes (owner_email, mes, checklist) VALUES ($1, $2, CASE WHEN $4 THEN ARRAY[$3]::text[] ELSE '{}'::text[] END)
       ON CONFLICT (owner_email, mes) DO UPDATE SET checklist = CASE WHEN $4
         THEN (SELECT ARRAY(SELECT DISTINCT unnest(aln_revisoes_mes.checklist || ARRAY[$3]::text[]))) ELSE array_remove(aln_revisoes_mes.checklist, $3) END,
         updated_at = NOW()`,
      [owner, mes, args.chave, args.feito !== false]
    );
    return { success: true };
  },

  // { mes, ...KPIS } — só os enviados.
  'alinhamento:salvarKpisMes': async (req, args) => {
    const owner = await dono(req);
    const mes = inicioMes(optionalDate(args?.mes, 'Mês') || todayStr());
    const campos = {};
    for (const [k, t] of Object.entries(KPIS)) {
      if (args[k] === undefined) continue;
      const v = num(args[k]);
      campos[snake(k)] = v == null ? null : t === 'int' ? Math.round(v) : v;
    }
    const cols = Object.keys(campos);
    if (!cols.length) return { success: true };
    await q(
      `INSERT INTO aln_kpis_mes (owner_email, mes, ${cols.join(', ')}) VALUES ($1, $2, ${cols.map((_, i) => `$${i + 3}`).join(', ')})
       ON CONFLICT (owner_email, mes) DO UPDATE SET ${cols.map((c) => `${c} = EXCLUDED.${c}`).join(', ')}, updated_at = NOW()`,
      [owner, mes, ...cols.map((c) => campos[c])]
    );
    return { success: true };
  },

  // Metas mensais dos KPIs (base dos status). { ytInscritos?, ytViews?, prodVendas?, prodLucro?, igSeguidores?, igEngajamento? }
  'alinhamento:salvarKpiMetas': async (req, args) => {
    const owner = await dono(req);
    const campos = {};
    for (const [k, t] of Object.entries(METAS)) {
      if (args?.[k] === undefined) continue;
      const v = num(args[k]);
      campos[snake(k)] = v == null ? null : t === 'int' ? Math.round(v) : v;
    }
    const cols = Object.keys(campos);
    if (!cols.length) return { success: true };
    await q(
      `INSERT INTO aln_kpi_metas (owner_email, ${cols.join(', ')}) VALUES ($1, ${cols.map((_, i) => `$${i + 2}`).join(', ')})
       ON CONFLICT (owner_email) DO UPDATE SET ${cols.map((c) => `${c} = EXCLUDED.${c}`).join(', ')}, updated_at = NOW()`,
      [owner, ...cols.map((c) => campos[c])]
    );
    return { success: true };
  },

  // { cicloId, foco?, analisePerformance?, nota? }
  'alinhamento:salvarTrimestreRevisao': async (req, args) => {
    const owner = await dono(req);
    const r = await q(
      `UPDATE aln_ciclos SET foco_trimestral = COALESCE($1, foco_trimestral), analise_performance = COALESCE($2, analise_performance),
         nota = COALESCE($3, nota), updated_at = NOW() WHERE id = $4 AND owner_email = $5 RETURNING id`,
      [
        args?.foco !== undefined ? texto(args.foco) ?? '' : null,
        args?.analisePerformance !== undefined ? texto(args.analisePerformance) ?? '' : null,
        args?.nota != null ? Math.max(1, Math.min(10, Math.round(Number(args.nota)))) : null,
        args?.cicloId,
        owner,
      ]
    );
    if (!r[0]) throw httpError('Ciclo não encontrado.', 404);
    return { success: true };
  },
};
