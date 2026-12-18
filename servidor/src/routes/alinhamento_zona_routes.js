// ============================================================
// alinhamento_zona_routes.js — Triforce: Zona de Alinhamento (Visão & Valores)
//   Crie o Plano (pilares · sonhos · metas)  → Siga o Plano (hábitos & skills · planos · tarefas vitais)
//   → Revise o Plano (revisão de ciclos · melhorias · insights) → Reforço (volta a ajustar o plano).
// Ciclos de tempo: microciclos (fechamento do dia, revisão semanal) e macrociclos
// (ciclo de 12 semanas com reforço, revisão anual).
// Insights e aprendizados vão para o Segundo Cérebro (app Cérebro) com a tag "insight".
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { todayStr, httpError, requireOwner, optionalDate } from './alinhamento_routes.js';
import { FECHAMENTO_HORA_LIBERACAO, podeFecharDia, sequenciaFechamentos } from './alinhamento_fechamento_regras.js';
import {
  loadRegistros,
  tarefaOut,
  porChave,
  addDaysStr,
  esperadosNaJanela,
  painelMetas,
  semanaPadrao,
  resumoSemana,
  recalcularMetas,
  alinhamentoIdentidadeMutations,
} from './alinhamento_identidade_routes.js';
import { alinhamentoPilarQueries } from './alinhamento_pilar_routes.js';
import { alinhamentoProjetoQueries, alinhamentoProjetoMutations } from './alinhamento_projeto_routes.js';
import { alinhamentoVidaQueries } from './alinhamento_vida_routes.js';
import { cerebroQueries, cerebroMutations } from './cerebro_routes.js';
import { alinhamentoValores } from './alinhamento_valores_routes.js';
import { visoesInfinitasResumo } from './alinhamento_vi_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const texto = (v) => String(v ?? '').trim() || null;
const nota5 = (v) => (v == null || v === '' ? null : Math.min(5, Math.max(1, Math.round(Number(v)))));
const isoDia = (v) => (v == null ? null : typeof v === 'number' ? new Date(v).toISOString().slice(0, 10) : String(v).slice(0, 10));

async function seguro(fn, fallback = null) {
  try {
    return await fn();
  } catch (err) {
    console.warn('[Triforce/Zona] Integração indisponível:', err.message);
    return fallback;
  }
}

// Insight → nota do Segundo Cérebro (tag "insight").
async function salvarInsight(req, textoInsight, origem, extraTags = []) {
  const t = texto(textoInsight);
  if (!t) return;
  await seguro(() =>
    cerebroMutations['cerebro:createNota'](req, {
      texto: t,
      para: 'recurso',
      tags: ['insight', ...extraTags],
      origem: `triforce:${origem}`,
    })
  );
}

const addTarefa = (req, dados) => alinhamentoIdentidadeMutations['alinhamento:addRegistro'](req, { tipo: 'tarefa', ...dados });

// Hábitos esperados × cumpridos numa janela.
function habitosNaJanela(registros, ini, fim) {
  const habitos = registros.tarefa.filter((t) => t.diaria && t.ativo !== false);
  const esperados = habitos.reduce((a, h) => a + esperadosNaJanela(h, ini, fim), 0);
  const cumpridos = registros.checkin.filter((c) => c.dia >= ini && c.dia <= fim).length;
  return { esperados, cumpridos: Math.min(cumpridos, esperados || cumpridos), pct: esperados ? Math.min(100, Math.round((cumpridos / esperados) * 100)) : null };
}

// ── Zona: os 9 blocos do diagrama + ciclos de tempo + próximo passo ──────────

