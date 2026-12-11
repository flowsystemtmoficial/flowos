// ============================================================
// alinhamento_comece_routes.js — Triforce: 🚀 Comece aqui (onboarding guiado)
//   Checklist em 3 fases (Dia 1 · Semana 1 · Mês 1). Cada passo é marcado sozinho quando o dado existe
//   (ex.: "3 metas criadas"), leva direto à tela certa e explica o porquê. Ao concluir Dia 1 + Semana 1
//   (ou ao ocultar), o app passa a abrir na Zona de Ação.
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { cerebroPool } from '../db_cerebro.js';
import { requireOwner } from './alinhamento_routes.js';

const n = (sql, params) =>
  alinhamentoPool
    .query(sql, params)
    .then((r) => Number(r.rows[0]?.n) || 0)
    .catch(() => 0);

const schemaReady = (async () => {
  try {
    await alinhamentoPool.query(`
      CREATE TABLE IF NOT EXISTS aln_onboarding (
        owner_email VARCHAR(255) PRIMARY KEY,
        oculto BOOLEAN NOT NULL DEFAULT FALSE,
        iniciado_em TIMESTAMPTZ DEFAULT NOW(),
        concluido_em TIMESTAMPTZ
      );
    `);
  } catch (err) {
    console.error('[Alinhamento] Erro ao criar onboarding:', err.message);
  }
})();

