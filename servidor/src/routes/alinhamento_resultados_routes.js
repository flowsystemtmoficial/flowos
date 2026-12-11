// ============================================================
// alinhamento_resultados_routes.js — Triforce: Ciclos de Revisão & Ciclo de Resultados 🎯
//   Pilha de revisões: Anos 🧭 · Trimestres 🎯 (= ciclo de 12 semanas) → Foco em Planejamento
//                      Meses 📅 · Semanas 🗓 · Dias 🌞                    → Foco em Execução
//   Feedback de progresso ↑ (o micro alimenta o macro) e Feedback de resultado ↓ (o macro guia o micro).
//   Ciclo de Resultados: 1 Planejamento → 2 Execução → 3 Revisão da Execução → 4 Refinamento dos Processos → (1).
//   Todos os dados de execução vão para as revisões; os refinamentos voltam para o próximo planejamento.
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { requireOwner, httpError, todayStr, optionalDate } from './alinhamento_routes.js';
import { addDaysStr, semanaPadrao } from './alinhamento_identidade_routes.js';
import { segundaDe } from './alinhamento_semana_routes.js';
import { projetosFocoSemana, aderenciaCiclo } from './alinhamento_trimestre_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const qs = (sql, params) => q(sql, params).catch(() => []);
const texto = (v, max = 5000) => {
  if (v === undefined || v === null) return null;
  const s = String(v).trim();
  return s ? s.slice(0, max) : null;
};
const UUID = /^[0-9a-f-]{36}$/i;
const pct = (a, b) => (b ? Math.round((a / b) * 100) : null);
const media = (xs) => {
  const v = xs.filter((x) => x != null).map(Number);
  return v.length ? Math.round((v.reduce((a, b) => a + b, 0) / v.length) * 10) / 10 : null;
};

export const TIPOS_REFINAMENTO = ['kaizen', 'habito', 'regra', 'padrao'];
export const STATUS_REFINAMENTO = ['novo', 'aceito', 'aplicado', 'descartado'];
const MESES = ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];

const schemaReady = (async () => {
  try {
    for (let i = 0; i < 30; i++) {
      const t = await alinhamentoPool.query("SELECT to_regclass('aln_tasks') AS t");
      if (t.rows[0].t) break;
      await new Promise((r) => setTimeout(r, 500));
    }
    await alinhamentoPool.query(`
      CREATE TABLE IF NOT EXISTS aln_revisoes_mes (
        owner_email VARCHAR(255) NOT NULL,
        mes DATE NOT NULL,
        foco TEXT,
        foco_meta_id UUID,
        funcionou TEXT,
        nao_funcionou TEXT,
        ajuste TEXT,
        foco_proximo TEXT,
        nota SMALLINT,
        revisado_em TIMESTAMPTZ,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW(),
        PRIMARY KEY (owner_email, mes)
      );
      CREATE TABLE IF NOT EXISTS aln_refinamentos (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        origem VARCHAR(20) NOT NULL,
        origem_ref VARCHAR(80) NOT NULL,
        texto TEXT NOT NULL,
        tipo VARCHAR(10),
        status VARCHAR(12) NOT NULL DEFAULT 'novo',
        dia DATE NOT NULL DEFAULT CURRENT_DATE,
        aplicado_em DATE,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE UNIQUE INDEX IF NOT EXISTS uq_aln_refinamentos_origem ON aln_refinamentos(owner_email, origem, origem_ref);
    `);
  } catch (err) {
    console.error('[Alinhamento] Erro ao criar Ciclo de Resultados:', err.message);
  }
})();

async function dono(req) {
  await schemaReady;
  return requireOwner(req);
}

const inicioMes = (dia) => `${dia.slice(0, 7)}-01`;
function fimMes(mes) {
  const [y, m] = mes.split('-').map(Number);
  return new Date(Date.UTC(y, m, 0)).toISOString().slice(0, 10);
}
const proximoMes = (mes) => addDaysStr(fimMes(mes), 1);
const mesAnterior = (mes) => inicioMes(addDaysStr(mes, -1));
const nomeMes = (mes) => `${MESES[Number(mes.slice(5, 7)) - 1]} ${mes.slice(0, 4)}`;

// Execução de um período: tarefas planejadas (com data) concluídas.
async function execucao(owner, de, ate) {
  const r = (
    await qs(
      `SELECT COUNT(*)::int AS total, COUNT(*) FILTER (WHERE feita_em IS NOT NULL)::int AS feitas FROM aln_tasks
        WHERE owner_email = $1 AND COALESCE(diaria, FALSE) = FALSE AND COALESCE(status, '') <> 'cancelado'
          AND COALESCE(data_prevista, data_inicio) BETWEEN $2::date AND $3::date`,
      [owner, de, ate]
    )
  )[0] || { total: 0, feitas: 0 };
  return { ...r, pct: pct(r.feitas, r.total) };
}