async function montarZona(req, owner, today) {
  const semana = semanaPadrao(today);
  const [pilares, sonhos, registros, metasPainel, execucao, revGeral, fechHoje, melhorias, ciclos, notas, insightsProj, valores] =
    await Promise.all([
      alinhamentoPilarQueries['alinhamento:listPilares'](req, {}),
      q(
        `SELECT id, titulo, objetivo_essencial FROM aln_visions
          WHERE owner_email = $1 AND tipo = 'grande_sonho' AND ativa AND data_conquista IS NULL`,
        [owner]
      ),
      loadRegistros(owner),
      painelMetas(req, owner, today),
      alinhamentoProjetoQueries['alinhamento:painelExecucao'](req, {}),
      q(`SELECT semana::text AS semana FROM aln_reviews WHERE owner_email = $1 ORDER BY semana DESC LIMIT 1`, [owner]),
      q('SELECT dia FROM aln_fechamentos WHERE owner_email = $1 AND dia = $2', [owner, today]),
      q(
        `SELECT COUNT(*)::int AS n FROM aln_project_items i JOIN aln_projects p ON p.id = i.project_id
          WHERE i.owner_email = $1 AND i.tipo = 'melhoria' AND NOT i.concluido AND p.status NOT IN ('concluido','cancelado')`,
        [owner]
      ),
      q(`SELECT id, titulo, inicio::text AS inicio, fim::text AS fim, status FROM aln_ciclos WHERE owner_email = $1 AND status = 'ativo' LIMIT 1`, [owner]),
      seguro(() => cerebroQueries['cerebro:listNotas'](req, {})),
      q(`SELECT COUNT(*)::int AS n FROM aln_project_items WHERE owner_email = $1 AND tipo = 'insight' AND created_at >= $2`, [
        owner,
        addDaysStr(today, -6),
      ]),
      alinhamentoValores(req, owner, today).catch(() => null),
    ]);
  const vi = await visoesInfinitasResumo(owner).catch(() => null);

  const ck = porChave(registros.checkin, 'task_id');
  const habitos = registros.tarefa.filter((t) => t.diaria && t.ativo !== false).map((t) => tarefaOut(req, t, ck, today));
  const programados = habitos.filter((h) => h.habito?.programadoHoje);
  const feitosHoje = programados.filter((h) => h.feitaHoje).length;
  const abertas = registros.tarefa.filter((t) => !t.diaria && !t.feita_em && t.status !== 'cancelado');
  const vital3 = abertas.filter((t) => t.top3).length;
  const atrasadas = abertas.filter((t) => t.data_prevista && t.data_prevista < today).length;
  const metasAbertas = metasPainel.metas.filter((m) => !m.calc.atingida);
  const semAlvo = metasAbertas.filter((m) => !(Number(m.alvo) > 0) && !m.calc.ciclosMenores).length;
  const semPorque = pilares.pilares.filter((p) => !p.porque).length;
  const habAtivas = registros.habilidade.filter((h) => h.status === 'ativa').length;
  const revisaoFeita = (revGeral[0]?.semana || '') >= semana;
  const insightsSemana =
    ((notas?.notas || []).filter((n) => (n.tags || []).includes('insight') && isoDia(n.createdAt) >= addDaysStr(today, -6)).length) +
    insightsProj[0].n;
  const ciclo = ciclos[0] || null;
  const semanaCiclo = ciclo ? Math.min(13, Math.floor((Date.parse(today) - Date.parse(ciclo.inicio)) / (7 * 86400000)) + 1) : null;
  const hora = Number(new Date().toLocaleString('en-US', { timeZone: 'America/Sao_Paulo', hour: 'numeric', hour12: false }));

  const st = (ok, vazio) => (vazio ? 'vazio' : ok ? 'ok' : 'atencao');
  const blocos = [
    {
      etapa: 'crie', chave: 'valores', emoji: '👤', titulo: 'Valores & ID', pergunta: 'Como eu ajo? (Visão · Propósito · Valores)',
      rota: '/alinhamento/governantes', status: st((valores?.score ?? 0) >= 60, !valores?.valores?.length),
      resumo: valores?.valores?.length
        ? `${valores.valores.length} valor(es) · alinhamento ${valores.score ?? '—'}%${valores.alertas.length ? ` · ${valores.alertas.length} alerta(s)` : ''}`
        : 'Defina suas Ideias Governantes e seus valores',
    },
    {
      etapa: 'crie', chave: 'visoes_infinitas', emoji: '👁️', titulo: 'As 3 Visões Infinitas',
      pergunta: 'Legado, experiências de vida e transformação pessoal',
      rota: '/alinhamento/visoes-infinitas', status: st((vi?.score ?? 0) >= 60, !vi?.definidas),
      resumo: vi ? `${vi.definidas}/3 definidas · ${vi.score}% (5 pilares)${vi.sonhosSemVisao ? ` · ${vi.sonhosSemVisao} sonho(s) sem visão` : ''}` : 'Defina suas 3 visões infinitas',
    },
    {
      etapa: 'crie', chave: 'pilares', emoji: '🏠', titulo: 'Pilares da Vida', pergunta: 'O que eu quero preservar?',
      rota: '/alinhamento/pilares', status: st(!semPorque, !pilares.pilares.length),
      resumo: pilares.pilares.length
        ? `${pilares.pilares.length} pilar(es) · equilíbrio ${pilares.vida?.indice ?? '—'}%${semPorque ? ` · ${semPorque} sem "porquê"` : ''}`
        : 'Liste os pilares da sua vida',
    },
    {
      etapa: 'crie', chave: 'sonhos', emoji: '💭', titulo: 'Grandes Sonhos', pergunta: 'O que eu quero conquistar?',
      rota: '/alinhamento/visoes', status: st(sonhos.every((s) => s.objetivo_essencial), !sonhos.length),
      resumo: sonhos.length
        ? `${sonhos.length} sonho(s) ativo(s)${sonhos.filter((s) => !s.objetivo_essencial).length ? ` · ${sonhos.filter((s) => !s.objetivo_essencial).length} sem objetivo essencial` : ''}`
        : 'Identifique seus grandes sonhos',
    },
    {
      etapa: 'crie', chave: 'metas', emoji: '🎯', titulo: 'Metas', pergunta: 'Qual é o plano mensurável?',
      rota: '/alinhamento/metas', status: st(!semAlvo, !metasAbertas.length),
      resumo: metasAbertas.length
        ? `${metasAbertas.length} em andamento · ${metasAbertas.filter((m) => m.foco).length} em foco${semAlvo ? ` · ${semAlvo} sem alvo numérico` : ''}`
        : 'Crie metas mensuráveis',
    },
    {
      etapa: 'siga', chave: 'habitos', emoji: '🧠', titulo: 'Hábitos & Skills', pergunta: 'Qual o meu suporte diário?',
      rota: '/alinhamento/habitos', status: st(!programados.length || feitosHoje === programados.length, !habitos.length && !habAtivas),
      resumo: `${habitos.length} hábito(s) · hoje ${feitosHoje}/${programados.length} · ${habAtivas} habilidade(s) ativa(s)`,
    },
    {
      etapa: 'siga', chave: 'planos', emoji: '📅', titulo: 'Planos de Ação', pergunta: 'Como organizo as tarefas?',
      rota: '/alinhamento/projetos',
      status: st(!execucao.ativos.some((p) => p.parado || !p.proximaAcao), !execucao.ativos.length),
      resumo: execucao.ativos.length
        ? `${execucao.ativos.length} ativo(s) · ${execucao.ativos.filter((p) => p.foco).length} em foco · ${execucao.ativos.filter((p) => p.parado).length} parado(s)`
        : 'Crie seu primeiro plano de ação',
    },
    {
      etapa: 'siga', chave: 'tarefas', emoji: '✅', titulo: 'Tarefas Vitais', pergunta: 'O que precisa ser feito hoje?',
      rota: '/alinhamento/tarefas', status: st(vital3 > 0 && !atrasadas, !abertas.length),
      resumo: `Vital 3: ${vital3}/3 · ${abertas.length} aberta(s) · ${atrasadas} atrasada(s)`,
    },
    {
      etapa: 'revise', chave: 'revisao', emoji: '🔍', titulo: 'Revisão de Ciclos', pergunta: 'O que funcionou? O que melhorar?',
      rota: '/alinhamento/revisar/semana', status: st(revisaoFeita, !revGeral.length),
      resumo: revisaoFeita ? '✅ Revisão da semana feita' : `Revisão da semana pendente${revGeral[0] ? ` · última ${revGeral[0].semana.split('-').reverse().join('/')}` : ''}`,
    },
    {
      etapa: 'revise', chave: 'melhorias', emoji: '🔨', titulo: 'Planeje as Melhorias', pergunta: 'Que tarefas e projetos vão melhorar o plano?',
      rota: '/alinhamento/revisar', status: st(melhorias[0].n === 0, false),
      resumo: melhorias[0].n ? `${melhorias[0].n} melhoria(s) aguardando virar tarefa` : 'Nenhuma melhoria pendente',
    },
    {
      etapa: 'revise', chave: 'insights', emoji: '💡', titulo: 'Capture os Insights', pergunta: 'Aprendizados e ideias',
      rota: '/alinhamento/revisar/insights', status: st(insightsSemana > 0, false),
      resumo: `${insightsSemana} insight(s) nos últimos 7 dias`,
    },
  ];

  // Próximo passo: o primeiro bloco com problema, na ordem Crie → Siga → Revise (+ ciclos de tempo).
  let proximo = blocos.find((b) => b.status === 'vazio') || blocos.find((b) => b.status === 'atencao') || null;
  const fechamentoFeito = !!fechHoje[0];
  if (!proximo && hora >= 18 && !fechamentoFeito) {
    proximo = { titulo: 'Fechar o dia', emoji: '🌙', rota: '/alinhamento/revisar/dia', resumo: 'O que funcionou hoje? Qual o Vital 3 de amanhã?' };
  }

  return {
    hoje: today,
    blocos,
    proximo,
    ciclos: {
      macro: {
        ciclo: ciclo ? { _id: ciclo.id, titulo: ciclo.titulo, semanaAtual: semanaCiclo, fim: ciclo.fim } : null,
        revisaoCicloPendente: !!ciclo && semanaCiclo >= 12,
        revisaoAnoSugerida: today.slice(5, 7) === '12' || today.slice(5, 7) === '01',
      },
      micro: { fechamentoFeito, revisaoSemanaFeita: revisaoFeita, semana },
    },
  };
}

