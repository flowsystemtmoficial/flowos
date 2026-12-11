// ============================================================
// alinhamento_projeto_routes.js — Alinhamento APP: Projetos / Planos de Ação
// Projeto reúne tarefas (vitais), metas e conquistas já existentes (project_id) e itens
// próprios: vitórias, insights, batalhas, desafios, melhorias, produtos e serviços,
// reuniões, sprints, POPs, checklists e documentos (anexo/link).
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { todayStr, httpError, requireOwner, fileUrl, optionalDate } from './alinhamento_routes.js';
import { registroOut, tarefaOut, porChave, painelMetas, vitalEfetiva } from './alinhamento_identidade_routes.js';

const PROJECT_COLS = `id, titulo, icone, tipo, prioridade, status, expectativas, revisao, responsavel,
  inicio::text AS inicio, prazo::text AS prazo, conclusao::text AS conclusao, vision_id, foco,
  orcamento::float8 AS orcamento, investido::float8 AS investido, para_quem, ciclo_id, pillar_id, por_que_agora,
  horas_estimadas::float8 AS horas_estimadas, created_at, updated_at`;
const ITEM_COLS = `id, project_id, tipo, titulo, texto, data::text AS data, data_fim::text AS data_fim, concluido,
  storage_id, link, created_at`;

const TIPOS_PROJETO = ['projeto', 'plano_acao', 'produto', 'servico', 'evento', 'pessoal'];
const STATUS_PROJETO = ['ideia', 'planejado', 'em_andamento', 'pausado', 'concluido', 'cancelado'];
const TIPOS_ITEM = [
  'vitoria', 'insight', 'batalha', 'desafio', 'melhoria', 'produto', 'reuniao', 'sprint', 'pop', 'checklist', 'documento',
];

const dias = (a, b) => Math.round((Date.parse(b) - Date.parse(a)) / 86400000);
const isoDia = (v) => (v instanceof Date ? v.toISOString().slice(0, 10) : v ? String(v).slice(0, 10) : null);
const ATIVOS = ['planejado', 'em_andamento'];
const DIAS_PARADO = 7;
const MAX_FOCO = 3;

// Peso da tarefa no progresso: vital (com conexão) vale 3×; tempo esperado escala (30 min = 1×, de 0,5× a 4×).
export function pesoTarefa(t) {
  const tempo = Math.min(4, Math.max(0.5, (Number(t.tempo_esperado) || 30) / 30));
  return (vitalEfetiva(t) ? 3 : 1) * tempo;
}

const aberta = (t) => !t.feita_em && t.status !== 'cancelado';

// Próxima ação: Vital 3 → em andamento → prazo mais próximo → vital → mais antiga.
export function proximaAcao(tarefas) {
  const abertas = tarefas.filter((t) => !t.diaria && aberta(t));
  abertas.sort((a, b) => {
    const pa = a.data_prevista || a.data_inicio || '9999';
    const pb = b.data_prevista || b.data_inicio || '9999';
    return (
      Number(!!b.top3) - Number(!!a.top3) ||
      Number(b.status === 'em_andamento') - Number(a.status === 'em_andamento') ||
      pa.localeCompare(pb) ||
      Number(!!b.vital) - Number(!!a.vital) ||
      String(a.created_at).localeCompare(String(b.created_at))
    );
  });
  const t = abertas[0];
  return t ? { _id: t.id, titulo: t.titulo, prazo: t.data_prevista || t.data_inicio || null, top3: !!t.top3 } : null;
}

// Progresso ponderado e ritmo de um conjunto de tarefas (projeto ou batalha).
function execucaoDe(tarefas, desde, today) {
  const unicas = tarefas.filter((t) => !t.diaria && t.status !== 'cancelado');
  const pesoTotal = unicas.reduce((a, t) => a + pesoTarefa(t), 0);
  const pesoFeito = unicas.filter((t) => t.feita_em).reduce((a, t) => a + pesoTarefa(t), 0);
  const ultima = unicas.map((t) => t.feita_em).filter(Boolean).sort().pop() || null;
  const base = ultima || desde || today;
  return {
    progressoTarefas: pesoTotal ? Math.round((pesoFeito / pesoTotal) * 100) : null,
    ultimaAtividade: ultima,
    diasSemAtividade: Math.max(0, dias(base, today)),
    proximaAcao: proximaAcao(unicas),
  };
}