// ── Refinamentos: coleta automática das fontes de aprendizado ──
async function sincronizarRefinamentos(owner) {
  const de = addDaysStr(todayStr(), -45);
  const ins = (origem, ref, txt, dia) =>
    qs(
      `INSERT INTO aln_refinamentos (owner_email, origem, origem_ref, texto, dia) VALUES ($1,$2,$3,$4,COALESCE($5::date, CURRENT_DATE))
       ON CONFLICT (owner_email, origem, origem_ref) DO NOTHING`,
      [owner, origem, String(ref), String(txt).slice(0, 2000), dia || null]
    );
  const [fech, retros, pdcas, kaizens, reviews, ciclos] = await Promise.all([
    qs(`SELECT dia::text AS dia, melhorar FROM aln_fechamentos WHERE owner_email = $1 AND dia >= $2::date AND COALESCE(melhorar, '') <> ''`, [owner, de]),
    qs(
      `SELECT id, retro_acao, COALESCE(data_fim, data)::text AS dia FROM aln_project_items
        WHERE owner_email = $1 AND tipo = 'sprint' AND COALESCE(retro_acao, '') <> '' AND created_at >= $2::date`,
      [owner, de]
    ),
    qs(`SELECT id, aprendizado, concluido_em::text AS dia FROM aln_pdca WHERE owner_email = $1 AND fase = 'feito' AND COALESCE(aprendizado, '') <> ''`, [owner]),
    qs(`SELECT id, titulo, contramedida, data::text AS dia FROM aln_kaizens WHERE owner_email = $1 AND status = 'ideia'`, [owner]),
    qs(`SELECT semana::text AS semana, ajuste, desalinhamento FROM aln_reviews WHERE owner_email = $1 AND semana >= $2::date`, [owner, de]),
    qs(`SELECT id, aprendizados, fim::text AS dia FROM aln_ciclos WHERE owner_email = $1 AND COALESCE(aprendizados, '') <> ''`, [owner]),
  ]);
  await Promise.all([
    ...fech.map((f) => ins('fechamento', f.dia, f.melhorar, f.dia)),
    ...retros.map((r) => ins('retro', r.id, r.retro_acao, r.dia)),
    ...pdcas.map((p) => ins('pdca', p.id, p.aprendizado, p.dia)),
    ...kaizens.map((k) => ins('kaizen', k.id, k.contramedida ? `${k.titulo} → ${k.contramedida}` : k.titulo, k.dia)),
    ...reviews.filter((r) => r.ajuste || r.desalinhamento).map((r) => ins('revisao_semana', r.semana, r.ajuste || r.desalinhamento, r.semana)),
    ...ciclos.map((c) => ins('ciclo', c.id, c.aprendizados, c.dia)),
  ]);
}

const ORIGENS = {
  fechamento: '🌙 Fechamento do dia',
  retro: '🏃 Retrospectiva',
  pdca: '🔄 PDCA',
  kaizen: '🏭 Kaizen',
  revisao_semana: '🗓 Revisão semanal',
  revisao_mes: '📅 Revisão mensal',
  ciclo: '🎯 Trimestre',
  manual: '✍️ Manual',
};