// ── Revisão semanal única ─────────────────────────────────────────────────────

const REV_COLS = `id, semana::text AS semana, vitoria, desalinhamento, foco, nota, ansiedade, estresse, procrastinacao, decisoes_proprias,
  snapshot, created_at, updated_at`;

async function contextoSemana(req, owner, semana, today) {
  const fimSemana = addDaysStr(semana, 6);
  const fim = fimSemana < today ? fimSemana : today;
  const [registros, revRes, vitRes, melhorias, notas, fechs, ids, recon] = await Promise.all([
    loadRegistros(owner),
    q(`SELECT ${REV_COLS} FROM aln_reviews WHERE owner_email = $1 AND identity_id IS NULL AND semana = $2`, [owner, semana]),
    q(`SELECT titulo FROM aln_project_items WHERE owner_email = $1 AND tipo = 'vitoria' AND data BETWEEN $2 AND $3`, [owner, semana, fim]),
    q(
      `SELECT i.id, i.titulo, i.texto, p.id AS project_id, p.titulo AS projeto FROM aln_project_items i
         JOIN aln_projects p ON p.id = i.project_id
        WHERE i.owner_email = $1 AND i.tipo = 'melhoria' AND NOT i.concluido AND p.status NOT IN ('concluido','cancelado')
        ORDER BY i.created_at DESC LIMIT 30`,
      [owner]
    ),
    seguro(() => cerebroQueries['cerebro:listNotas'](req, {})),
    q(
      `SELECT dia::text AS dia, funcionou, melhorar, insight, nota FROM aln_fechamentos
        WHERE owner_email = $1 AND dia BETWEEN $2 AND $3 ORDER BY dia`,
      [owner, semana, fim]
    ),
    q('SELECT id, titulo, icone FROM aln_identities WHERE owner_email = $1 ORDER BY created_at', [owner]),
    // Termômetro dos desejos de reconhecimento (5 Pilares da ID).
    q(
      `SELECT it.id, it.texto, d.titulo AS identidade, d.icone AS identidade_icone, c.nota
         FROM aln_identity_items it JOIN aln_identities d ON d.id = it.identity_id
         LEFT JOIN aln_reconhecimento_checks c ON c.item_id = it.id AND c.semana = $2
        WHERE it.owner_email = $1 AND it.secao = 'reconhecimento' ORDER BY d.created_at, it.created_at`,
      [owner, semana]
    ),
  ]);
  return {
    semana,
    inicio: semana,
    fim,
    resumo: { ...resumoSemana(registros, semana, fim), habitos: habitosNaJanela(registros, semana, fim), vitorias: vitRes.length },
    vitorias: vitRes.map((v) => v.titulo),
    revisao: revRes[0] ? toConvex(revRes[0]) : null,
    melhorias: melhorias.map(toConvex),
    insights: (notas?.notas || [])
      .filter((n) => (n.tags || []).includes('insight') && isoDia(n.createdAt) >= semana && isoDia(n.createdAt) <= fim)
      .map((n) => ({ _id: n._id, texto: n.texto })),
    fechamentos: fechs.map(toConvex),
    identidades: ids.map(toConvex),
    reconhecimentos: recon.map(toConvex),
  };
}

// ── Insights unificados ──────────────────────────────────────────────────────