// Batalha vital: tarefas que a executam, progresso, próxima ação e se está parada.
export function statsBatalha(item, tarefas, today) {
  const minhas = tarefas.filter((t) => t.batalha_id === item.id);
  const ex = execucaoDe(minhas, isoDia(item.created_at), today);
  const feitas = minhas.filter((t) => t.feita_em).length;
  const total = minhas.filter((t) => t.status !== 'cancelado').length;
  const vencida = !!item.concluido || (total > 0 && feitas >= total);
  let status = '⚪ Sem tarefas';
  if (vencida) status = '✅ Vencida';
  else if (total && ex.diasSemAtividade >= DIAS_PARADO) status = `🧊 Parada há ${ex.diasSemAtividade} dias`;
  else if (total && !ex.proximaAcao) status = '⚠️ Sem próxima ação';
  else if (total) status = '🔥 Em batalha';
  return {
    tarefas: total,
    feitas,
    progresso: vencida ? 100 : ex.progressoTarefas ?? 0,
    proximaAcao: vencida ? null : ex.proximaAcao,
    diasSemAtividade: ex.diasSemAtividade,
    parada: !vencida && total > 0 && ex.diasSemAtividade >= DIAS_PARADO,
    vencida,
    status,
  };
}

async function loadProjeto(owner, id) {
  if (!id) throw httpError('Projeto não informado.');
  const res = await alinhamentoPool.query(
    `SELECT ${PROJECT_COLS} FROM aln_projects WHERE id = $1 AND owner_email = $2 LIMIT 1`,
    [id, owner]
  );
  if (!res.rows[0]) throw httpError('Projeto não encontrado.', 404);
  return res.rows[0];
}

