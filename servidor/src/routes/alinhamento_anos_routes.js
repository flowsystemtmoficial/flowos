// ============================================================
// alinhamento_anos_routes.js — Triforce: Anos 🧭 (banco de revisão anual)
//   Data · Deadline · ── Review: Expectativas · Performance · Gratidão
//   ── KPIs: Livros / Livros lidos (Segundo Cérebro) · Corridas / km · Status de hábitos
//   · Relatório financeiro: saldo anual, saldo do mês, saldo médio mensal, orçamento gasto, status
//   · Produtos (vendas, lucro, status) · YouTube (audiência, views, receita, status) · Instagram (posts, audiência, visitas, status)
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { cerebroPool } from '../db_cerebro.js';
import { toConvex } from './convex_emu_core.js';
import { requireOwner, todayStr } from './alinhamento_routes.js';
import { addDaysStr } from './alinhamento_identidade_routes.js';
import { kpisDe, metasKpi, agregar, statusKpis } from './alinhamento_meses_routes.js';
import { metasDoPeriodo } from './alinhamento_metas_planner_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const qs = (sql, params) => q(sql, params).catch(() => []);
const qc = (sql, params) =>
  cerebroPool
    .query(sql, params)
    .then((r) => r.rows)
    .catch(() => []);
const texto = (v, max = 20000) => {
  if (v === undefined || v === null) return null;
  const s = String(v).trim();
  return s ? s.slice(0, max) : null;
};
const pct = (a, b) => (b ? Math.round((a / b) * 100) : null);
const semaforo = (p) => (p == null ? '⚪' : p >= 80 ? '🟢' : p >= 50 ? '🟡' : '🔴');

const schemaReady = (async () => {
  try {
    for (let i = 0; i < 40; i++) {
      const t = await alinhamentoPool.query("SELECT to_regclass('aln_revisoes_ano') AS a");
      if (t.rows[0].a) break;
      await new Promise((r) => setTimeout(r, 500));
    }
    await alinhamentoPool.query(`
      ALTER TABLE aln_revisoes_ano ADD COLUMN IF NOT EXISTS expectativas TEXT;
      ALTER TABLE aln_revisoes_ano ADD COLUMN IF NOT EXISTS performance TEXT;
      ALTER TABLE aln_revisoes_ano ADD COLUMN IF NOT EXISTS temas_trimestres JSONB NOT NULL DEFAULT '{}';
    `);
  } catch (err) {
    console.error('[Alinhamento] Erro ao criar Anos:', err.message);
  }
})();

async function dono(req) {
  await schemaReady;
  return requireOwner(req);
}

const mesesDoAno = (ano) => Array.from({ length: 12 }, (_, i) => `${ano}-${String(i + 1).padStart(2, '0')}-01`);