async function listarInsights(req, owner, desde) {
  const [notas, proj, conq, revs, fechs, ciclos] = await Promise.all([
    seguro(() => cerebroQueries['cerebro:listNotas'](req, {})),
    q(
      `SELECT i.titulo, i.texto, i.created_at, p.id AS project_id, p.titulo AS projeto FROM aln_project_items i
         JOIN aln_projects p ON p.id = i.project_id WHERE i.owner_email = $1 AND i.tipo = 'insight' AND i.created_at >= $2`,
      [owner, desde]
    ),
    q(
      `SELECT id, titulo, o_que_funcionou, data::text AS data FROM aln_achievements
        WHERE owner_email = $1 AND o_que_funcionou IS NOT NULL AND data >= $2`,
      [owner, desde]
    ),
    q(
      `SELECT r.semana::text AS semana, r.vitoria, r.identity_id, i.titulo AS identidade FROM aln_reviews r
         LEFT JOIN aln_identities i ON i.id = r.identity_id
        WHERE r.owner_email = $1 AND r.vitoria IS NOT NULL AND r.semana >= $2`,
      [owner, desde]
    ),
    q(
      `SELECT dia::text AS dia, funcionou, insight FROM aln_fechamentos
        WHERE owner_email = $1 AND dia >= $2 AND (funcionou IS NOT NULL OR insight IS NOT NULL)`,
      [owner, desde]
    ),
    q(`SELECT id, titulo, aprendizados, fim::text AS fim FROM aln_ciclos WHERE owner_email = $1 AND aprendizados IS NOT NULL`, [owner]),
  ]);
  const itens = [
    ...(notas?.notas || [])
      .filter((n) => (n.tags || []).includes('insight') && isoDia(n.createdAt) >= desde)
      .map((n) => ({ origem: 'cerebro', emoji: '🧠', titulo: 'Segundo Cérebro', texto: n.texto, data: isoDia(n.createdAt), notaId: n._id })),
    ...proj.map((p) => ({
      origem: 'projeto', emoji: '📁', titulo: p.projeto, texto: [p.titulo, p.texto].filter(Boolean).join(' — '),
      data: isoDia(p.created_at), rota: `/alinhamento/projetos/${p.project_id}`,
    })),
    ...conq.map((c) => ({ origem: 'conquista', emoji: '🏆', titulo: c.titulo, texto: `O que funcionou: ${c.o_que_funcionou}`, data: c.data })),
    ...revs.map((r) => ({
      origem: 'revisao', emoji: '🔍', titulo: r.identity_id ? `Revisão · ${r.identidade}` : 'Revisão da semana',
      texto: r.identity_id ? r.vitoria : `O que funcionou: ${r.vitoria}`, data: r.semana,
    })),
    ...fechs.flatMap((f) => [
      ...(f.funcionou ? [{ origem: 'dia', emoji: '🌙', titulo: 'Fechamento do dia', texto: `O que funcionou: ${f.funcionou}`, data: f.dia }] : []),
    ]),
    ...ciclos.map((c) => ({
      origem: 'ciclo', emoji: '🗓️', titulo: `Ciclo · ${c.titulo}`, texto: c.aprendizados, data: c.fim, rota: `/alinhamento/ciclos/${c.id}`,
    })),
  ].sort((a, b) => String(b.data).localeCompare(String(a.data)));
  return itens;
}

// ── Revisão anual ─────────────────────────────────────────────────────────────

async function contextoAno(req, owner, ano) {
  const ini = `${ano}-01-01`;
  const fim = `${ano}-12-31`;
  const [registros, rev, vit, ciclos, livros, revSem, insights] = await Promise.all([
    loadRegistros(owner),
    q('SELECT ano, destaques, licoes, palavra, nota, proximo, updated_at FROM aln_revisoes_ano WHERE owner_email = $1 AND ano = $2', [owner, ano]),
    q(`SELECT COUNT(*)::int AS n FROM aln_project_items WHERE owner_email = $1 AND tipo = 'vitoria' AND data BETWEEN $2 AND $3`, [owner, ini, fim]),
    seguro(() => alinhamentoVidaQueries['alinhamento:listCiclos'](req, {}), { ciclos: [] }),
    seguro(() => cerebroQueries['cerebro:listLivros'](req, {})),
    q(
      `SELECT COUNT(*)::int AS n, ROUND(AVG(nota), 1)::float8 AS nota, ROUND(AVG(ansiedade), 1)::float8 AS ansiedade,
              ROUND(AVG(estresse), 1)::float8 AS estresse, ROUND(AVG(procrastinacao), 1)::float8 AS procrastinacao
         FROM aln_reviews WHERE owner_email = $1 AND identity_id IS NULL AND semana BETWEEN $2 AND $3`,
      [owner, ini, fim]
    ),
    listarInsights(req, owner, ini),
  ]);
  const resumo = resumoSemana(registros, ini, fim);
  const hab = habitosNaJanela(registros, ini, fim < todayStr() ? fim : todayStr());
  return {
    ano,
    numeros: {
      ...resumo,
      vitorias: vit[0].n,
      habitosPct: hab.pct,
      habitosCumpridos: hab.cumpridos,
      livrosLidos: (livros?.livros || []).filter((l) => l.anoLeitura === ano && l.lido).length,
      revisoesSemanais: revSem[0].n,
      notaMedia: revSem[0].nota,
      ansiedade: revSem[0].ansiedade,
      estresse: revSem[0].estresse,
      procrastinacao: revSem[0].procrastinacao,
      insights: insights.filter((i) => String(i.data) <= fim).length,
    },
    ciclos: (ciclos?.ciclos || []).filter((c) => String(c.inicio).slice(0, 4) === String(ano) || String(c.fim).slice(0, 4) === String(ano)),
    metasAtingidas: registros.meta.filter((m) => m.atingida_em && m.atingida_em >= ini && m.atingida_em <= fim).map((m) => m.titulo),
    conquistas: registros.conquista.filter((c) => c.data && c.data >= ini && c.data <= fim).map((c) => c.titulo),
    revisao: rev[0] ? toConvex(rev[0]) : null,
  };
}