// ── Indicadores do projeto ────────────────────────────────────────────────────
function statsProjeto(p, tarefas, metas, itens, today) {
  const unicas = tarefas.filter((t) => !t.diaria);
  const feitas = unicas.filter((t) => t.feita_em);
  const restantes = unicas.filter((t) => !t.feita_em);
  const atrasadas = restantes.filter((t) => t.data_prevista && t.data_prevista < today);
  const vitais = unicas.filter((t) => t.vital);
  const ultima = [...feitas].sort((a, b) => (a.feita_em < b.feita_em ? 1 : -1))[0];

  let statusTarefas = '⚪ Sem tarefas';
  if (unicas.length && !restantes.length) statusTarefas = '✅ Todas feitas';
  else if (atrasadas.length) statusTarefas = `⚠️ ${atrasadas.length} atrasada(s)`;
  else if (restantes.length) statusTarefas = `⏳ ${restantes.length} restante(s)`;

  const metasAtingidas = metas.filter((m) => m.calc.atingida).length;
  const mediaMetas = metas.length ? Math.round(metas.reduce((a, m) => a + m.calc.progresso, 0) / metas.length) : null;
  let statusMetas = '⚪ Sem metas';
  if (metas.length && metasAtingidas === metas.length) statusMetas = '🏆 Todas atingidas';
  else if (metas.length) statusMetas = `🔥 Em progresso (${metasAtingidas}/${metas.length})`;

  // Progresso: média entre tarefas feitas e média das metas (o que existir); concluído = 100.
  const ex = execucaoDe(unicas, p.inicio || isoDia(p.created_at), today);
  const ativo = ATIVOS.includes(p.status);
  const parado = ativo && ex.diasSemAtividade >= DIAS_PARADO;
  const semProximaAcao = ativo && !ex.proximaAcao;
  const batalhas = itens.filter((i) => i.tipo === 'batalha');
  const batalhasParadas = batalhas.filter((b) => statsBatalha(b, unicas, today).parada).length;
  const alertas = [];
  if (parado) alertas.push(`🧊 Parado há ${ex.diasSemAtividade} dias sem tarefa concluída`);
  if (semProximaAcao) alertas.push('⚠️ Sem próxima ação: defina a próxima tarefa');
  if (ativo && batalhasParadas) alertas.push(`⚔️ ${batalhasParadas} batalha(s) parada(s)`);
  if (ativo && !batalhas.length) alertas.push('⚔️ Defina as batalhas vitais do projeto');
  const partes = [];
  if (ex.progressoTarefas != null) partes.push(ex.progressoTarefas);
  if (mediaMetas != null) partes.push(mediaMetas);
  const progresso = p.status === 'concluido' ? 100 : partes.length ? Math.round(partes.reduce((a, b) => a + b, 0) / partes.length) : 0;

  const diasRestantes = p.prazo && !p.conclusao ? dias(today, p.prazo) : null;
  let deadline = 'Sem prazo';
  if (p.conclusao) deadline = `Concluído em ${p.conclusao.split('-').reverse().join('/')}`;
  else if (diasRestantes != null) {
    if (diasRestantes < 0) deadline = `Estimativa passou há ${-diasRestantes} dia(s) — recalibre`;
    else if (diasRestantes === 0) deadline = 'Estimativa: hoje';
    else deadline = `~${diasRestantes} dias (estimativa)`;
  }

  const fim = p.conclusao || p.prazo || today;
  const semanas = p.inicio ? Math.max(1, Math.ceil((dias(p.inicio, fim) + 1) / 7)) : null;
  const semanaAtual = p.inicio && !p.conclusao && p.inicio <= today ? Math.floor(dias(p.inicio, today) / 7) + 1 : null;
  const conta = (tipo) => itens.filter((i) => i.tipo === tipo).length;
  const checklists = itens.filter((i) => i.tipo === 'checklist');

  return {
    totalTarefas: unicas.length,
    tarefasFeitas: feitas.length,
    tarefasRestantes: restantes.length,
    tarefasAtrasadas: atrasadas.length,
    tarefasVitais: vitais.length,
    tarefasVitaisFeitas: vitais.filter((t) => t.feita_em).length,
    ultimaTarefaFeita: ultima ? { titulo: ultima.titulo, data: ultima.feita_em } : null,
    statusTarefas,
    totalMetas: metas.length,
    metasAtingidas,
    mediaMetas,
    statusMetas,
    progresso,
    diasRestantes,
    deadline,
    atrasado: diasRestantes != null && diasRestantes < 0 && p.status !== 'concluido',
    semanas,
    semanaAtual,
    tempoConclusaoDias: p.inicio && p.conclusao ? Math.max(0, dias(p.inicio, p.conclusao)) : null,
    totalVitorias: conta('vitoria'),
    totalInsights: conta('insight'),
    totalDocumentos: conta('documento'),
    totalProdutos: conta('produto'),
    totalReunioes: conta('reuniao'),
    totalSprints: conta('sprint'),
    totalPops: conta('pop'),
    checklistFeitos: checklists.filter((c) => c.concluido).length,
    checklistTotal: checklists.length,
    proximaAcao: ex.proximaAcao,
    // Dinheiro: % do orçamento usado e custo por resultado (vitórias + metas atingidas).
    orcamentoUsadoPct: p.orcamento ? Math.round(((Number(p.investido) || 0) / Number(p.orcamento)) * 100) : null,
    custoPorResultado:
      Number(p.investido) > 0 && conta('vitoria') + metasAtingidas > 0
        ? Math.round((Number(p.investido) / (conta('vitoria') + metasAtingidas)) * 100) / 100
        : null,
    ultimaAtividade: ex.ultimaAtividade,
    diasSemAtividade: ex.diasSemAtividade,
    parado,
    semProximaAcao,
    totalBatalhas: batalhas.length,
    batalhasParadas,
    alertas,
  };
}

const dinheiro = (v) => {
  if (v === null || v === undefined || v === '') return null;
  const n = Number(v);
  if (!Number.isFinite(n) || n < 0) throw httpError('Valor em dinheiro inválido.');
  return Math.round(n * 100) / 100;
};