// ── Revisão mensal: consolidação automática ──
export async function consolidarMes(owner, mes) {
  const fim = fimMes(mes);
  const today = todayStr();
  const ate = fim < today ? fim : today;
  const semanas = [];
  for (let s = segundaDe(mes); s <= fim; s = addDaysStr(s, 7)) semanas.push(s);
  const [execMes, porSemana, reviews, centrais, blocos, dias, fechs, kaizens, nnHab, nnCk, metas, refin] = await Promise.all([
    execucao(owner, mes, ate),
    Promise.all(semanas.map((s) => execucao(owner, s, addDaysStr(s, 6)).then((e) => ({ inicio: s, ...e })))),
    qs(`SELECT semana::text AS semana, nota, estresse, ansiedade FROM aln_reviews WHERE owner_email = $1 AND semana BETWEEN $2::date AND $3::date`, [owner, addDaysStr(mes, -6), fim]),
    qs(
      `SELECT s.inicio::text AS inicio, t.titulo, t.feita_em IS NOT NULL AS entregue FROM aln_semanas s JOIN aln_tasks t ON t.id = s.tarefa_central_id
        WHERE s.owner_email = $1 AND s.inicio BETWEEN $2::date AND $3::date ORDER BY s.inicio`,
      [owner, addDaysStr(mes, -6), fim]
    ),
    qs(`SELECT protegido, minutos FROM aln_blocos WHERE owner_email = $1 AND dia BETWEEN $2::date AND $3::date AND fim IS NOT NULL`, [owner, mes, fim]),
    qs(
      `SELECT dia::text AS dia, nota_performance, estresse_manha, estresse_noite, ansiedade_manha, ansiedade_noite, passos FROM aln_execucao_dia
        WHERE owner_email = $1 AND dia BETWEEN $2::date AND $3::date ORDER BY dia`,
      [owner, mes, fim]
    ),
    qs(`SELECT dia::text AS dia, funcionou, nota FROM aln_fechamentos WHERE owner_email = $1 AND dia BETWEEN $2::date AND $3::date ORDER BY dia DESC`, [owner, mes, fim]),
    qs(
      `SELECT COUNT(*)::int AS n, COALESCE(SUM(minutos_ganhos), 0)::int AS min FROM aln_kaizens
        WHERE owner_email = $1 AND status IN ('implementado','padronizado') AND updated_at::date BETWEEN $2::date AND $3::date`,
      [owner, mes, fim]
    ),
    qs(`SELECT id, dias_fixos FROM aln_tasks WHERE owner_email = $1 AND diaria AND nao_negociavel AND COALESCE(ativo, TRUE)`, [owner]),
    qs(
      `SELECT c.task_id, COUNT(*)::int AS n FROM aln_task_checkins c JOIN aln_tasks t ON t.id = c.task_id
        WHERE c.owner_email = $1 AND t.nao_negociavel AND c.dia BETWEEN $2::date AND $3::date GROUP BY c.task_id`,
      [owner, mes, ate]
    ),
    qs(`SELECT id, titulo, progresso FROM aln_goals WHERE owner_email = $1 AND foco AND atingida_em IS NULL`, [owner]),
    qs(`SELECT COUNT(*) FILTER (WHERE status = 'aplicado')::int AS aplicados, COUNT(*)::int AS total FROM aln_refinamentos WHERE owner_email = $1 AND dia BETWEEN $2::date AND $3::date`, [owner, mes, fim]),
  ]);
  // Não negociáveis: esperados = dias fixos (padrão seg–sex) até hoje no mês.
  let nnEsperados = 0;
  for (const h of nnHab) {
    const fixos = new Set(String(h.dias_fixos || '0,1,2,3,4').split(',').filter(Boolean).map(Number));
    for (let d = mes; d <= ate; d = addDaysStr(d, 1)) {
      const dow = (new Date(`${d}T12:00:00Z`).getUTCDay() + 6) % 7;
      if (fixos.has(dow)) nnEsperados += 1;
    }
  }
  const nnFeitos = nnCk.reduce((a, c) => a + c.n, 0);
  const metade = addDaysStr(mes, 14);
  const prot = blocos.filter((b) => b.protegido === 'sim').length + blocos.filter((b) => b.protegido === 'parcial').length * 0.5;
  return {
    mes,
    titulo: nomeMes(mes),
    semanas: porSemana.map((s) => ({ ...s, nota: reviews.find((r) => r.semana === s.inicio)?.nota ?? null })),
    execucao: execMes,
    naoNegociaveis: { feitos: nnFeitos, esperados: nnEsperados, pct: pct(nnFeitos, nnEsperados) },
    centrais: { total: centrais.length, entregues: centrais.filter((c) => c.entregue).length, lista: centrais },
    blocos: { total: blocos.length, protegidosPct: blocos.length ? Math.round((prot / blocos.length) * 100) : null, horas: Math.round(blocos.reduce((a, b) => a + (b.minutos || 0), 0) / 6) / 10 },
    performance: media(dias.map((d) => d.nota_performance)),
    notaDias: media(fechs.map((f) => f.nota)),
    notaSemanas: media(reviews.map((r) => r.nota)),
    estresse: { inicio: media(dias.filter((d) => d.dia < metade).map((d) => d.estresse_noite ?? d.estresse_manha)), fim: media(dias.filter((d) => d.dia >= metade).map((d) => d.estresse_noite ?? d.estresse_manha)) },
    ansiedade: { inicio: media(dias.filter((d) => d.dia < metade).map((d) => d.ansiedade_noite ?? d.ansiedade_manha)), fim: media(dias.filter((d) => d.dia >= metade).map((d) => d.ansiedade_noite ?? d.ansiedade_manha)) },
    diasCompletos: dias.filter((d) => (d.passos?.length || 0) >= 5).length,
    vitorias: fechs.filter((f) => f.funcionou).slice(0, 12).map((f) => ({ dia: f.dia, texto: f.funcionou })),
    kaizens: kaizens[0] || { n: 0, min: 0 },
    metas: metas.map(toConvex),
    refinamentos: refin[0] || { aplicados: 0, total: 0 },
  };
}