// ── Queries ──────────────────────────────────────────────────────────────────

export const alinhamentoZonaQueries = {
  'alinhamento:zona': async (req) => {
    const owner = await requireOwner(req);
    return montarZona(req, owner, todayStr());
  },

  'alinhamento:getRevisaoSemana': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    return contextoSemana(req, owner, optionalDate(args?.semana, 'Semana') || semanaPadrao(today), today);
  },

  // Status de fechamento do dia alvo e do dia anterior.
  'alinhamento:statusFechamentoDia': async (req, args) => {
    const owner = await requireOwner(req);
    const targetDia = optionalDate(args?.dia, 'Dia') || todayStr();
    const diaAnterior = addDaysStr(targetDia, -1);
    const [fechHoje, fechAnt, historicoAnterior] = await Promise.all([
      q('SELECT dia::text AS dia, nota, funcionou FROM aln_fechamentos WHERE owner_email = $1 AND dia = $2::date', [owner, targetDia]),
      q('SELECT dia::text AS dia, nota, funcionou FROM aln_fechamentos WHERE owner_email = $1 AND dia = $2::date', [owner, diaAnterior]),
      q('SELECT 1 FROM aln_dias WHERE owner_email = $1 AND dia < $2::date LIMIT 1', [owner, targetDia]),
    ]);
    const temHistorico = historicoAnterior.length > 0;
    const diaAnteriorFechado = !temHistorico || fechAnt.length > 0;
    const hoje = todayStr();
    const recentes = await q(
      `SELECT dia::text AS dia FROM aln_fechamentos WHERE owner_email = $1 ORDER BY dia DESC LIMIT 400`,
      [owner]
    );
    const diasFechados = recentes.map((r) => r.dia);
    const seq = sequenciaFechamentos(diasFechados, hoje);
    const fechadosSet = new Set(diasFechados);
    return {
      dia: targetDia,
      fechado: fechHoje.length > 0,
      diaAnterior,
      diaAnteriorFechado,
      temHistorico,
      fechamentoOntem: fechAnt[0] ? toConvex(fechAnt[0]) : null,
      // Regra das 20h: hoje só fecha depois das 20h (America/Sao_Paulo); dias passados sempre.
      liberadoAgora: podeFecharDia(targetDia, hoje),
      liberaAs: FECHAMENTO_HORA_LIBERACAO,
      sequencia: seq.atual,
      melhorSequencia: seq.melhor,
      ultimos7: [6, 5, 4, 3, 2, 1, 0].map((n) => {
        const d = addDaysStr(hoje, -n);
        return { dia: d, fechado: fechadosSet.has(d) };
      }),
    };
  },

  // Fechamento do dia: o que foi feito, o Vital 3 atual e candidatas para amanhã.
  'alinhamento:getFechamento': async (req, args) => {
    const owner = await requireOwner(req);
    const targetDia = optionalDate(args?.dia, 'Dia') || todayStr();
    const amanha = addDaysStr(targetDia, 1);
    const [fech, registros] = await Promise.all([
      q(
        `SELECT dia::text AS dia, funcionou, melhorar, insight, nota, autonomia, aprendi, contribui FROM aln_fechamentos
          WHERE owner_email = $1 AND dia = $2`,
        [owner, targetDia]
      ),
      loadRegistros(owner),
    ]);
    const ck = porChave(registros.checkin, 'task_id');
    const habitos = registros.tarefa.filter((t) => t.diaria && t.ativo !== false).map((t) => tarefaOut(req, t, ck, targetDia));
    const abertas = registros.tarefa
      .filter((t) => !t.diaria && !t.feita_em && t.status !== 'cancelado')
      .sort((a, b) => Number(!!b.top3) - Number(!!a.top3) || String(a.data_prevista || '9999').localeCompare(String(b.data_prevista || '9999')));
    return {
      hoje: targetDia,
      amanha,
      fechamento: fech[0] ? toConvex(fech[0]) : null,
      feitasHoje: [
        ...registros.tarefa.filter((t) => !t.diaria && t.feita_em === targetDia).map((t) => `${t.vital ? '⚔️' : '✅'} ${t.titulo}`),
        ...habitos.filter((h) => h.feitaHoje).map((h) => `🔁 ${h.titulo}`),
      ],
      habitos: { programados: habitos.filter((h) => h.habito?.programadoHoje).length, feitos: habitos.filter((h) => h.feitaHoje).length },
      // Lista para o usuário conferir/marcar quais hábitos seguiu no dia.
      habitosLista: habitos
        .filter((h) => h.habito?.programadoHoje || h.feitaHoje)
        .map((h) => ({ id: h.id || h._id, titulo: h.titulo, horario: h.horario || null, feito: !!h.feitaHoje }))
        .sort((a, b) => String(a.horario || '99:99').localeCompare(String(b.horario || '99:99'))),
      candidatas: abertas.slice(0, 20).map((t) => ({
        _id: t.id,
        titulo: t.titulo,
        top3: !!t.top3,
        vital: !!t.vital,
        prazo: t.data_prevista || null,
      })),
    };
  },

  // Revisão do ciclo com Reforço: o que decidir sobre metas, projetos, sonhos e pilares.
  'alinhamento:getReforcoCiclo': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const [cicloDet, sonhos, pilares] = await Promise.all([
      alinhamentoVidaQueries['alinhamento:getCiclo'](req, { id: args.cicloId }),
      q(
        `SELECT id, titulo, icone, objetivo_essencial FROM aln_visions
          WHERE owner_email = $1 AND tipo = 'grande_sonho' AND ativa AND data_conquista IS NULL ORDER BY created_at`,
        [owner]
      ),
      alinhamentoPilarQueries['alinhamento:listPilares'](req, {}),
    ]);
    const sugestaoMeta = (m) => (m.calc.atingida ? 'concluir' : m.calc.progresso >= 50 ? 'proximo' : 'ajustar');
    const habilidades = await q(
      `SELECT id, nome, tipo, status FROM aln_skills WHERE owner_email = $1 ORDER BY (status = 'ativa') DESC, nome`,
      [owner]
    );
    const metaIds = cicloDet.metas.map((m) => m._id);
    const processos = metaIds.length
      ? await q(
          `SELECT t.id, t.titulo, t.goal_id,
                  (SELECT COUNT(*)::int FROM aln_task_checkins c WHERE c.task_id = t.id AND c.dia >= $3::date) AS feitos
             FROM aln_tasks t WHERE t.owner_email = $1 AND t.goal_id = ANY($2::uuid[]) AND (t.diaria OR t.feita_em IS NULL)
            ORDER BY t.created_at`,
          [owner, metaIds, cicloDet.ciclo.inicio || today]
        )
      : [];
    return {
      hoje: today,
      ciclo: cicloDet.ciclo,
      semanas: cicloDet.semanas,
      metas: cicloDet.metas.map((m) => ({
        _id: m._id,
        titulo: m.titulo,
        progresso: m.calc.progresso,
        atingida: m.calc.atingida,
        alvo: m.alvo,
        atual: m.calc.valorTotal,
        unidade: m.unidade,
        sugestao: sugestaoMeta(m),
        // Resultado atingido → mantém o processo; senão → muda o processo até atingir.
        processos: processos.filter((p) => p.goal_id === m._id).map((p) => ({ _id: p.id, titulo: p.titulo, feitos: p.feitos })),
        sugestaoProcesso: m.calc.atingida || m.calc.progresso >= 85 ? 'manter' : 'mudar',
      })),
      projetos: cicloDet.projetos,
      sonhos: sonhos.map(toConvex),
      habilidades: habilidades.map(toConvex),
      pilares: pilares.pilares.map((p) => ({
        _id: p._id,
        titulo: p.titulo,
        icone: p.icone,
        equilibrio: p.stats.equilibrioIndice,
        minutosSemana: p.stats.minutosSemana,
        metaSemanalMin: p.metaSemanalMin,
      })),
    };
  },

  'alinhamento:insights': async (req, args) => {
    const owner = await requireOwner(req);
    const dias = Math.min(730, Math.max(7, Number(args?.dias) || 90));
    return { itens: await listarInsights(req, owner, addDaysStr(todayStr(), -dias)) };
  },

  'alinhamento:getRevisaoAno': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const anoPadrao = Number(today.slice(5, 7)) <= 1 ? Number(today.slice(0, 4)) - 1 : Number(today.slice(0, 4));
    const ano = Math.round(Number(args?.ano) || anoPadrao);
    return contextoAno(req, owner, ano);
  },
};