function normalizeProjeto(args, current = null) {
  const pick = (k, col = k) => (args[k] !== undefined ? args[k] : current?.[col]);
  const titulo = String(pick('titulo') || '').trim();
  if (!titulo) throw httpError('Dê um nome ao projeto.');
  const texto = (k, col) => String(pick(k, col) ?? '').trim() || null;
  const tipo = pick('tipo') || 'projeto';
  if (!TIPOS_PROJETO.includes(tipo)) throw httpError('Tipo inválido.');
  const status = pick('status') || 'planejado';
  if (!STATUS_PROJETO.includes(status)) throw httpError('Status inválido.');
  const prioridade = pick('prioridade') || null;
  if (prioridade && !['alta', 'media', 'baixa'].includes(prioridade)) throw httpError('Prioridade inválida.');
  const inicio = optionalDate(pick('inicio'), 'Data de início');
  const prazo = optionalDate(pick('prazo'), 'Data prazo');
  let conclusao = optionalDate(pick('conclusao'), 'Data de conclusão');
  if (inicio && prazo && prazo < inicio) throw httpError('O prazo não pode ser antes do início.');
  // Concluir o projeto registra a data de conclusão (e vice-versa).
  if (status === 'concluido' && !conclusao) conclusao = todayStr();
  if (status !== 'concluido' && args.status !== undefined && current?.status === 'concluido') conclusao = null;
  return {
    titulo: titulo.slice(0, 255),
    icone: String(pick('icone') || '').trim().slice(0, 16) || null,
    tipo,
    prioridade,
    status: conclusao && status !== 'cancelado' ? 'concluido' : status,
    expectativas: texto('expectativas'),
    revisao: texto('revisao'),
    responsavel: (texto('responsavel') || '')?.slice(0, 120) || null,
    inicio,
    prazo,
    conclusao,
    visionId: pick('visionId', 'vision_id') || null,
    foco: !!pick('foco') && !['concluido', 'cancelado'].includes(status),
    orcamento: dinheiro(pick('orcamento')),
    investido: dinheiro(pick('investido')),
    paraQuem: texto('paraQuem', 'para_quem'),
    cicloId: pick('cicloId', 'ciclo_id') || null,
    pillarId: pick('pillarId', 'pillar_id') || null,
    porQueAgora: texto('porQueAgora', 'por_que_agora'),
    horasEstimadas: (() => {
      const h = pick('horasEstimadas', 'horas_estimadas');
      if (h === null || h === undefined || h === '') return null;
      const n = Number(h);
      if (!Number.isFinite(n) || n < 0) throw httpError('Horas estimadas inválidas.');
      return Math.round(n * 10) / 10;
    })(),
  };
}

// Foco: no máximo 3 projetos ativos em foco ao mesmo tempo.
async function assertFocoProjeto(owner, exceto = null) {
  const r = await alinhamentoPool.query(
    `SELECT COUNT(*)::int AS n FROM aln_projects
      WHERE owner_email = $1 AND foco AND status NOT IN ('concluido', 'cancelado') AND id IS DISTINCT FROM $2`,
    [owner, exceto]
  );
  if (r.rows[0].n >= MAX_FOCO) throw httpError('Já há 3 projetos em foco: tire um do foco antes (foco é escolha).');
}

function normalizeItem(args, current = null) {
  const pick = (k, col = k) => (args[k] !== undefined ? args[k] : current?.[col]);
  const tipo = current?.tipo || args.tipo;
  if (!TIPOS_ITEM.includes(tipo)) throw httpError('Tipo de item inválido.');
  const titulo = String(pick('titulo') || '').trim();
  if (!titulo) throw httpError('Dê um nome ao item.');
  const link = String(pick('link') ?? '').trim() || null;
  if (link && !/^https?:\/\/\S+$/i.test(link)) throw httpError('Link inválido (use http:// ou https://).');
  let data = optionalDate(pick('data'), 'Data');
  if (!data && !current && (tipo === 'vitoria' || tipo === 'reuniao' || tipo === 'sprint')) data = todayStr();
  return {
    titulo: titulo.slice(0, 255),
    texto: String(pick('texto') ?? '').trim() || null,
    data,
    dataFim: optionalDate(pick('dataFim', 'data_fim'), 'Data final'),
    concluido: !!pick('concluido'),
    storageId: pick('storageId', 'storage_id') || null,
    link,
  };
}

const itemOut = (req, r) => ({ ...toConvex(r), url: fileUrl(req, r.storage_id) });

// ── Queries ──────────────────────────────────────────────────────────────────