async function montarAno(owner, ano, { detalhe = false } = {}) {
  const today = todayStr();
  const de = `${ano}-01-01`;
  const fim = `${ano}-12-31`;
  const ate = fim < today ? fim : today;
  const futuro = de > today;
  const meses = mesesDoAno(ano);
  const [row, kpis, kpisAnt, metas, gratidao, livros, corridas, habitos, cks, planos] = await Promise.all([
    qs('SELECT destaques, licoes, palavra, nota, proximo, expectativas, performance, temas_trimestres, updated_at FROM aln_revisoes_ano WHERE owner_email = $1 AND ano = $2', [owner, ano]),
    kpisDe(owner, meses),
    kpisDe(owner, mesesDoAno(ano - 1)),
    metasKpi(owner),
    qs(`SELECT COUNT(*)::int AS n, COUNT(DISTINCT dia)::int AS dias FROM aln_gratidao_dias WHERE owner_email = $1 AND dia BETWEEN $2::date AND $3::date`, [owner, de, fim]),
    qc(
      `SELECT id, titulo, autor, status, data_termino::text AS data_termino, nota FROM cer_livros
        WHERE owner_email = $1 AND (ano_leitura = $2 OR data_termino BETWEEN $3::date AND $4::date
          OR (status IN ('lendo','pausado') AND created_at <= $4::date) OR created_at BETWEEN $3::date AND $4::date)
        ORDER BY data_termino DESC NULLS LAST, titulo`,
      [owner, ano, de, fim]
    ),
    qs(
      `SELECT COUNT(*)::int AS n, COALESCE(SUM(distancia_km), 0)::float8 AS km, COALESCE(SUM(tempo_min), 0)::float8 AS min
         FROM aln_corridas WHERE owner_email = $1 AND dia BETWEEN $2::date AND $3::date`,
      [owner, de, fim]
    ),
    futuro ? Promise.resolve([]) : qs(`SELECT id, dias_fixos, frequencia_semanal, created_at::date::text AS criado FROM aln_tasks WHERE owner_email = $1 AND diaria AND ativo IS NOT FALSE`, [owner]),
    futuro ? Promise.resolve([]) : qs(`SELECT COUNT(*)::int AS n FROM aln_task_checkins c JOIN aln_tasks t ON t.id = c.task_id WHERE c.owner_email = $1 AND t.diaria AND c.dia BETWEEN $2::date AND $3::date`, [owner, de, ate]),
    qs(
      `SELECT COALESCE(SUM(orcamento), 0)::float8 AS orcado, COALESCE(SUM(investido), 0)::float8 AS investido FROM (
         SELECT orcamento, investido FROM aln_projects WHERE owner_email = $1 AND (orcamento IS NOT NULL OR investido IS NOT NULL)
           AND (prazo IS NULL OR prazo >= $2::date) AND created_at <= $3::date
         UNION ALL
         SELECT orcamento, investido FROM aln_goals WHERE owner_email = $1 AND (orcamento IS NOT NULL OR investido IS NOT NULL)
           AND (prazo IS NULL OR prazo >= $2::date) AND created_at <= $3::date) x`,
      [owner, de, fim]
    ),
  ]);
  const r = row[0] || null;

  // Hábitos: check-ins / dias programados no ano (até hoje).
  let esperados = 0;
  for (const h of habitos) {
    const fixos = String(h.dias_fixos || '').split(',').filter(Boolean).map(Number);
    for (let d = h.criado > de ? h.criado : de; d <= ate; d = addDaysStr(d, 1)) {
      const dow = (new Date(`${d}T12:00:00Z`).getUTCDay() + 6) % 7;
      if (fixos.length ? fixos.includes(dow) : !h.frequencia_semanal || h.frequencia_semanal >= 7) esperados += 1;
    }
  }
  const feitosHab = cks[0]?.n || 0;
  const pctHab = pct(Math.min(feitosHab, esperados), esperados);

  // Livros
  const lidos = livros.filter((l) => l.status === 'lido' && ((l.data_termino && l.data_termino.startsWith(String(ano))) || !l.data_termino));

  // Finanças: saldo mês a mês (receitas − despesas).
  const saldoMes = (m) => {
    const k = kpis.find((x) => x.mes === m);
    if (!k || (k.receitas == null && k.despesas == null)) return null;
    return Math.round(((k.receitas || 0) - (k.despesas || 0)) * 100) / 100;
  };
  const saldos = meses.map((m) => ({ mes: m, saldo: saldoMes(m) }));
  const comSaldo = saldos.filter((s) => s.saldo != null);
  const saldoAnual = comSaldo.length ? Math.round(comSaldo.reduce((a, s) => a + s.saldo, 0) * 100) / 100 : null;
  const mesAtual = `${today.slice(0, 7)}-01`;
  const saldoDoMes = meses.includes(mesAtual) ? saldoMes(mesAtual) : comSaldo.at(-1)?.saldo ?? null;
  const saldoMedio = comSaldo.length ? Math.round((saldoAnual / comSaldo.length) * 100) / 100 : null;
  const a = agregar(kpis);
  const aAnt = kpisAnt.length ? agregar(kpisAnt) : null;
  const orc = planos[0] || { orcado: 0, investido: 0 };
  const orcamentoPct = orc.orcado ? pct(orc.investido, orc.orcado) : null;
  const taxaPoupanca = a.receitas ? Math.round(((saldoAnual || 0) / a.receitas) * 100) : null;
  let statusFinancas = '⚪ Lance receitas e despesas nos meses';
  if (saldoAnual != null) {
    if (saldoAnual < 0) statusFinancas = '🔴 Saldo anual negativo';
    else if (taxaPoupanca != null && taxaPoupanca >= 20) statusFinancas = `🟢 Saldo positivo · ${taxaPoupanca}% poupado`;
    else statusFinancas = `🟡 Saldo positivo${taxaPoupanca != null ? ` · ${taxaPoupanca}% poupado` : ''}`;
  }
  const status = statusKpis(a, aAnt, metas, 12);

  // Performance do ano (score): hábitos + execução das tarefas planejadas + metas anuais.
  const [execAno, metasAno] = await Promise.all([
    futuro ? Promise.resolve([{ total: 0, feitas: 0 }]) : qs(
      `SELECT COUNT(*)::int AS total, COUNT(*) FILTER (WHERE feita_em IS NOT NULL)::int AS feitas FROM aln_tasks
        WHERE owner_email = $1 AND COALESCE(diaria, FALSE) = FALSE AND COALESCE(status, '') <> 'cancelado'
          AND COALESCE(data_prevista, data_inicio) BETWEEN $2::date AND $3::date`,
      [owner, de, ate]
    ),
    qs(
      `SELECT id, titulo, progresso, atingida_em::text AS atingida_em FROM aln_goals WHERE owner_email = $1
        AND (ciclo IS NULL OR ciclo IN ('anual','semestral')) AND (atingida_em IS NULL OR atingida_em >= $2::date) AND created_at <= $3::date
        ORDER BY foco DESC, created_at DESC LIMIT 12`,
      [owner, de, fim]
    ),
  ]);
  const ex = execAno[0] || { total: 0, feitas: 0 };
  const progMetas = metasAno.length ? Math.round(metasAno.reduce((s, m) => s + (m.atingida_em ? 100 : m.progresso || 0), 0) / metasAno.length) : null;
  const partes = [pctHab, pct(ex.feitas, ex.total), progMetas].filter((x) => x != null);
  const score = partes.length ? Math.round(partes.reduce((x, y) => x + y, 0) / partes.length) : null;

  return {
    ano,
    data: de,
    deadline: fim,
    diasRestantes: fim >= today && de <= today ? Math.round((Date.parse(fim) - Date.parse(today)) / 86400000) : null,
    progressoAno: de <= today ? Math.min(100, Math.round(((Date.parse(ate) - Date.parse(de)) / 86400000 + 1) / 3.65)) : 0,
    atual: Number(today.slice(0, 4)) === ano,
    // Review
    expectativas: r?.expectativas || null,
    performance: r?.performance || null,
    scorePerformance: score,
    statusPerformance: score == null ? '⚪ Sem dados' : `${semaforo(score)} ${score}%`,
    performanceDetalhe: { habitos: pctHab, execucao: pct(ex.feitas, ex.total), metas: progMetas },
    gratidao: { total: gratidao[0]?.n || 0, dias: gratidao[0]?.dias || 0 },
    revisado: !!r,
    nota: r?.nota ?? null,
    palavra: r?.palavra || null,
    temasTrimestres: r?.temas_trimestres || {},
    // KPIs
    livros: { total: livros.length, lidos: lidos.length, lista: detalhe ? livros.map(toConvex) : [] },
    corridas: { registros: corridas[0]?.n || 0, km: Math.round((corridas[0]?.km || 0) * 10) / 10, horas: Math.round(((corridas[0]?.min || 0) / 60) * 10) / 10 },
    habitos: { feitos: Math.min(feitosHab, esperados), esperados, pct: pctHab },
    statusHabitos: esperados ? `${semaforo(pctHab)} ${pctHab}% dos hábitos programados` : '⚪ Nenhum hábito programado',
    financas: {
      saldoAnual,
      saldoDoMes,
      saldoMedioMensal: saldoMedio,
      receitas: a.receitas,
      despesas: a.despesas,
      orcamento: { orcado: orc.orcado, investido: orc.investido, pct: orcamentoPct },
      status: statusFinancas,
      meses: saldos,
    },
    produtos: { vendas: a.prodVendas, faturamento: a.prodFaturamento, lucro: a.prodLucro, status: status.produtos },
    youtube: { audiencia: a.ytInscritos, views: a.ytViews, receita: a.ytReceita, videos: a.ytVideos, status: status.youtube },
    instagram: { posts: a.igPosts, audiencia: a.igSeguidores, visitas: a.igVisitas, engajamento: a.igEngajamento, status: status.instagram },
    metas: detalhe ? metasAno.map(toConvex) : [],
    mesesComKpis: kpis.length,
  };
}