export const alinhamentoComeceQueries = {
  'alinhamento:comeceAqui': async (req) => {
    await schemaReady;
    const owner = await requireOwner(req);
    const o = [owner];
    const [
      ids, pilares, pilaresSemMeta, metas, habitos, vitais, vital3, blocos, fechamentos, sonhos, metasTipo, metasNiveis,
      naoNeg, planejada, revisaoSemana, ciclos, triProjetos, krs, desdobradas, kpis, revisaoMes, row,
    ] = await Promise.all([
      n('SELECT COUNT(*)::int AS n FROM aln_identities WHERE owner_email = $1', o),
      n('SELECT COUNT(*)::int AS n FROM aln_pillars WHERE owner_email = $1', o),
      n(`SELECT COUNT(*)::int AS n FROM aln_pillars p WHERE p.owner_email = $1
           AND NOT EXISTS (SELECT 1 FROM aln_goals g WHERE g.pillar_id = p.id AND g.parent_id IS NULL AND g.atingida_em IS NULL)`, o),
      n('SELECT COUNT(*)::int AS n FROM aln_goals WHERE owner_email = $1 AND parent_id IS NULL', o),
      n('SELECT COUNT(*)::int AS n FROM aln_tasks WHERE owner_email = $1 AND diaria AND ativo IS NOT FALSE', o),
      n(`SELECT COUNT(*)::int AS n FROM aln_tasks WHERE owner_email = $1 AND COALESCE(diaria, FALSE) = FALSE AND (vital OR top3)
           AND COALESCE(status, '') <> 'cancelado'`, o),
      n(`SELECT COUNT(*)::int AS n FROM aln_execucao_dia WHERE owner_email = $1 AND cardinality(vitais) > 0`, o),
      n('SELECT COUNT(*)::int AS n FROM aln_blocos WHERE owner_email = $1 AND fim IS NOT NULL', o),
      n('SELECT COUNT(*)::int AS n FROM aln_fechamentos WHERE owner_email = $1', o),
      n(`SELECT COUNT(*)::int AS n FROM aln_visions WHERE owner_email = $1 AND tipo = 'grande_sonho'`, o),
      n('SELECT COUNT(*)::int AS n FROM aln_goals WHERE owner_email = $1 AND tipo_meta IS NOT NULL', o),
      n('SELECT COUNT(*)::int AS n FROM aln_goals WHERE owner_email = $1 AND alvo_realista IS NOT NULL AND alvo_dificil IS NOT NULL AND alvo_audacioso IS NOT NULL', o),
      n('SELECT COUNT(*)::int AS n FROM aln_tasks WHERE owner_email = $1 AND diaria AND nao_negociavel', o),
      n('SELECT COUNT(*)::int AS n FROM aln_semanas WHERE owner_email = $1 AND (planejado_em IS NOT NULL OR tarefa_central_id IS NOT NULL)', o),
      n(`SELECT ((SELECT COUNT(*) FROM aln_reviews WHERE owner_email = $1)
              + (SELECT COUNT(*) FROM aln_semanas WHERE owner_email = $1 AND concluida_em IS NOT NULL))::int AS n`, o),
      n('SELECT COUNT(*)::int AS n FROM aln_ciclos WHERE owner_email = $1', o),
      n('SELECT COUNT(*)::int AS n FROM aln_ciclo_projetos WHERE owner_email = $1', o),
      n('SELECT COUNT(*)::int AS n FROM aln_key_results WHERE owner_email = $1', o),
      n('SELECT COUNT(*)::int AS n FROM aln_goals WHERE owner_email = $1 AND parent_id IS NOT NULL AND periodo_inicio IS NOT NULL', o),
      n('SELECT COUNT(*)::int AS n FROM aln_kpis_mes WHERE owner_email = $1', o),
      n('SELECT COUNT(*)::int AS n FROM aln_revisoes_mes WHERE owner_email = $1 AND revisado_em IS NOT NULL', o),
      alinhamentoPool.query('SELECT oculto, iniciado_em, concluido_em FROM aln_onboarding WHERE owner_email = $1', o).then((r) => r.rows[0] || null).catch(() => null),
    ]);
    const cerebro = await cerebroPool
      .query(
        `SELECT ((SELECT COUNT(*) FROM cer_livros WHERE owner_email = $1) + (SELECT COUNT(*) FROM cer_frases WHERE owner_email = $1))::int AS n`,
        o
      )
      .then((r) => Number(r.rows[0]?.n) || 0)
      .catch(() => 0);

    const passos = [
      // ── Dia 1: dar a primeira volta completa no ciclo ──
      { fase: 'dia1', chave: 'id', emoji: '👤', titulo: 'Crie seu ID Pessoal', minutos: 15, ok: ids >= 1, progresso: `${Math.min(ids, 1)}/1`,
        porque: 'Quem você quer ser orienta todas as escolhas. Metas sem identidade viram listas de desejos.',
        como: 'Toque no 🤖 Tri (canto da tela) → "ID pessoal": ele faz as perguntas e monta o ID com você.', rota: 'bot:id' },
      { fase: 'dia1', chave: 'metas', emoji: '🎯', titulo: '1 meta para cada pilar', minutos: 10, ok: pilares > 0 && pilaresSemMeta === 0 && metas >= 1,
        progresso: pilares ? `${pilares - pilaresSemMeta}/${pilares} pilares` : '0',
        porque: 'Bem-estar, Desenvolvimento Pessoal e Carreira: crescer em um só pilar desequilibra a vida.',
        como: '🤖 Tri → "Meta anual". Repita para cada pilar.', rota: 'bot:meta' },
      { fase: 'dia1', chave: 'habitos', emoji: '🔁', titulo: '2 hábitos', minutos: 5, ok: habitos >= 2, progresso: `${Math.min(habitos, 2)}/2`,
        porque: 'Hábitos são a consistência que constrói os resultados. Comece pequeno.',
        como: '🤖 Tri → "Hábito": algo que você já quer fazer (ex.: meditar 10 min, treinar).', rota: 'bot:habito' },
      { fase: 'dia1', chave: 'tarefas', emoji: '⚔️', titulo: '3 tarefas vitais', minutos: 5, ok: vitais >= 3, progresso: `${Math.min(vitais, 3)}/3`,
        porque: 'As batalhas vitais são o que realmente move suas metas hoje.',
        como: '🤖 Tri → "Tarefa vital": as 3 mais importantes de hoje.', rota: 'bot:tarefa' },
      { fase: 'dia1', chave: 'vital3', emoji: '📌', titulo: 'Defina o Vital 3 e os blocos', minutos: 5, ok: vital3 >= 1, progresso: vital3 ? '✓' : '0/1',
        porque: 'Execute a coisa certa na hora certa: 3 batalhas, cada uma com horário.',
        como: 'Aba Ação → "Defina as atividades vitais" e depois "Defina os blocos de tempo".', rota: '/alinhamento/acao' },
      { fase: 'dia1', chave: 'bloco', emoji: '🛡', titulo: 'Proteja 1 bloco de foco', minutos: 30, ok: blocos >= 1, progresso: `${Math.min(blocos, 1)}/1`,
        porque: 'Foco protegido é onde o trabalho importante acontece.',
        como: 'Aba Ação → toque numa batalha → "Iniciar bloco". Ao terminar, encerre e avalie.', rota: '/alinhamento/acao' },
      { fase: 'dia1', chave: 'fechar', emoji: '🌙', titulo: 'Feche o primeiro dia', minutos: 10, ok: fechamentos >= 1, progresso: `${Math.min(fechamentos, 1)}/1`,
        porque: 'Medir e refletir fecha o ciclo: o amanhã já começa planejado.',
        como: 'À noite, aba Ação → Registrar, Refletir e "Anote as vitórias e pense no amanhã".', rota: '/alinhamento/acao' },
      // ── Semana 1: criar ritmo ──
      { fase: 'semana1', chave: 'tres_dias', emoji: '📆', titulo: 'Feche 3 dias', minutos: 30, ok: fechamentos >= 3, progresso: `${Math.min(fechamentos, 3)}/3`,
        porque: 'Consistência antes de complexidade: o hábito de revisar o dia é a base de tudo.',
        como: 'Repita a rotina da Zona de Ação (manhã: ação; noite: mensuração).', rota: '/alinhamento/acao' },
      { fase: 'semana1', chave: 'sonho', emoji: '🚀', titulo: 'Escreva 1 grande sonho', minutos: 15, ok: sonhos >= 1, progresso: `${Math.min(sonhos, 1)}/1`,
        porque: 'A jornada dá sentido às metas do ano.',
        como: 'Visões → crie um Grande Sonho e ligue-o a um pilar.', rota: '/alinhamento/visoes' },
      { fase: 'semana1', chave: 'tipos', emoji: '🗺', titulo: 'Dê tipo e níveis às metas', minutos: 15, ok: metasTipo >= 1 && metasNiveis >= 1,
        progresso: `tipo ${metasTipo} · níveis ${metasNiveis}`,
        porque: 'Processo → consistência → resultado → jornada; e metas elásticas (realista, difícil, audaciosa) mantêm a motivação.',
        como: 'Planner de Metas → em cada meta: "Tipo & medição" e "Níveis".', rota: '/alinhamento/metas-planner' },
      { fase: 'semana1', chave: 'nao_neg', emoji: '💎', titulo: 'Marque 1 hábito não negociável', minutos: 5, ok: naoNeg >= 1, progresso: `${Math.min(naoNeg, 1)}/1`,
        porque: 'Os não negociáveis entram primeiro na agenda, de segunda a sexta.',
        como: 'Planejamento Semanal → camada 1 → "+" e escolha o hábito e o horário.', rota: '/alinhamento/semana' },
      { fase: 'semana1', chave: 'planejar', emoji: '🎯', titulo: 'Planeje a semana pelas camadas', minutos: 30, ok: planejada >= 1, progresso: planejada ? '✓' : '0/1',
        porque: 'Urgentes → não negociáveis → Tarefa Central → vitais → livres: prioridade singular.',
        como: 'Planejamento Semanal → defina a Tarefa Central e conclua o planejamento.', rota: '/alinhamento/semana' },
      { fase: 'semana1', chave: 'rev_semana', emoji: '🗓', titulo: 'Faça a primeira revisão semanal', minutos: 60, ok: revisaoSemana >= 1, progresso: revisaoSemana ? '✓' : '0/1',
        porque: 'O segredo do resultado é uma ótima preparação.',
        como: 'No domingo: aba Revisão → Planner Semanal → "Revisar a semana".', rota: '/alinhamento/revisao' },
      // ── Mês 1: profundidade ──
      { fase: 'mes1', chave: 'ciclo', emoji: '🔄', titulo: 'Crie o ciclo de 12 semanas', minutos: 15, ok: ciclos >= 1, progresso: `${Math.min(ciclos, 1)}/1`,
        porque: 'Prazo curto gera urgência: o trimestre é o seu "ano".',
        como: 'Ciclos → novo ciclo de 12 semanas.', rota: '/alinhamento/ciclos' },
      { fase: 'mes1', chave: 'trimestre', emoji: '📅', titulo: 'Planeje o trimestre', minutos: 30, ok: triProjetos >= 1, progresso: `${triProjetos} projeto(s)`,
        porque: 'Projetos em ordem de prioridade, com expectativa e foco semanal: não crie projetos demais.',
        como: 'Planejamento Trimestral → "+ Projeto" e "✨ Sugerir".', rota: '/alinhamento/trimestre' },
      { fase: 'mes1', chave: 'plano', emoji: '⚡', titulo: 'Crie 1 plano de ação poderoso', minutos: 20, ok: krs >= 1, progresso: krs ? '✓' : '0/1',
        porque: 'OKR + 12 semanas + sprint + PDCA: velocidade de execução.',
        como: 'Aba Planner → "Plano poderoso".', rota: '/alinhamento/planner/novo' },
      { fase: 'mes1', chave: 'desdobrar', emoji: '÷', titulo: 'Desdobre uma meta', minutos: 5, ok: desdobradas >= 1, progresso: desdobradas ? '✓' : '0/1',
        porque: 'Anual ÷ 4 ÷ 12 ÷ 48: a meta grande vira passos do trimestre, do mês e da semana.',
        como: 'Planner de Metas → "Desdobrar ÷" numa meta com alvo numérico.', rota: '/alinhamento/metas-planner' },
      { fase: 'mes1', chave: 'kpis', emoji: '💰', titulo: 'Lance os KPIs do mês', minutos: 15, ok: kpis >= 1, progresso: kpis ? '✓' : '0/1',
        porque: 'Receitas, despesas, YouTube, produtos e Instagram: o que não é medido não melhora.',
        como: 'Aba Revisão → Planner Mensal → editar Finanças e KPIs.', rota: '/alinhamento/resultados/mes' },
      { fase: 'mes1', chave: 'rev_mes', emoji: '📅', titulo: 'Faça a primeira revisão mensal', minutos: 180, ok: revisaoMes >= 1, progresso: revisaoMes ? '✓' : '0/1',
        porque: 'Reflexão, reajuste de rotina e realinhamento da identidade.',
        como: 'Fim do mês: aba Revisão → Planner Mensal → "Criar um novo mês e encerrar a revisão".', rota: '/alinhamento/resultados/mes' },
      { fase: 'mes1', chave: 'cerebro', emoji: '🧠', titulo: 'Comece o Segundo Cérebro', minutos: 20, ok: cerebro >= 1, progresso: cerebro ? '✓' : '0/1',
        porque: 'Aprendizado contínuo: o conhecimento que você consome vira ação.',
        como: 'Aba 2º Cérebro (ou app Segundo Cérebro) → importe do Kindle/Readwise ou cadastre um livro.', rota: '/alinhamento/cerebro' },
    ];
    const fases = [
      { chave: 'dia1', titulo: 'Dia 1 · Primeira volta no ciclo', sub: 'Criar → executar → revisar. ~1h20 no total.' },
      { chave: 'semana1', titulo: 'Semana 1 · Criar ritmo', sub: 'Consistência antes de complexidade.' },
      { chave: 'mes1', titulo: 'Mês 1 · Profundidade', sub: 'Trimestre, planos, metas desdobradas, KPIs e revisão mensal.' },
    ].map((f) => {
      const ps = passos.filter((p) => p.fase === f.chave);
      return { ...f, feitos: ps.filter((p) => p.ok).length, total: ps.length };
    });
    const essenciais = passos.filter((p) => p.fase !== 'mes1');
    const concluido = essenciais.every((p) => p.ok);
    if (concluido && !row?.concluido_em) {
      await alinhamentoPool
        .query(
          `INSERT INTO aln_onboarding (owner_email, concluido_em) VALUES ($1, NOW())
           ON CONFLICT (owner_email) DO UPDATE SET concluido_em = COALESCE(aln_onboarding.concluido_em, NOW())`,
          o
        )
        .catch(() => null);
    }
    const proximo = passos.find((p) => !p.ok) || null;
    return {
      passos,
      fases,
      faseAtual: fases.find((f) => f.feitos < f.total)?.chave || 'mes1',
      proximo,
      feitos: passos.filter((p) => p.ok).length,
      total: passos.length,
      concluido,
      oculto: !!row?.oculto,
    };
  },
};

// Consulta leve para a barra de navegação: o "Comece aqui" fica fixo até concluir.
alinhamentoComeceQueries['alinhamento:comeceStatus'] = async (req) => {
  const owner = await requireOwner(req);
  await schemaReady;
  const r = await alinhamentoPool
    .query('SELECT concluido_em FROM aln_onboarding WHERE owner_email = $1', [owner])
    .catch(() => ({ rows: [] }));
  return { concluido: !!r.rows[0]?.concluido_em };
};

export const alinhamentoComeceMutations = {
  // { oculto: true|false } — esconder/mostrar a tela inicial "Comece aqui".
  'alinhamento:ocultarComeceAqui': async (req, args) => {
    await schemaReady;
    const owner = await requireOwner(req);
    await alinhamentoPool.query(
      `INSERT INTO aln_onboarding (owner_email, oculto) VALUES ($1, $2) ON CONFLICT (owner_email) DO UPDATE SET oculto = EXCLUDED.oculto`,
      [owner, args?.oculto !== false]
    );
    return { success: true };
  },
};