export const alinhamentoProjetoQueries = {
  'alinhamento:listProjetos': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const [projRes, itensRes, painel, visRes] = await Promise.all([
      alinhamentoPool.query(`SELECT ${PROJECT_COLS} FROM aln_projects WHERE owner_email = $1 ORDER BY created_at DESC`, [
        owner,
      ]),
      alinhamentoPool.query(`SELECT ${ITEM_COLS} FROM aln_project_items WHERE owner_email = $1`, [owner]),
      painelMetas(req, owner, today),
      alinhamentoPool.query('SELECT id, titulo, icone, tipo FROM aln_visions WHERE owner_email = $1', [owner]),
    ]);
    const tarefas = porChave(painel.registros.tarefa.filter((t) => t.project_id), 'project_id');
    const metas = porChave(painel.metas.filter((m) => m.projectId), 'projectId');
    const itens = porChave(itensRes.rows, 'project_id');
    const visoes = new Map(visRes.rows.map((v) => [v.id, v]));
    return {
      projetos: projRes.rows.map((p) => ({
        ...toConvex(p),
        sonhoTitulo: visoes.get(p.vision_id)?.titulo || null,
        sonhoIcone: visoes.get(p.vision_id)?.icone || null,
        stats: statsProjeto(p, tarefas.get(p.id) || [], metas.get(p.id) || [], itens.get(p.id) || [], today),
      })),
      sonhos: visRes.rows.filter((v) => v.tipo === 'grande_sonho').map(toConvex),
    };
  },

  // Planejamento & Execução: projetos em foco (próxima ação), alertas de projetos parados,
  // Vital 3 e a carga do dia (hábitos programados + tarefas do dia × capacidade).
  'alinhamento:painelExecucao': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const [projRes, itensRes, painel, capRes] = await Promise.all([
      alinhamentoPool.query(
        `SELECT ${PROJECT_COLS} FROM aln_projects WHERE owner_email = $1 AND status IN ('planejado', 'em_andamento')`,
        [owner]
      ),
      alinhamentoPool.query(`SELECT ${ITEM_COLS} FROM aln_project_items WHERE owner_email = $1`, [owner]),
      painelMetas(req, owner, today),
      alinhamentoPool.query('SELECT capacidade FROM aln_user_settings WHERE owner_email = $1', [owner]),
    ]);
    const tarefasPorProjeto = porChave(painel.registros.tarefa.filter((t) => t.project_id), 'project_id');
    const metasPorProjeto = porChave(painel.metas.filter((m) => m.projectId), 'projectId');
    const itensPorProjeto = porChave(itensRes.rows, 'project_id');
    const projetos = projRes.rows.map((p) => {
      const tarefas = tarefasPorProjeto.get(p.id) || [];
      const itens = itensPorProjeto.get(p.id) || [];
      return {
        _id: p.id,
        titulo: p.titulo,
        icone: p.icone,
        tipo: p.tipo,
        status: p.status,
        foco: p.foco,
        prazo: p.prazo,
        stats: statsProjeto(p, tarefas, metasPorProjeto.get(p.id) || [], itens, today),
        batalhas: itens
          .filter((i) => i.tipo === 'batalha')
          .map((b) => ({ _id: b.id, titulo: b.titulo, ...statsBatalha(b, tarefas, today) }))
          .filter((b) => !b.vencida),
      };
    });

    // Carga do dia: hábitos programados hoje (tempo ideal) + tarefas abertas do dia (tempo esperado).
    const ck = porChave(painel.registros.checkin, 'task_id');
    let habitosMin = 0;
    for (const h of painel.registros.tarefa.filter((t) => t.diaria && t.ativo !== false)) {
      const o = tarefaOut(req, h, ck, today);
      if (o.habito?.programadoHoje && !o.feitaHoje) habitosMin += h.minutos || 0;
    }
    const doDia = painel.registros.tarefa.filter((t) => {
      if (t.diaria || t.feita_em || t.status === 'cancelado') return false;
      const quando = t.data_prevista || t.data_inicio;
      return t.top3 || (quando && quando <= today);
    });
    const tarefasMin = doDia.reduce((a, t) => a + (t.tempo_esperado || 0), 0);
    const semEstimativa = doDia.filter((t) => !t.tempo_esperado).length;
    const cap = capRes.rows[0]?.capacidade || null;
    const capacidadeMin = cap ? ['manha', 'tarde', 'noite'].reduce((a, b) => a + (Number(cap[b]) || 0), 0) : null;
    const totalMin = habitosMin + tarefasMin;
    const usoPct = capacidadeMin ? Math.round((totalMin / capacidadeMin) * 100) : null;
    let mensagem = null;
    if (capacidadeMin && totalMin > capacidadeMin) {
      mensagem = `Dia acima da capacidade: ${totalMin} min planejados para ${capacidadeMin} min disponíveis. Adie ou reduza algo — fique com o Vital 3.`;
    } else if (!capacidadeMin) {
      mensagem = 'Defina sua capacidade diária (em Hábitos) para saber se o dia cabe.';
    }

    const vital3 = painel.registros.tarefa
      .filter((t) => t.top3 && !t.diaria && !t.feita_em && t.status !== 'cancelado')
      .map((t) => tarefaOut(req, t, ck, today));

    return {
      hoje: today,
      projetosFoco: projetos.filter((p) => p.foco),
      // Ativos fora do foco com alerta (parado / sem próxima ação) + todos os em foco com alerta.
      alertas: projetos
        .filter((p) => p.stats.alertas.length)
        .map((p) => ({ projetoId: p._id, titulo: p.titulo, icone: p.icone, foco: p.foco, alertas: p.stats.alertas })),
      ativos: projetos.map((p) => ({
        _id: p._id,
        titulo: p.titulo,
        icone: p.icone,
        tipo: p.tipo,
        status: p.status,
        foco: p.foco,
        progresso: p.stats.progresso,
        proximaAcao: p.stats.proximaAcao,
        parado: p.stats.parado,
        alertas: p.stats.alertas,
      })),
      vital3,
      carga: { habitosMin, tarefasMin, totalMin, capacidadeMin, usoPct, acima: !!capacidadeMin && totalMin > capacidadeMin, semEstimativa, mensagem },
    };
  },

  // Projeto completo: tarefas, metas, conquistas, itens e indicadores.
  'alinhamento:getProjeto': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const p = await loadProjeto(owner, args.id);
    const [itensRes, painel, visRes] = await Promise.all([
      alinhamentoPool.query(
        `SELECT ${ITEM_COLS} FROM aln_project_items WHERE project_id = $1 ORDER BY data DESC NULLS LAST, created_at ASC`,
        [p.id]
      ),
      painelMetas(req, owner, today),
      p.vision_id
        ? alinhamentoPool.query('SELECT id, titulo, icone FROM aln_visions WHERE id = $1', [p.vision_id])
        : Promise.resolve({ rows: [] }),
    ]);
    const tarefas = painel.registros.tarefa.filter((t) => t.project_id === p.id);
    const metas = painel.metas.filter((m) => m.projectId === p.id);
    const ck = porChave(painel.registros.checkin, 'task_id');
    return {
      projeto: {
        ...toConvex(p),
        sonhoTitulo: visRes.rows[0]?.titulo || null,
        sonhoIcone: visRes.rows[0]?.icone || null,
        stats: statsProjeto(p, tarefas, metas, itensRes.rows, today),
      },
      tarefas: tarefas.map((t) => tarefaOut(req, t, ck, today)),
      metas,
      conquistas: painel.registros.conquista.filter((c) => c.project_id === p.id).map((c) => registroOut(req, c)),
      itens: itensRes.rows.map((r) => ({
        ...itemOut(req, r),
        ...(r.tipo === 'batalha' ? { batalha: statsBatalha(r, tarefas, today) } : {}),
        ...(r.tipo === 'sprint' || r.tipo === 'reuniao'
          ? (() => {
              const ligadas = tarefas.filter((t) => t.reuniao_id === r.id && t.status !== 'cancelado');
              const feitas = ligadas.filter((t) => t.feita_em).length;
              return {
                execucao: {
                  tarefas: ligadas.length,
                  feitas,
                  progresso: ligadas.length ? Math.round((feitas / ligadas.length) * 100) : null,
                },
              };
            })()
          : {}),
      })),
    };
  },
};

