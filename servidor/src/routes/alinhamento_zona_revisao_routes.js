// ============================================================
// alinhamento_zona_revisao_routes.js — Triforce: Zona de Revisão de Ciclos 🔁
//   Microciclos: 1 Diário (10 min) · 2 Semanal (2–3 h) · 3 Mensal (3–5 h)
//   Macrociclos: 4 Trimestral / 12 semanas (2–3 h) · 5 Anual (10–20 h)
//   Ciclos de feedback, planejamento e replanejamento (Ciclo de Resultados) para desenvolver visão sistêmica,
//   domínio do gerenciamento do tempo e priorização.
// ============================================================
import { getConfig } from './alinhamento_config_routes.js';
import { alinhamentoPool } from '../db_alinhamento.js';
import { requireOwner, httpError, todayStr } from './alinhamento_routes.js';
import { addDaysStr } from './alinhamento_identidade_routes.js';
import { alinhamentoResultadosQueries } from './alinhamento_resultados_routes.js';
import { segundaDe } from './alinhamento_semana_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const qs = (sql, params) => q(sql, params).catch(() => []);
const pct = (a, b) => (b ? Math.round((a / b) * 100) : null);
const semaforo = (p) => (p == null ? '⚪' : p >= 80 ? '🟢' : p >= 50 ? '🟡' : '🔴');
const media = (xs) => {
  const v = xs.filter((x) => x != null);
  return v.length ? Math.round(v.reduce((a, b) => a + b, 0) / v.length) : null;
};

// Ciclos de revisão (duração recomendada em minutos e vezes por mês, para o "orçamento" de tempo de revisão).
export const CICLOS_REVISAO = [
  { nivel: 'dia', grupo: 'micro', n: 1, emoji: '📒', titulo: 'Diário', duracao: '10 min', minutos: 10, porMes: 30,
    descricao: 'Analise como foi seu foco no dia, reflita se algo te tirou do foco e planeje melhorias para amanhã. Reflita também sobre seu sono e sua energia e como melhorar amanhã.',
    lembrete: '🧠 É o que você faz diariamente que constrói a pessoa que você vai se tornar. Plante sementes todos os dias, cuide delas, aproveite as oportunidades, viva a experiência 🌱' },
  { nivel: 'semana', grupo: 'micro', n: 2, emoji: '🗓', titulo: 'Planner Semanal', duracao: '2–3 h', minutos: 150, porMes: 4.3,
    descricao: 'Revise como tem gastado seu tempo nos últimos dias, veja se avançou nos seus objetivos com base nas tarefas vitais, gerencie as tarefas recorrentes da semana e replaneje.',
    lembrete: '✨ O segredo do resultado é uma ótima preparação: planeje sua semana com extrema intencionalidade e propósito.' },
  { nivel: 'mes', grupo: 'micro', n: 3, emoji: '📅', titulo: 'Planner Mensal', duracao: '3–5 h', minutos: 240, porMes: 1,
    descricao: 'O mês é um ótimo ciclo para reflexões, análise de KPIs, pequenos reajustes de rotina, planejamento de metas e realinhamento da identidade pessoal. Tire pelo menos 3 h por mês para refletir sobre os pilares da vida e a sua jornada.',
    lembrete: '✨ O segredo do resultado é uma ótima preparação: planeje o seu mês com extrema intencionalidade e propósito.' },
  { nivel: 'trimestre', grupo: 'macro', n: 4, emoji: '🎯', titulo: 'Planner Trimestral (12 semanas)', duracao: '2–3 h', minutos: 150, porMes: 1 / 3,
    descricao: 'A revisão de 12 semanas é mais rápida que a mensal: foca no planejamento dos planos de ação e numa breve revisão de KPIs e metas focadas em resultados.',
    lembrete: '✨ O segredo do resultado é uma ótima preparação: planeje o trimestre com extrema intencionalidade e propósito.' },
  { nivel: 'ano', grupo: 'macro', n: 5, emoji: '🧭', titulo: 'Planner Anual', duracao: '10–20 h', minutos: 900, porMes: 1 / 12,
    descricao: 'A revisão mais profunda: além dos KPIs e metas, avalie seu comprometimento como um todo, sua evolução como pessoa, sua nova identidade pessoal, as mudanças significativas e os momentos especiais que viveu.',
    lembrete: '✨ O segredo do resultado é uma ótima preparação: planeje o ano com extrema intencionalidade e propósito.' },
];
const NIVEIS = CICLOS_REVISAO.map((c) => c.nivel);
const CHAVE_MIN = { dia: 'revDiaMin', semana: 'revSemanaMin', mes: 'revMesMin', trimestre: 'revTrimestreMin', ano: 'revAnoMin' };
const duracao = (m) => (m < 60 ? `${m} min` : `${Math.round((m / 60) * 10) / 10} h`.replace('.', ','));
function ciclosComConfig(cfg) {
  return CICLOS_REVISAO.map((c) => {
    const m = cfg?.[CHAVE_MIN[c.nivel]];
    return m && m !== c.minutos ? { ...c, minutos: m, duracao: duracao(m) } : c;
  });
}