export const alinhamentoResultadosQueries = {
  'alinhamento:ciclosResultados': async (req) => {
    const owner = await dono(req);
    const today = todayStr();
    const mes = inicioMes(today);
    const ano = Number(today.slice(0, 4));
    const segunda = segundaDe(today);
    const semRev = semanaPadrao(today);
    await sincronizarRefinamentos(owner).catch(() => null);
    const [fechHoje, ultFech, execHoje, revSemana, ultRevSemana, revMes, revMesAnt, ciclo, revAno, semana, vital3, metasAnuais, refin, refinAceitos] = await Promise.all([
      qs('SELECT nota FROM aln_fechamentos WHERE owner_email = $1 AND dia = $2', [owner, today]),
      qs('SELECT MAX(dia)::text AS d FROM aln_fechamentos WHERE owner_email = $1', [owner]),
      qs('SELECT passos FROM aln_execucao_dia WHERE owner_email = $1 AND dia = $2', [owner, today]),
      qs('SELECT nota FROM aln_reviews WHERE owner_email = $1 AND semana = $2 AND identity_id IS NULL', [owner, semRev]),
      qs('SELECT MAX(semana)::text AS d FROM aln_reviews WHERE owner_email = $1', [owner]),
      qs('SELECT foco, foco_meta_id, nota, revisado_em FROM aln_revisoes_mes WHERE owner_email = $1 AND mes = $2', [owner, mes]),
      qs('SELECT nota, revisado_em FROM aln_revisoes_mes WHERE owner_email = $1 AND mes = $2', [owner, mesAnterior(mes)]),
      qs(
        `SELECT id, titulo, inicio::text AS inicio, fim::text AS fim, nota, revisao FROM aln_ciclos
          WHERE owner_email = $1 AND status = 'ativo' ORDER BY inicio DESC LIMIT 1`,
        [owner]
      ),
      qs('SELECT nota, updated_at FROM aln_revisoes_ano WHERE owner_email = $1 AND ano = $2', [owner, ano]),
      qs(
        `SELECT s.tarefa_central_id, s.planejado_em, t.titulo, t.goal_id, g.titulo AS meta FROM aln_semanas s
           LEFT JOIN aln_tasks t ON t.id = s.tarefa_central_id LEFT JOIN aln_goals g ON g.id = t.goal_id
          WHERE s.owner_email = $1 AND s.inicio = $2`,
        [owner, segunda]
      ),
      qs(`SELECT id, titulo, goal_id, camada_semana FROM aln_tasks WHERE owner_email = $1 AND top3 AND feita_em IS NULL AND COALESCE(status,'') <> 'cancelado'`, [owner]),
      qs(
        `SELECT id, titulo, progresso, ciclo_id FROM aln_goals WHERE owner_email = $1 AND atingida_em IS NULL
           AND (ciclo IS NULL OR ciclo IN ('anual','semestral')) ORDER BY foco DESC, created_at DESC LIMIT 6`,
        [owner]
      ),
      qs(`SELECT status, COUNT(*)::int AS n FROM aln_refinamentos WHERE owner_email = $1 GROUP BY status`, [owner]),
      qs(`SELECT COUNT(*)::int AS n FROM aln_refinamentos WHERE owner_email = $1 AND status = 'aceito'`, [owner]),
    ]);
    const c = ciclo[0] || null;
    const metasTri = c ? await qs(`SELECT id, titulo, progresso, parent_id FROM aln_goals WHERE owner_email = $1 AND ciclo_id = $2 AND atingida_em IS NULL`, [owner, c.id]) : [];
    const [focoTri, aderencia] = await Promise.all([
      projetosFocoSemana(owner, today).catch(() => ({ projetos: [] })),
      c ? aderenciaCiclo(owner, c).catch(() => null) : Promise.resolve(null),
    ]);
    const focoMeta = revMes[0]?.foco_meta_id ? (await qs('SELECT id, titulo FROM aln_goals WHERE id = $1', [revMes[0].foco_meta_id]))[0] : null;

    // ── Feedback de progresso ↑ (execução por nível, com o período anterior para tendência) ──
    const semAnt = addDaysStr(segunda, -7);
    const [eDia, eDiaAnt, eSem, eSemAnt, eMes, eMesAnt, eTri, eAno] = await Promise.all([
      execucao(owner, today, today),
      execucao(owner, addDaysStr(today, -1), addDaysStr(today, -1)),
      execucao(owner, segunda, addDaysStr(segunda, 6)),
      execucao(owner, semAnt, addDaysStr(semAnt, 6)),
      execucao(owner, mes, fimMes(mes)),
      execucao(owner, mesAnterior(mes), fimMes(mesAnterior(mes))),
      c ? execucao(owner, c.inicio, c.fim < today ? c.fim : today) : Promise.resolve(null),
      execucao(owner, `${ano}-01-01`, today),
    ]);
    const passosHoje = execHoje[0]?.passos?.length || 0;
    const semTri = c ? Math.min(12, Math.floor((Date.parse(today) - Date.parse(c.inicio)) / 86400000 / 7) + 1) : null;
    const progressoAno = metasAnuais.length ? Math.round(metasAnuais.reduce((a, m) => a + (m.progresso || 0), 0) / metasAnuais.length) : null;

    const dow = (new Date(`${today}T12:00:00Z`).getUTCDay() + 6) % 7;
    const diaMes = Number(today.slice(8, 10));
    const diasNoMes = Number(fimMes(mes).slice(8, 10));
    const pilha = [
      {
        nivel: 'ano', emoji: '🧭', titulo: 'Anos', foco: 'planejamento', periodo: String(ano),
        revisado: !!revAno[0], nota: revAno[0]?.nota ?? null, rota: `/alinhamento/anos/${ano}`,
        pendente: !revAno[0] && (today.slice(5) >= '12-15'),
        resumo: [`${metasAnuais.length} meta(s) anual(is)`, progressoAno != null ? `progresso médio ${progressoAno}%` : null, eAno.pct != null ? `execução no ano ${eAno.pct}%` : null].filter(Boolean),
        execucao: eAno.pct, anterior: null,
      },
      {
        nivel: 'trimestre', emoji: '🎯', titulo: 'Trimestres', foco: 'planejamento', periodo: c ? `${c.titulo} · semana ${semTri}/12` : 'sem ciclo ativo',
        revisado: !!(c && (c.nota || c.revisao)), nota: c?.nota ?? null, rota: c ? '/alinhamento/trimestre' : '/alinhamento/ciclos',
        pendente: !c || (c.fim <= addDaysStr(today, 7) && !c.nota),
        resumo: c
          ? [`${metasTri.length} meta(s) do trimestre`, eTri?.pct != null ? `execução ${eTri.pct}%` : null, aderencia?.pct != null ? `aderência ao plano ${aderencia.pct}%` : null].filter(Boolean)
          : ['Crie um ciclo de 12 semanas'],
        execucao: eTri?.pct ?? null, anterior: null,
      },
      {
        nivel: 'mes', emoji: '📅', titulo: 'Meses', foco: 'execucao', periodo: nomeMes(mes),
        revisado: !!revMes[0]?.revisado_em, nota: revMes[0]?.nota ?? null, rota: '/alinhamento/resultados/mes',
        pendente: (diaMes >= diasNoMes - 2 && !revMes[0]?.revisado_em) || (diaMes <= 5 && !revMesAnt[0]?.revisado_em),
        resumo: [revMes[0]?.foco ? `foco: ${revMes[0].foco}` : 'sem foco do mês', eMes.pct != null ? `execução ${eMes.pct}%` : null].filter(Boolean),
        execucao: eMes.pct, anterior: eMesAnt.pct,
      },
      {
        nivel: 'semana', emoji: '🗓', titulo: 'Semanas', foco: 'execucao', periodo: `semana de ${segunda.slice(8, 10)}/${segunda.slice(5, 7)}`,
        revisado: !!revSemana[0], nota: revSemana[0]?.nota ?? null, rota: `/alinhamento/semanas/${semRev}`,
        pendente: !revSemana[0] && (dow >= 4 || dow <= 1),
        resumo: [semana[0]?.titulo ? `central: ${semana[0].titulo}` : 'sem tarefa central', semana[0]?.planejado_em ? 'planejada' : 'não planejada', eSem.pct != null ? `execução ${eSem.pct}%` : null].filter(Boolean),
        execucao: eSem.pct, anterior: eSemAnt.pct, ultima: ultRevSemana[0]?.d || null,
      },
      {
        nivel: 'dia', emoji: '🌞', titulo: 'Dias', foco: 'execucao', periodo: 'hoje',
        revisado: !!fechHoje[0], nota: fechHoje[0]?.nota ?? null, rota: '/alinhamento/acao',
        pendente: !fechHoje[0],
        resumo: [`${passosHoje}/6 passos vitais`, eDia.total ? `${eDia.feitas}/${eDia.total} planejadas feitas` : null].filter(Boolean),
        execucao: eDia.pct, anterior: eDiaAnt.pct, ultima: ultFech[0]?.d || null,
      },
    ];

    // ── Feedback de resultado ↓ (cascata) ──
    const central = semana[0] || null;
    const metasTriIds = new Set(metasTri.map((m) => m.id));
    const alertas = [];
    if (!metasAnuais.length) alertas.push('🧭 Nenhuma meta anual: o ano não dá direção aos trimestres.');
    if (c && !metasTri.length) alertas.push('🎯 O trimestre (ciclo) não tem metas ligadas.');
    if (!c) alertas.push('🎯 Sem ciclo de 12 semanas ativo: crie o trimestre.');
    if (c && !(focoTri.projetos || []).length) alertas.push('✅ Nenhum projeto com foco nesta semana no Planejamento Trimestral.');
    if (!revMes[0]?.foco) alertas.push('📅 O mês não tem foco definido (defina na revisão mensal).');
    if (!central?.tarefa_central_id) alertas.push('🗓 A semana não tem Tarefa Central.');
    else if (!central.goal_id) alertas.push('🗓 A Tarefa Central não está ligada a nenhuma meta.');
    else if (metasTri.length && !metasTriIds.has(central.goal_id)) alertas.push('🗓 A Tarefa Central não serve a uma meta do trimestre.');
    if (!vital3.length) alertas.push('🌞 O Vital 3 de hoje está vazio.');
    else if (central?.tarefa_central_id && !vital3.some((v) => v.id === central.tarefa_central_id || (central.goal_id && v.goal_id === central.goal_id)))
      alertas.push('🌞 Nenhuma batalha do Vital 3 avança a Tarefa Central da semana.');
    const cascata = [
      { nivel: 'ano', emoji: '🧭', titulo: 'Metas anuais', itens: metasAnuais.map((m) => `${m.titulo} · ${m.progresso || 0}%`) },
      { nivel: 'trimestre', emoji: '🎯', titulo: 'Metas do trimestre', itens: metasTri.map((m) => `${m.titulo} · ${m.progresso || 0}%`) },
      { nivel: 'trimestre', emoji: '✅', titulo: 'Projetos em foco nesta semana', itens: (focoTri.projetos || []).map((p) => `${p.icone || '✅'} ${p.titulo}`) },
      { nivel: 'mes', emoji: '📅', titulo: 'Foco do mês', itens: [revMes[0]?.foco, focoMeta ? `🎯 ${focoMeta.titulo}` : null].filter(Boolean) },
      { nivel: 'semana', emoji: '🏆', titulo: 'Tarefa Central', itens: central?.titulo ? [`${central.titulo}${central.meta ? ` → ${central.meta}` : ''}`] : [] },
      { nivel: 'dia', emoji: '⚔️', titulo: 'Vital 3 de hoje', itens: vital3.map((v) => v.titulo) },
    ];

    // ── Ciclo de Resultados: etapa atual ──
    const contagem = Object.fromEntries(refin.map((r) => [r.status, r.n]));
    const pendencias = pilha.filter((p) => p.pendente && p.nivel !== 'dia').length;
    const etapas = [
      { n: 1, chave: 'planejamento', emoji: '🎯', titulo: 'Planejamento do Plano de Ação', ok: !!central?.planejado_em && !!c,
        detalhe: central?.planejado_em ? 'semana planejada' : 'planeje a semana pelas camadas', rota: '/alinhamento/semana' },
      { n: 2, chave: 'execucao', emoji: '✅', titulo: 'Execução do Plano de Ação', ok: passosHoje >= 3,
        detalhe: `${passosHoje}/6 passos hoje`, rota: '/alinhamento/acao' },
      { n: 3, chave: 'revisao', emoji: '🔍', titulo: 'Revisão da Execução', ok: pendencias === 0 && !!fechHoje[0],
        detalhe: pendencias ? `${pendencias} revisão(ões) pendente(s)` : fechHoje[0] ? 'em dia' : 'feche o dia', rota: '/alinhamento/resultados' },
      { n: 4, chave: 'refinamento', emoji: '📈', titulo: 'Refinamento dos Processos', ok: !(contagem.novo > 0),
        detalhe: `${contagem.novo || 0} novo(s) · ${refinAceitos[0]?.n || 0} a aplicar · ${contagem.aplicado || 0} aplicado(s)`, rota: '/alinhamento/resultados/refinamentos' },
    ];
    const atual = !etapas[0].ok ? 'planejamento' : !etapas[1].ok && !fechHoje[0] ? 'execucao' : !etapas[2].ok ? 'revisao' : !etapas[3].ok ? 'refinamento' : 'execucao';

    // ── Cadência ──
    const lembretes = [];
    if (!fechHoje[0]) lembretes.push({ emoji: '🌙', texto: 'Feche o dia: vitórias, o que melhorar e o Vital 3 de amanhã.', rota: '/alinhamento/acao' });
    if (pilha[3].pendente) lembretes.push({ emoji: '🗓', texto: 'Revise a semana e planeje a próxima pelas camadas.', rota: '/alinhamento/revisar/semana' });
    if (pilha[2].pendente) lembretes.push({ emoji: '📅', texto: diaMes <= 5 ? 'Revise o mês que passou e defina o foco deste mês.' : 'O mês está acabando: faça a revisão mensal.', rota: diaMes <= 5 ? `/alinhamento/resultados/mes?mes=${mesAnterior(mes)}` : '/alinhamento/resultados/mes' });
    if (pilha[1].pendente) lembretes.push({ emoji: '🎯', texto: c ? 'O trimestre está terminando: revise o ciclo e reforce o plano.' : 'Crie o ciclo de 12 semanas (trimestre).', rota: pilha[1].rota });
    if (pilha[0].pendente) lembretes.push({ emoji: '🧭', texto: 'Fim de ano: faça a revisão anual.', rota: pilha[0].rota });

    return {
      hoje: today,
      pilha,
      cascata,
      alertas,
      etapas,
      etapaAtual: atual,
      lembretes,
      refinamentos: { novos: contagem.novo || 0, aceitos: refinAceitos[0]?.n || 0, aplicados: contagem.aplicado || 0 },
    };
  },

  // { mes?: 'YYYY-MM-01' } — consolidação automática + o que já foi escrito.
  'alinhamento:revisaoMes': async (req, args) => {
    const owner = await dono(req);
    const mes = inicioMes(optionalDate(args?.mes, 'Mês') || todayStr());
    const [dados, row, metas] = await Promise.all([
      consolidarMes(owner, mes),
      qs(
        `SELECT foco, foco_meta_id, funcionou, nao_funcionou, ajuste, foco_proximo, nota, revisado_em FROM aln_revisoes_mes
          WHERE owner_email = $1 AND mes = $2`,
        [owner, mes]
      ),
      qs(`SELECT id, titulo FROM aln_goals WHERE owner_email = $1 AND atingida_em IS NULL ORDER BY foco DESC, created_at DESC LIMIT 20`, [owner]),
    ]);
    return { ...dados, revisao: row[0] ? toConvex(row[0]) : null, opcoesMetas: metas.map(toConvex), proximo: proximoMes(mes), anterior: mesAnterior(mes) };
  },

  'alinhamento:refinamentos': async (req) => {
    const owner = await dono(req);
    await sincronizarRefinamentos(owner).catch(() => null);
    const rows = await q(
      `SELECT id, origem, texto, tipo, status, dia::text AS dia, aplicado_em::text AS aplicado_em FROM aln_refinamentos
        WHERE owner_email = $1 AND (status <> 'descartado' OR updated_at > NOW() - INTERVAL '14 days')
        ORDER BY CASE status WHEN 'novo' THEN 0 WHEN 'aceito' THEN 1 WHEN 'aplicado' THEN 2 ELSE 3 END, dia DESC LIMIT 200`,
      [owner]
    );
    return { refinamentos: rows.map((r) => ({ ...toConvex(r), origemLabel: ORIGENS[r.origem] || r.origem })), origens: ORIGENS };
  },
};