// ── Mutations ────────────────────────────────────────────────────────────────

export const alinhamentoProjetoMutations = {
  'alinhamento:createProjeto': async (req, args) => {
    const owner = await requireOwner(req);
    const v = normalizeProjeto(args);
    if (v.foco) await assertFocoProjeto(owner);
    const res = await alinhamentoPool.query(
      `INSERT INTO aln_projects (owner_email, titulo, icone, tipo, prioridade, status, expectativas, revisao, responsavel,
         inicio, prazo, conclusao, vision_id, foco, orcamento, investido, para_quem, ciclo_id, pillar_id, por_que_agora,
         horas_estimadas)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$20,$21) RETURNING id`,
      [owner, v.titulo, v.icone, v.tipo, v.prioridade, v.status, v.expectativas, v.revisao, v.responsavel, v.inicio,
        v.prazo, v.conclusao, v.visionId, v.foco, v.orcamento, v.investido, v.paraQuem, v.cicloId, v.pillarId,
        v.porQueAgora, v.horasEstimadas]
    );
    return { _id: res.rows[0].id };
  },

  // Campos parciais (ex.: só { id, status } ou { id, revisao }).
  'alinhamento:updateProjeto': async (req, args) => {
    const owner = await requireOwner(req);
    const cur = await loadProjeto(owner, args.id);
    const v = normalizeProjeto(args, cur);
    if (v.foco && !cur.foco) await assertFocoProjeto(owner, cur.id);
    await alinhamentoPool.query(
      `UPDATE aln_projects SET titulo = $1, icone = $2, tipo = $3, prioridade = $4, status = $5, expectativas = $6,
         revisao = $7, responsavel = $8, inicio = $9, prazo = $10, conclusao = $11, vision_id = $12, foco = $13,
         orcamento = $14, investido = $15, para_quem = $16, ciclo_id = $17, pillar_id = $20, por_que_agora = $21,
         horas_estimadas = $22, updated_at = NOW()
       WHERE id = $18 AND owner_email = $19`,
      [v.titulo, v.icone, v.tipo, v.prioridade, v.status, v.expectativas, v.revisao, v.responsavel, v.inicio, v.prazo,
        v.conclusao, v.visionId, v.foco, v.orcamento, v.investido, v.paraQuem, v.cicloId, cur.id, owner, v.pillarId,
        v.porQueAgora, v.horasEstimadas]
    );
    return { _id: cur.id };
  },

  'alinhamento:removeProjeto': async (req, args) => {
    const owner = await requireOwner(req);
    const res = await alinhamentoPool.query('DELETE FROM aln_projects WHERE id = $1 AND owner_email = $2 RETURNING id', [
      args.id,
      owner,
    ]);
    if (!res.rows[0]) throw httpError('Projeto não encontrado.', 404);
    return { success: true };
  },

  'alinhamento:addProjetoItem': async (req, args) => {
    const owner = await requireOwner(req);
    const p = await loadProjeto(owner, args.projectId);
    const tipo = args.tipo;
    const v = normalizeItem({ ...args, tipo });
    const res = await alinhamentoPool.query(
      `INSERT INTO aln_project_items (project_id, owner_email, tipo, titulo, texto, data, data_fim, concluido, storage_id, link)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) RETURNING id`,
      [p.id, owner, tipo, v.titulo, v.texto, v.data, v.dataFim, v.concluido, v.storageId, v.link]
    );
    return { _id: res.rows[0].id };
  },

  'alinhamento:updateProjetoItem': async (req, args) => {
    const owner = await requireOwner(req);
    const cur = await alinhamentoPool.query(
      `SELECT ${ITEM_COLS} FROM aln_project_items WHERE id = $1 AND owner_email = $2`,
      [args.id, owner]
    );
    if (!cur.rows[0]) throw httpError('Item não encontrado.', 404);
    const v = normalizeItem(args, cur.rows[0]);
    await alinhamentoPool.query(
      `UPDATE aln_project_items SET titulo = $1, texto = $2, data = $3, data_fim = $4, concluido = $5, storage_id = $6,
         link = $7 WHERE id = $8`,
      [v.titulo, v.texto, v.data, v.dataFim, v.concluido, v.storageId, v.link, args.id]
    );
    return { _id: args.id };
  },

  'alinhamento:removeProjetoItem': async (req, args) => {
    const owner = await requireOwner(req);
    const res = await alinhamentoPool.query(
      'DELETE FROM aln_project_items WHERE id = $1 AND owner_email = $2 RETURNING id',
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Item não encontrado.', 404);
    return { success: true };
  },
};