const schemaReady = (async () => {
  try {
    await alinhamentoPool.query(`
      CREATE TABLE IF NOT EXISTS aln_revisoes_log (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        nivel VARCHAR(12) NOT NULL,
        dia DATE NOT NULL DEFAULT CURRENT_DATE,
        minutos INTEGER NOT NULL,
        nota TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_revisoes_log ON aln_revisoes_log(owner_email, dia DESC);
    `);
  } catch (err) {
    console.error('[Alinhamento] Erro ao criar Zona de Revisão:', err.message);
  }
})();

export const alinhamentoZonaRevisaoQueries = {
  'alinhamento:zonaRevisao': async (req, args) => {
    await schemaReady;
    const owner = await requireOwner(req);
    const cfg = await getConfig(owner);
    const CICLOS = ciclosComConfig(cfg);
    const today = todayStr();
    const de7 = addDaysStr(today, -6);
    const mes = `${today.slice(0, 7)}-01`;
    const base = await alinhamentoResultadosQueries['alinhamento:ciclosResultados'](req, args).catch(() => null);
    const [dias, semanas, meses, ciclos, anos, logMes, blocos, execDias, vitFeitas, centrais] = await Promise.all([
      qs(
        `SELECT d::date::text AS dia, f.nota, f.funcionou, e.nota_performance, e.passos
           FROM generate_series($2::date, $3::date, '1 day') d
           LEFT JOIN aln_fechamentos f ON f.owner_email = $1 AND f.dia = d::date
           LEFT JOIN aln_execucao_dia e ON e.owner_email = $1 AND e.dia = d::date
          ORDER BY d DESC`,
        [owner, de7, today]
      ),
      qs(
        `SELECT s.inicio::text AS inicio, s.foco_semana, s.concluida_em, s.planejado_em, r.nota
           FROM aln_semanas s LEFT JOIN aln_reviews r ON r.owner_email = s.owner_email AND r.semana = s.inicio AND r.identity_id IS NULL
          WHERE s.owner_email = $1 AND s.inicio <= $2::date ORDER BY s.inicio DESC LIMIT 6`,
        [owner, addDaysStr(segundaDe(today), 7)]
      ),
      qs(`SELECT mes::text AS mes, foco, nota, revisado_em FROM aln_revisoes_mes WHERE owner_email = $1 AND mes <= $2::date ORDER BY mes DESC LIMIT 6`, [owner, addDaysStr(mes, 40)]),
      qs(`SELECT id, titulo, inicio::text AS inicio, fim::text AS fim, status, nota FROM aln_ciclos WHERE owner_email = $1 ORDER BY inicio DESC LIMIT 4`, [owner]),
      qs(`SELECT ano, palavra, nota, updated_at FROM aln_revisoes_ano WHERE owner_email = $1 ORDER BY ano DESC LIMIT 3`, [owner]),
      qs(`SELECT nivel, COALESCE(SUM(minutos), 0)::int AS minutos, COUNT(*)::int AS vezes FROM aln_revisoes_log WHERE owner_email = $1 AND dia >= $2::date GROUP BY nivel`, [owner, mes]),
      qs(`SELECT protegido FROM aln_blocos WHERE owner_email = $1 AND dia >= $2::date AND fim IS NOT NULL`, [owner, de7]),
      qs(`SELECT vitais FROM aln_execucao_dia WHERE owner_email = $1 AND dia >= $2::date`, [owner, de7]),
      qs(`SELECT id FROM aln_tasks WHERE owner_email = $1 AND feita_em >= $2::date`, [owner, de7]),
      qs(
        `SELECT t.feita_em IS NOT NULL AS entregue, (SELECT COUNT(*) FROM aln_blocos_semana b WHERE b.owner_email = s.owner_email AND b.semana_inicio = s.inicio AND b.camada = 'central')::int AS blocos,
                (SELECT COUNT(*) FROM aln_blocos_semana b WHERE b.owner_email = s.owner_email AND b.semana_inicio = s.inicio AND b.camada = 'central' AND b.feito)::int AS feitos
           FROM aln_semanas s LEFT JOIN aln_tasks t ON t.id = s.tarefa_central_id WHERE s.owner_email = $1 AND s.inicio = $2`,
        [owner, segundaDe(today)]
      ),
    ]);

    // ── Indicadores ──
    // Visão sistêmica: revisões em dia na pilha + elos da cascata íntegros.
    const pilha = base?.pilha || [];
    const emDia = pilha.filter((p) => !p.pendente).length;
    const elos = (base?.alertas || []).length;
    const visao = pilha.length ? Math.round(pct(emDia, pilha.length) * 0.5 + Math.max(0, 100 - elos * 15) * 0.5) : null;
    // Gerenciamento do tempo: blocos protegidos (7 dias) + tempo investido em revisão vs recomendado no mês.
    const prot = blocos.filter((b) => b.protegido === 'sim').length + blocos.filter((b) => b.protegido === 'parcial').length * 0.5;
    const pctBlocos = blocos.length ? Math.round((prot / blocos.length) * 100) : null;
    const diaMes = Number(today.slice(8, 10));
    const minutosRevisao = logMes.reduce((a, l) => a + l.minutos, 0);
    const esperadoAteHoje = Math.round(CICLOS.reduce((a, c) => a + c.minutos * c.porMes, 0) * (diaMes / 30));
    const pctRevisao = esperadoAteHoje ? Math.min(100, pct(minutosRevisao, esperadoAteHoje)) : null;
    const tempo = media([pctBlocos, pctRevisao]);
    // Priorização: Vital 3 vencidas (7 dias) + blocos da Tarefa Central na semana.
    const planejadasVit = execDias.reduce((a, d) => a + (d.vitais?.length || 0), 0);
    const feitasIds = new Set(vitFeitas.map((t) => t.id));
    const vencidasVit = execDias.reduce((a, d) => a + (d.vitais || []).filter((id) => feitasIds.has(id)).length, 0);
    const c = centrais[0];
    const pctCentral = c ? (c.entregue ? 100 : pct(c.feitos, c.blocos)) : null;
    const priorizacao = media([pct(vencidasVit, planejadasVit), pctCentral]);

    const indicadores = [
      { chave: 'visao', emoji: '🧠', titulo: 'Visão sistêmica', valor: visao,
        detalhe: `${emDia}/${pilha.length} ciclos em dia · ${elos} elo(s) quebrado(s) na cascata` },
      { chave: 'tempo', emoji: '⏱', titulo: 'Gerenciamento do tempo', valor: tempo,
        detalhe: `blocos protegidos ${pctBlocos ?? '—'}% · revisão ${minutosRevisao} de ${esperadoAteHoje} min no mês` },
      { chave: 'priorizacao', emoji: '🎯', titulo: 'Priorização', valor: priorizacao,
        detalhe: `Vital 3 ${vencidasVit}/${planejadasVit} em 7 dias · Tarefa Central ${pctCentral ?? '—'}%` },
    ].map((i) => ({ ...i, status: i.valor == null ? '⚪' : semaforo(i.valor) }));

    // ── Ciclos com status, histórico e atalhos ──
    const nivelPilha = (n) => pilha.find((p) => p.nivel === n) || null;
    const ano = Number(today.slice(0, 4));
    const segunda = segundaDe(today);
    const historico = {
      dia: dias.map((d) => ({ titulo: `${d.dia.slice(8, 10)}/${d.dia.slice(5, 7)}`, rota: '/alinhamento/dias', feito: d.nota != null,
        detalhe: [d.nota != null ? `⭐ ${d.nota}` : 'sem fechamento', d.nota_performance != null ? `performance ${d.nota_performance}/10` : null, `${d.passos?.length || 0}/6 passos`].filter(Boolean).join(' · ') })),
      semana: semanas.map((s) => ({ titulo: `Semana ${s.inicio.slice(8, 10)}/${s.inicio.slice(5, 7)}`, rota: `/alinhamento/semanas/${s.inicio}`, feito: !!(s.concluida_em || s.nota != null),
        detalhe: [s.foco_semana ? `👁 ${s.foco_semana}` : null, s.nota != null ? `⭐ ${s.nota}` : null, s.planejado_em ? 'planejada' : null].filter(Boolean).join(' · ') })),
      mes: meses.map((m) => ({ titulo: m.mes.slice(0, 7).split('-').reverse().join('/'), rota: `/alinhamento/resultados/mes?mes=${m.mes}`, feito: !!m.revisado_em,
        detalhe: [m.foco ? `🎯 ${m.foco}` : null, m.nota != null ? `⭐ ${m.nota}` : null].filter(Boolean).join(' · ') })),
      trimestre: ciclos.map((ci) => ({ titulo: ci.titulo, rota: `/alinhamento/trimestre/revisao?ciclo=${ci.id}`, feito: ci.nota != null,
        detalhe: `${ci.inicio.slice(8, 10)}/${ci.inicio.slice(5, 7)} → ${ci.fim.slice(8, 10)}/${ci.fim.slice(5, 7)}${ci.status === 'ativo' ? ' · ativo' : ''}${ci.nota != null ? ` · ⭐ ${ci.nota}` : ''}` })),
      ano: anos.map((a) => ({ titulo: `${a.ano}`, rota: `/alinhamento/anos/${a.ano}`, feito: a.nota != null,
        detalhe: [a.palavra ? `“${a.palavra}”` : null, a.nota != null ? `⭐ ${a.nota}` : null].filter(Boolean).join(' · ') })),
    };
    const acoes = {
      dia: [{ titulo: '💤 Dias (sono e energia)', rota: '/alinhamento/dias' }],
      semana: [{ titulo: '🗓 Revisar a semana', rota: `/alinhamento/semanas/${segunda}` }, { titulo: '🎯 Planejar (camadas)', rota: '/alinhamento/semana?semana=proxima' }, { titulo: '📝 Formulário', rota: '/alinhamento/revisar/semana' }],
      mes: [{ titulo: '📅 Revisar o mês', rota: '/alinhamento/resultados/mes' }, { titulo: '🏛 Pilares', rota: '/alinhamento/mapa' }, { titulo: '🎯 Metas', rota: '/alinhamento/metas-planner' }],
      trimestre: [{ titulo: '🎯 Revisão trimestral', rota: '/alinhamento/trimestre/revisao' }, { titulo: '📅 Planejar 12 semanas', rota: '/alinhamento/trimestre' }, { titulo: '⚡ Planos de ação', rota: '/alinhamento/planner' }],
      ano: [{ titulo: '🧭 Revisar o ano', rota: `/alinhamento/anos/${ano}` }, { titulo: '📝 Formulário anual', rota: `/alinhamento/revisar/ano?ano=${ano}` }, { titulo: '👤 ID pessoal', rota: '/alinhamento/ids' }],
    };
    const ciclosOut = CICLOS.map((ci) => {
      const p = nivelPilha(ci.nivel);
      const l = logMes.find((x) => x.nivel === ci.nivel);
      return {
        ...ci,
        status: p ? (p.revisado ? '✅ em dia' : p.pendente ? '⏰ revisão pendente' : '○ ainda não é hora') : '—',
        pendente: !!p?.pendente,
        revisado: !!p?.revisado,
        periodo: p?.periodo || null,
        resumo: p?.resumo || [],
        execucao: p?.execucao ?? null,
        tempoMes: { minutos: l?.minutos || 0, vezes: l?.vezes || 0, recomendado: Math.round(ci.minutos * ci.porMes) },
        historico: historico[ci.nivel] || [],
        acoes: acoes[ci.nivel] || [],
      };
    });

    return {
      hoje: today,
      indicadores,
      ciclos: ciclosOut,
      etapas: base?.etapas || [],
      etapaAtual: base?.etapaAtual || null,
      lembretes: base?.lembretes || [],
      cascata: base?.cascata || [],
      alertas: base?.alertas || [],
      refinamentos: base?.refinamentos || null,
      tempoRevisao: { minutos: minutosRevisao, esperadoAteHoje, pct: pctRevisao },
    };
  },
};

export const alinhamentoZonaRevisaoMutations = {
  // Registra o tempo investido numa revisão (domínio do tempo). { nivel, minutos, nota? }
  'alinhamento:registrarTempoRevisao': async (req, args) => {
    await schemaReady;
    const owner = await requireOwner(req);
    if (!NIVEIS.includes(args?.nivel)) throw httpError('Ciclo inválido.');
    const min = Math.round(Number(args.minutos));
    if (!(min > 0 && min <= 1440)) throw httpError('Informe os minutos (1 a 1440).');
    await q('INSERT INTO aln_revisoes_log (owner_email, nivel, minutos, nota) VALUES ($1,$2,$3,$4)', [
      owner,
      args.nivel,
      min,
      args.nota ? String(args.nota).slice(0, 500) : null,
    ]);
    return { success: true };
  },
};