export const alinhamentoResultadosMutations = {
  'alinhamento:salvarRevisaoMes': async (req, args) => {
    const owner = await dono(req);
    const mes = inicioMes(optionalDate(args?.mes, 'Mês') || todayStr());
    const nota = args.nota == null ? null : Math.max(1, Math.min(5, Math.round(Number(args.nota))));
    const meta = args.focoMetaId && UUID.test(String(args.focoMetaId)) ? String(args.focoMetaId) : null;
    await q(
      `INSERT INTO aln_revisoes_mes (owner_email, mes, funcionou, nao_funcionou, ajuste, foco_proximo, nota, revisado_em)
       VALUES ($1,$2,$3,$4,$5,$6,$7,NOW())
       ON CONFLICT (owner_email, mes) DO UPDATE SET funcionou = EXCLUDED.funcionou, nao_funcionou = EXCLUDED.nao_funcionou,
         ajuste = EXCLUDED.ajuste, foco_proximo = EXCLUDED.foco_proximo, nota = EXCLUDED.nota, revisado_em = NOW(), updated_at = NOW()`,
      [owner, mes, texto(args.funcionou), texto(args.naoFuncionou), texto(args.ajuste), texto(args.focoProximo), nota]
    );
    // Foco do próximo mês (feedback de resultado ↓).
    if (texto(args.focoProximo) || meta) {
      await q(
        `INSERT INTO aln_revisoes_mes (owner_email, mes, foco, foco_meta_id) VALUES ($1,$2,$3,$4)
         ON CONFLICT (owner_email, mes) DO UPDATE SET foco = COALESCE(EXCLUDED.foco, aln_revisoes_mes.foco),
           foco_meta_id = COALESCE(EXCLUDED.foco_meta_id, aln_revisoes_mes.foco_meta_id), updated_at = NOW()`,
        [owner, proximoMes(mes), texto(args.focoProximo), meta]
      );
    }
    if (texto(args.ajuste)) {
      await q(
        `INSERT INTO aln_refinamentos (owner_email, origem, origem_ref, texto) VALUES ($1, 'revisao_mes', $2, $3)
         ON CONFLICT (owner_email, origem, origem_ref) DO UPDATE SET texto = EXCLUDED.texto, updated_at = NOW()`,
        [owner, mes, texto(args.ajuste)]
      );
    }
    return { success: true };
  },

  // Foco do mês atual direto (sem esperar a revisão do mês anterior).
  'alinhamento:definirFocoMes': async (req, args) => {
    const owner = await dono(req);
    const mes = inicioMes(optionalDate(args?.mes, 'Mês') || todayStr());
    const meta = args.focoMetaId && UUID.test(String(args.focoMetaId)) ? String(args.focoMetaId) : null;
    await q(
      `INSERT INTO aln_revisoes_mes (owner_email, mes, foco, foco_meta_id) VALUES ($1,$2,$3,$4)
       ON CONFLICT (owner_email, mes) DO UPDATE SET foco = EXCLUDED.foco, foco_meta_id = EXCLUDED.foco_meta_id, updated_at = NOW()`,
      [owner, mes, texto(args.foco), meta]
    );
    return { success: true };
  },

  'alinhamento:novoRefinamento': async (req, args) => {
    const owner = await dono(req);
    const t = texto(args?.texto, 2000);
    if (!t) throw httpError('Descreva o refinamento.');
    await q(`INSERT INTO aln_refinamentos (owner_email, origem, origem_ref, texto, status) VALUES ($1, 'manual', gen_random_uuid()::text, $2, 'novo')`, [owner, t]);
    return { success: true };
  },

  // { id, status?, tipo?, texto? } — aceitar como kaizen cria o kaizen; aplicado marca a data.
  'alinhamento:decidirRefinamento': async (req, args) => {
    const owner = await dono(req);
    const r = (await q('SELECT id, origem, origem_ref, texto, tipo FROM aln_refinamentos WHERE id = $1 AND owner_email = $2', [args?.id, owner]))[0];
    if (!r) throw httpError('Refinamento não encontrado.', 404);
    const status = STATUS_REFINAMENTO.includes(args.status) ? args.status : null;
    const tipo = TIPOS_REFINAMENTO.includes(args.tipo) ? args.tipo : r.tipo;
    await q(
      `UPDATE aln_refinamentos SET status = COALESCE($1, status), tipo = $2, texto = COALESCE($3, texto),
         aplicado_em = CASE WHEN $1 = 'aplicado' THEN CURRENT_DATE ELSE aplicado_em END, updated_at = NOW() WHERE id = $4`,
      [status, tipo, texto(args.texto, 2000), r.id]
    );
    if (status === 'aceito' && tipo === 'kaizen' && r.origem !== 'kaizen') {
      await qs(`INSERT INTO aln_kaizens (owner_email, titulo, contramedida, status) VALUES ($1, $2, $3, 'testando')`, [owner, r.texto.slice(0, 255), r.texto]);
    }
    if (r.origem === 'kaizen' && status === 'aplicado') {
      await qs(`UPDATE aln_kaizens SET status = 'implementado', updated_at = NOW() WHERE id = $1 AND owner_email = $2`, [r.origem_ref, owner]);
    }
    if (r.origem === 'kaizen' && status === 'aceito') {
      await qs(`UPDATE aln_kaizens SET status = 'testando', updated_at = NOW() WHERE id = $1 AND owner_email = $2`, [r.origem_ref, owner]);
    }
    return { success: true };
  },
};