// ── Mutations ────────────────────────────────────────────────────────────────

export const alinhamentoZonaMutations = {
  // { semana?, funcionou, melhorar, nota, ansiedade, estresse, procrastinacao,
  //   insights: [texto], melhorias: [{ titulo, destino: 'tarefa'|'projeto'|'melhoria', projectId? }] }
  'alinhamento:salvarRevisaoSemana': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const semana = optionalDate(args.semana, 'Semana') || semanaPadrao(today);
    const funcionou = texto(args.funcionou);
    const melhorar = texto(args.melhorar);
    const vals = [nota5(args.nota), nota5(args.ansiedade), nota5(args.estresse), nota5(args.procrastinacao), nota5(args.decisoesProprias)];
    const insights = (Array.isArray(args.insights) ? args.insights : []).map(texto).filter(Boolean);
    const melhorias = (Array.isArray(args.melhorias) ? args.melhorias : []).filter((m) => texto(m?.titulo));
    if (!funcionou && !melhorar && vals.every((v) => v == null) && !insights.length && !melhorias.length) {
      throw httpError('Responda ao menos uma pergunta.');
    }
    const ctx = await contextoSemana(req, owner, semana, today);
    await q(
      `INSERT INTO aln_reviews (identity_id, owner_email, semana, vitoria, desalinhamento, nota, ansiedade, estresse, procrastinacao,
         decisoes_proprias, snapshot)
       VALUES (NULL, $1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
       ON CONFLICT (owner_email, semana) WHERE identity_id IS NULL DO UPDATE SET
         vitoria = EXCLUDED.vitoria, desalinhamento = EXCLUDED.desalinhamento, nota = EXCLUDED.nota,
         ansiedade = EXCLUDED.ansiedade, estresse = EXCLUDED.estresse, procrastinacao = EXCLUDED.procrastinacao,
         decisoes_proprias = EXCLUDED.decisoes_proprias, snapshot = EXCLUDED.snapshot, updated_at = NOW()`,
      [owner, semana, funcionou, melhorar, ...vals, JSON.stringify(ctx.resumo)]
    );
    for (const i of insights) await salvarInsight(req, i, 'revisao_semana');
    // Melhorias planejadas viram execução (tarefa, projeto ou melhoria de um projeto).
    const proximaSexta = addDaysStr(addDaysStr(semana, 7), 4);
    let criadas = 0;
    for (const m of melhorias) {
      const titulo = texto(m.titulo);
      if (m.destino === 'projeto') {
        await alinhamentoProjetoMutations['alinhamento:createProjeto'](req, { titulo, tipo: 'plano_acao', status: 'planejado' });
      } else if (m.destino === 'melhoria' && m.projectId) {
        await alinhamentoProjetoMutations['alinhamento:addProjetoItem'](req, { projectId: m.projectId, tipo: 'melhoria', titulo });
      } else {
        await addTarefa(req, {
          titulo,
          vital: true,
          projectId: m.projectId || null,
          dataPrevista: proximaSexta > today ? proximaSexta : addDaysStr(today, 3),
          tipoTarefa: 'tarefa',
        });
      }
      criadas += 1;
    }
    return { success: true, criadas, insights: insights.length };
  },

  // { dia?, funcionou, melhorar, insight, nota, vital3Ids: [], novas: [titulo] }
  'alinhamento:salvarFechamento': async (req, args) => {
    const owner = await requireOwner(req);
    const today = optionalDate(args?.dia, 'Dia') || todayStr();
    const amanha = addDaysStr(today, 1);
    if (!podeFecharDia(today, todayStr())) {
      throw httpError(
        today > todayStr()
          ? 'Não é possível fechar um dia futuro.'
          : `O fechamento de hoje abre às ${FECHAMENTO_HORA_LIBERACAO}h.`
      );
    }
    const ids = (Array.isArray(args.vital3Ids) ? args.vital3Ids : []).filter(Boolean);
    const novas = (Array.isArray(args.novas) ? args.novas : []).map(texto).filter(Boolean);
    if (ids.length + novas.length > 3) throw httpError('O Vital 3 de amanhã tem no máximo 3 tarefas.');
    await q(
      `INSERT INTO aln_fechamentos (owner_email, dia, funcionou, melhorar, insight, nota, autonomia, aprendi, contribui)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)
       ON CONFLICT (owner_email, dia) DO UPDATE SET funcionou = EXCLUDED.funcionou, melhorar = EXCLUDED.melhorar,
         insight = EXCLUDED.insight, nota = EXCLUDED.nota, autonomia = EXCLUDED.autonomia, aprendi = EXCLUDED.aprendi,
         contribui = EXCLUDED.contribui, updated_at = NOW()`,
      [owner, today, texto(args.funcionou), texto(args.melhorar), texto(args.insight), nota5(args.nota),
        args.autonomia == null ? null : !!args.autonomia, args.aprendi == null ? null : !!args.aprendi,
        args.contribui == null ? null : !!args.contribui]
    );
    if (texto(args.insight)) await salvarInsight(req, args.insight, 'fechamento_dia', ['diario']);
    // Vital 3 de amanhã: só as escolhidas ficam marcadas (abertas), com prazo até amanhã.
    if (args.vital3Ids !== undefined || novas.length) {
      await q(
        `UPDATE aln_tasks SET top3 = FALSE
          WHERE owner_email = $1 AND top3 AND feita_em IS NULL AND NOT diaria AND NOT (id = ANY($2::uuid[]))`,
        [owner, ids]
      );
      if (ids.length) {
        await q(
          `UPDATE aln_tasks SET top3 = TRUE,
             data_prevista = CASE WHEN data_prevista IS NULL OR data_prevista < $3 THEN $3::date ELSE data_prevista END
           WHERE owner_email = $1 AND id = ANY($2::uuid[]) AND feita_em IS NULL`,
          [owner, ids, amanha]
        );
      }
      for (const titulo of novas) await addTarefa(req, { titulo, vital: true, top3: true, dataPrevista: amanha });
    }
    return { success: true };
  },

  // Reforço do ciclo: aplica as decisões, encerra o ciclo e (opcional) cria o próximo levando o que continua.
  // { cicloId, metas: [{id, acao: concluir|proximo|ajustar|descartar, novoAlvo?}], projetos: [{id, acao: proximo|concluir|pausar}],
  //   sonhos: [{id, acao: manter|pausar|nao}], pilares: [{id, metaSemanalMin}], proximoCiclo?: {titulo, visao} }
  'alinhamento:aplicarReforco': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const cic = await q(`SELECT id, titulo, fim::text AS fim, status FROM aln_ciclos WHERE id = $1 AND owner_email = $2`, [args.cicloId, owner]);
    if (!cic[0]) throw httpError('Ciclo não encontrado.', 404);
    const c = cic[0];
    const naoMotivo = `Decidido na revisão do ciclo "${c.titulo}"`;

    // Próximo ciclo (antes, para receber o que continua).
    let novoId = null;
    if (args.proximoCiclo && texto(args.proximoCiclo.titulo)) {
      const inicio = addDaysStr(c.fim, 1) > today ? addDaysStr(c.fim, 1) : today;
      await q(`UPDATE aln_ciclos SET status = 'encerrado', updated_at = NOW() WHERE id = $1`, [c.id]);
      const r = await q(
        `INSERT INTO aln_ciclos (owner_email, titulo, inicio, fim, visao) VALUES ($1, $2, $3, $4, $5) RETURNING id`,
        [owner, texto(args.proximoCiclo.titulo), inicio, addDaysStr(inicio, 90), texto(args.proximoCiclo.visao)]
      );
      novoId = r[0].id;
    }

    const resumo = { metas: {}, projetos: {}, sonhos: {}, pilares: 0 };
    const conta = (grupo, acao) => (resumo[grupo][acao] = (resumo[grupo][acao] || 0) + 1);
    for (const m of Array.isArray(args.metas) ? args.metas : []) {
      const meta = (await q('SELECT id, titulo FROM aln_goals WHERE id = $1 AND owner_email = $2', [m.id, owner]))[0];
      if (!meta) continue;
      if (m.processo === 'manter' || m.processo === 'mudar') {
        await q('UPDATE aln_goals SET processo = $1 WHERE id = $2', [m.processo, meta.id]);
        resumo.processos = resumo.processos || { manter: 0, mudar: 0 };
        resumo.processos[m.processo] += 1;
        if (m.processo === 'mudar' && m.acao !== 'concluir' && m.acao !== 'descartar') {
          await q(
            `INSERT INTO aln_tasks (owner_email, identity_id, titulo, vital, diaria, data_prevista, goal_id, primeiro_passo)
             SELECT $1, g.identity_id, $2, TRUE, FALSE, $3::date, g.id, $5 FROM aln_goals g WHERE g.id = $4`,
            [
              owner,
              `🔧 Redesenhar o processo: ${meta.titulo}`,
              today,
              meta.id,
              'Liste os hábitos desta meta e troque/simplifique 1 deles (gatilho, versão mini ou elemento mais difícil).',
            ]
          );
        }
      }
      if (m.acao === 'concluir') {
        await q('UPDATE aln_goals SET atingida_em = COALESCE(atingida_em, $1::date), foco = FALSE WHERE id = $2', [today, meta.id]);
      } else if (m.acao === 'proximo' || m.acao === 'ajustar') {
        const alvo = m.acao === 'ajustar' && m.novoAlvo != null && m.novoAlvo !== '' ? Number(m.novoAlvo) : null;
        await q('UPDATE aln_goals SET ciclo_id = $1, alvo = COALESCE($2, alvo) WHERE id = $3', [novoId, Number.isFinite(alvo) ? alvo : null, meta.id]);
      } else if (m.acao === 'descartar') {
        await q('UPDATE aln_goals SET ciclo_id = NULL, foco = FALSE WHERE id = $1', [meta.id]);
        await q('INSERT INTO aln_lista_nao (owner_email, texto, motivo) VALUES ($1, $2, $3)', [owner, `Meta: ${meta.titulo}`, naoMotivo]);
      } else continue;
      conta('metas', m.acao);
    }
    for (const p of Array.isArray(args.projetos) ? args.projetos : []) {
      if (p.acao === 'proximo') await q('UPDATE aln_projects SET ciclo_id = $1 WHERE id = $2 AND owner_email = $3', [novoId, p.id, owner]);
      else if (p.acao === 'concluir') {
        await q(
          `UPDATE aln_projects SET status = 'concluido', conclusao = COALESCE(conclusao, $1::date), foco = FALSE WHERE id = $2 AND owner_email = $3`,
          [today, p.id, owner]
        );
      } else if (p.acao === 'pausar') {
        await q(`UPDATE aln_projects SET status = 'pausado', foco = FALSE, ciclo_id = NULL WHERE id = $1 AND owner_email = $2`, [p.id, owner]);
      } else continue;
      conta('projetos', p.acao);
    }
    for (const s of Array.isArray(args.sonhos) ? args.sonhos : []) {
      if (s.acao !== 'pausar' && s.acao !== 'nao') continue;
      const v = (await q('SELECT id, titulo FROM aln_visions WHERE id = $1 AND owner_email = $2', [s.id, owner]))[0];
      if (!v) continue;
      await q('UPDATE aln_visions SET ativa = FALSE, updated_at = NOW() WHERE id = $1', [v.id]);
      if (s.acao === 'nao') await q('INSERT INTO aln_lista_nao (owner_email, texto, motivo) VALUES ($1, $2, $3)', [owner, `Sonho: ${v.titulo}`, naoMotivo]);
      conta('sonhos', s.acao);
    }
    for (const p of Array.isArray(args.pilares) ? args.pilares : []) {
      if (p.metaSemanalMin === undefined) continue;
      const min = p.metaSemanalMin == null || p.metaSemanalMin === '' ? null : Math.max(0, Math.round(Number(p.metaSemanalMin)));
      await q('UPDATE aln_pillars SET meta_semanal_min = $1, updated_at = NOW() WHERE id = $2 AND owner_email = $3', [min, p.id, owner]);
      resumo.pilares += 1;
    }
    await recalcularMetas(owner);
    if (args.habilidadeDestravou || args.habilidadeFaltou) {
      const dono = async (id) =>
        id ? (await q('SELECT id FROM aln_skills WHERE id = $1 AND owner_email = $2', [id, owner]))[0]?.id || null : null;
      const destravou = await dono(args.habilidadeDestravou);
      const faltou = await dono(args.habilidadeFaltou);
      await q('UPDATE aln_ciclos SET skill_destravou = $1, skill_faltou = $2 WHERE id = $3', [destravou, faltou, c.id]);
      // A habilidade que faltou vira foco de aprendizado no próximo ciclo.
      if (faltou) await q(`UPDATE aln_skills SET status = 'ativa' WHERE id = $1`, [faltou]);
    }
    if (args.carreiraAlinhada != null) {
      await q('UPDATE aln_ciclos SET carreira_alinhada = $1 WHERE id = $2', [nota5(args.carreiraAlinhada), c.id]);
    }
    await q(`UPDATE aln_ciclos SET status = 'encerrado', reforco = $1, updated_at = NOW() WHERE id = $2`, [
      JSON.stringify({ ...resumo, em: today, proximoCicloId: novoId }),
      c.id,
    ]);
    if (texto(args.aprendizado)) await salvarInsight(req, args.aprendizado, 'revisao_ciclo', ['ciclo']);
    return { success: true, proximoCicloId: novoId, resumo };
  },

  'alinhamento:salvarRevisaoAno': async (req, args) => {
    const owner = await requireOwner(req);
    const ano = Math.round(Number(args.ano));
    if (!(ano >= 2000 && ano <= 2200)) throw httpError('Ano inválido.');
    await q(
      `INSERT INTO aln_revisoes_ano (owner_email, ano, destaques, licoes, palavra, nota, proximo) VALUES ($1,$2,$3,$4,$5,$6,$7)
       ON CONFLICT (owner_email, ano) DO UPDATE SET destaques = EXCLUDED.destaques, licoes = EXCLUDED.licoes,
         palavra = EXCLUDED.palavra, nota = EXCLUDED.nota, proximo = EXCLUDED.proximo, updated_at = NOW()`,
      [owner, ano, texto(args.destaques), texto(args.licoes), texto(args.palavra)?.slice(0, 60) ?? null, nota5(args.nota), texto(args.proximo)]
    );
    if (texto(args.licoes)) await salvarInsight(req, args.licoes, 'revisao_ano', [`ano-${ano}`]);
    return { success: true };
  },
};