export const alinhamentoAnosQueries = {
  'alinhamento:listAnos': async (req) => {
    const owner = await dono(req);
    const atual = Number(todayStr().slice(0, 4));
    const linhas = await qs('SELECT ano FROM aln_revisoes_ano WHERE owner_email = $1', [owner]);
    const anos = [...new Set([atual, atual - 1, ...linhas.map((l) => Number(l.ano))])].sort((x, y) => y - x);
    const out = await Promise.all(anos.map((ano) => montarAno(owner, ano)));
    return { anos: out };
  },

  'alinhamento:getAno': async (req, args) => {
    const owner = await dono(req);
    const ano = Number(args?.ano) || Number(todayStr().slice(0, 4));
    const [d, metasPlanner] = await Promise.all([
      montarAno(owner, ano, { detalhe: true }),
      metasDoPeriodo(owner, 'anual', `${ano}-01-01`, `${ano}-12-31`).catch(() => []),
    ]);
    return { ...d, metasPlanner };
  },
};

export const alinhamentoAnosMutations = {
  'alinhamento:salvarTemaTrimestre': async (req, args) => {
    const owner = await dono(req);
    const ano = Number(args?.ano);
    const trimestre = Number(args?.trimestre);
    if (!Number.isInteger(ano) || ano < 1 || ano > 9999 || !Number.isInteger(trimestre) || trimestre < 1 || trimestre > 4) {
      throw new Error('Ano ou trimestre inválido');
    }
    const tema = texto(args?.tema, 80);
    if (!tema) throw new Error('Informe o tema do trimestre');
    const patch = { [String(trimestre)]: tema };
    if (args?.papelEstrategico !== undefined) {
      patch[`papel_${trimestre}`] = texto(args.papelEstrategico, 200) || '';
    }
    if (args?.focoDominante !== undefined) {
      patch[`foco_${trimestre}`] = texto(args.focoDominante, 200) || '';
    }
    await q(
      `INSERT INTO aln_revisoes_ano (owner_email, ano, temas_trimestres)
       VALUES ($1, $2, $3::jsonb)
       ON CONFLICT (owner_email, ano) DO UPDATE SET
         temas_trimestres = COALESCE(aln_revisoes_ano.temas_trimestres, '{}'::jsonb) || EXCLUDED.temas_trimestres,
         updated_at = NOW()`,
      [owner, ano, JSON.stringify(patch)]
    );
    return { success: true };
  },
  // { ano, expectativas?, performance?, palavra?, direcionamentoCentral? }
  'alinhamento:salvarAnoRegistro': async (req, args) => {
    const owner = await dono(req);
    const ano = Number(args?.ano) || Number(todayStr().slice(0, 4));
    const exp = args?.expectativas !== undefined ? texto(args.expectativas) : undefined;
    const perf = args?.performance !== undefined ? texto(args.performance) : undefined;
    const palavra = args?.palavra !== undefined ? texto(args.palavra, 80) : undefined;
    const dir = args?.direcionamentoCentral !== undefined ? (texto(args.direcionamentoCentral, 240) || '') : undefined;
    const dirPatch = dir !== undefined ? JSON.stringify({ dir_ano: dir }) : null;
    await q(
      `INSERT INTO aln_revisoes_ano (owner_email, ano, expectativas, performance, palavra, temas_trimestres)
       VALUES ($1, $2, $3, $4, $7, COALESCE($9::jsonb, '{}'::jsonb))
       ON CONFLICT (owner_email, ano) DO UPDATE SET
         expectativas = CASE WHEN $5 THEN EXCLUDED.expectativas ELSE aln_revisoes_ano.expectativas END,
         performance = CASE WHEN $6 THEN EXCLUDED.performance ELSE aln_revisoes_ano.performance END,
         palavra = CASE WHEN $8 THEN EXCLUDED.palavra ELSE aln_revisoes_ano.palavra END,
         temas_trimestres = CASE WHEN $9::jsonb IS NOT NULL THEN COALESCE(aln_revisoes_ano.temas_trimestres, '{}'::jsonb) || $9::jsonb ELSE aln_revisoes_ano.temas_trimestres END,
         updated_at = NOW()`,
      [owner, ano, exp ?? null, perf ?? null, exp !== undefined, perf !== undefined, palavra ?? null, palavra !== undefined, dirPatch]
    );
    return { success: true };
  },
  'alinhamento:salvarMesOdisseia': async (req, args) => {
    const owner = await dono(req);
    const ano = Number(args?.ano);
    const mes = Number(args?.mes);
    if (!Number.isInteger(ano) || ano < 1 || ano > 9999 || !Number.isInteger(mes) || mes < 1 || mes > 12) {
      throw new Error('Ano ou mês inválido');
    }
    const patch = {
      [`mes_${mes}_tema`]: texto(args?.tema, 80) || '',
      [`mes_${mes}_marco`]: texto(args?.marco, 240) || '',
      [`mes_${mes}_revisao`]: texto(args?.revisao, 240) || '',
    };
    await q(
      `INSERT INTO aln_revisoes_ano (owner_email, ano, temas_trimestres)
       VALUES ($1, $2, $3::jsonb)
       ON CONFLICT (owner_email, ano) DO UPDATE SET
         temas_trimestres = COALESCE(aln_revisoes_ano.temas_trimestres, '{}'::jsonb) || EXCLUDED.temas_trimestres,
         updated_at = NOW()`,
      [owner, ano, JSON.stringify(patch)]
    );
    return { success: true };
  },
  'alinhamento:salvarMetaTrimestre': async (req, args) => {
    const owner = await dono(req);
    const ano = Number(args?.ano);
    const trimestre = Number(args?.trimestre);
    const metaId = String(args?.metaId || '').trim();
    if (!Number.isInteger(ano) || ano < 1 || ano > 9999 || !Number.isInteger(trimestre) || trimestre < 1 || trimestre > 4 || !metaId) {
      throw new Error('Dados inválidos para alvo trimestral da meta');
    }
    const patch = {
      [`meta_${metaId}_q${trimestre}`]: texto(args?.alvoTrimestral, 160) || '',
    };
    await q(
      `INSERT INTO aln_revisoes_ano (owner_email, ano, temas_trimestres)
       VALUES ($1, $2, $3::jsonb)
       ON CONFLICT (owner_email, ano) DO UPDATE SET
         temas_trimestres = COALESCE(aln_revisoes_ano.temas_trimestres, '{}'::jsonb) || EXCLUDED.temas_trimestres,
         updated_at = NOW()`,
      [owner, ano, JSON.stringify(patch)]
    );
    return { success: true };
  },
  'alinhamento:salvarSemanaOdisseia': async (req, args) => {
    const owner = await dono(req);
    const ano = Number(args?.ano);
    const semana = Number(args?.semana);
    if (!Number.isInteger(ano) || ano < 1 || ano > 9999 || !Number.isInteger(semana) || semana < 1 || semana > 53) {
      throw new Error('Ano ou semana inválida');
    }
    const patch = {
      [`sem_${semana}_alvo`]: texto(args?.alvo, 160) || '',
    };
    await q(
      `INSERT INTO aln_revisoes_ano (owner_email, ano, temas_trimestres)
       VALUES ($1, $2, $3::jsonb)
       ON CONFLICT (owner_email, ano) DO UPDATE SET
         temas_trimestres = COALESCE(aln_revisoes_ano.temas_trimestres, '{}'::jsonb) || EXCLUDED.temas_trimestres,
         updated_at = NOW()`,
      [owner, ano, JSON.stringify(patch)]
    );
    return { success: true };
  },
};
