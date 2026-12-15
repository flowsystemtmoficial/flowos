// ============================================================
// alinhamento_pilar_routes.js — Alinhamento APP: Pilares da Vida Significativa
// O "porquê" no topo da hierarquia: cada pilar reúne visões, grandes sonhos,
// metas, habilidades valiosas e hábitos (tarefas diárias), com equilíbrio do pilar.
// Tabelas aln_pillars / aln_pillar_items (schema em alinhamento_routes.js).
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { todayStr, httpError, requireOwner, fileUrl, VISION_COLS, decorate, sonhoAgg } from './alinhamento_routes.js';
import {
  loadRegistros,
  registroOut,
  tarefaOut,
  porChave,
  addDaysStr,
  execucoes,
  esperadosNaJanela,
  xpHabilidade,
  pilaresDoRegistro,
} from './alinhamento_identidade_routes.js';

const PILLAR_COLS =
  'id, titulo, icone, capa_storage_id, motivacao, porque, meta_semanal_min, nivel_piramide, forca, ordem, created_at, updated_at';

// "2h10", "45min".
function fmtMin(min) {
  const h = Math.floor(min / 60);
  const m = Math.round(min % 60);
  if (!h) return `${m}min`;
  return m ? `${h}h${String(m).padStart(2, '0')}` : `${h}h`;
}

// Criados no primeiro acesso de cada usuário. "textos" liga visões que tinham o pilar em texto livre.
const PILARES_PADRAO = [
  {
    titulo: 'Bem-estar',
    icone: '🌿',
    forca: 'autonomia',
    motivacao: 'Corpo e mente em ordem sustentam todo o resto.',
    textos: ['Saúde', 'Mente', 'Espiritualidade', 'Lazer'],
  },
  {
    titulo: 'Carreira / Vida profissional',
    icone: '💼',
    forca: 'pertencimento',
    motivacao: 'Construir um trabalho que gere valor, liberdade e orgulho.',
    textos: ['Carreira', 'Finanças'],
  },
  {
    titulo: 'Desenvolvimento Pessoal',
    icone: '🧠',
    forca: 'competencia',
    motivacao: 'Ser hoje melhor do que ontem, aprendendo sempre.',
    textos: ['Contribuição'],
  },
];

async function garantirPilaresPadrao(owner) {
  const flag = await alinhamentoPool.query(
    `INSERT INTO aln_user_flags (owner_email, flag) VALUES ($1, 'pilares_padrao')
     ON CONFLICT DO NOTHING RETURNING flag`,
    [owner]
  );
  if (!flag.rows[0]) return; // já criados (mesmo que o usuário tenha apagado depois)
  for (const [i, p] of PILARES_PADRAO.entries()) {
    const res = await alinhamentoPool.query(
      `INSERT INTO aln_pillars (owner_email, titulo, icone, motivacao, ordem, forca) VALUES ($1, $2, $3, $4, $5, $6) RETURNING id`,
      [owner, p.titulo, p.icone, p.motivacao, i, p.forca]
    );
    await alinhamentoPool.query(
      `UPDATE aln_visions SET pillar_id = $1 WHERE owner_email = $2 AND pillar_id IS NULL AND pilar = ANY($3)`,
      [res.rows[0].id, owner, p.textos]
    );
  }
}

async function loadPillar(owner, id) {
  if (!id) throw httpError('Pilar não informado.');
  const res = await alinhamentoPool.query(
    `SELECT ${PILLAR_COLS} FROM aln_pillars WHERE id = $1 AND owner_email = $2 LIMIT 1`,
    [id, owner]
  );
  if (!res.rows[0]) throw httpError('Pilar não encontrado.', 404);
  return res.rows[0];
}

function pilarOut(req, row) {
  return { ...toConvex(row), capaUrl: fileUrl(req, row.capa_storage_id) };
}

// ── Indicadores e equilíbrio do pilar ─────────────────────────────────────────
// visoes: visões do pilar já decoradas (camelCase, com progressoPct/conquistada).
function computePilarStats({ meta = [], habilidade = [], tarefa = [], checkin = [] }, visoes, pilar, today) {
  const desde = addDaysStr(today, -6);

  // Hábitos = tarefas diárias. % tempo de qualidade = dias de hábito cumpridos / possíveis (7 dias).
  // Só hábitos ativos; o esperado vem da agenda de cada um (dias fixos / frequência / todo dia).
  const habitos = tarefa.filter((t) => t.diaria && t.ativo !== false);
  const habitIds = new Set(habitos.map((h) => h.id));
  const ckSemana = checkin.filter((c) => habitIds.has(c.task_id) && c.dia >= desde && c.dia <= today);
  const esperados = habitos.reduce((acc, h) => acc + esperadosNaJanela(h, desde, today), 0);
  const tempoQualidadePct = habitos.length && esperados
    ? Math.min(100, Math.round((ckSemana.length / esperados) * 100))
    : null;
  const minutosSemana = execucoes(tarefa, checkin)
    .filter((e) => e.dia >= desde && e.dia <= today)
    .reduce((acc, e) => acc + (e.minutos || 0), 0);

  const sonhos = visoes.filter((v) => v.tipo === 'grande_sonho');
  const board = visoes.filter((v) => v.tipo !== 'grande_sonho');
  // Progresso do sonho = média das suas metas (atingido = 100).
  const progressoSonho = (v) => (v.sonho ? v.sonho.progresso : v.progressoPct);
  const comProgresso = sonhos.filter((v) => progressoSonho(v) != null);
  const mediaGrandesSonhos = comProgresso.length
    ? Math.round(comProgresso.reduce((acc, v) => acc + progressoSonho(v), 0) / comProgresso.length)
    : null;

  const atingida = (g) => !!g.atingida_em || g.progresso >= 100;
  const metasAtingidas = meta.filter(atingida).length;
  const metasAtivas = meta.length - metasAtingidas;

  const habilidadesAtivas = habilidade.filter((h) => h.status === 'ativa').length;
  const dominadas = habilidade.filter((h) => h.status === 'dominada').length;
  const xpConhecimento = habilidade.reduce((acc, h) => acc + xpHabilidade(h), 0);

  let statusHabitos = '⚪ Sem hábitos';
  if (habitos.length && tempoQualidadePct >= 80) statusHabitos = '🔥 Consistentes';
  else if (habitos.length && tempoQualidadePct >= 40) statusHabitos = '🟡 Irregulares';
  else if (habitos.length) statusHabitos = '🔴 Abandonados';

  let statusHabilidades = '⚪ Nenhuma';
  if (habilidadesAtivas) statusHabilidades = `📚 ${habilidadesAtivas} ativa(s)`;
  else if (dominadas) statusHabilidades = `🎓 ${dominadas} dominada(s)`;
  else if (habilidade.length) statusHabilidades = '⏸️ Em pausa';

  // Equilíbrio (0–100) — 70 de PRÁTICA (vida vivida) e 30 de ESTRUTURA (planejamento):
  //   hábitos cumpridos 40 · tempo da semana x tempo-alvo 30 · direção 10 · porquê 10 · meta 5 · habilidade 5.
  const pendencias = [];
  const alvo = pilar.meta_semanal_min || null;
  const tempoAlvoPct = alvo ? Math.min(999, Math.round((minutosSemana / alvo) * 100)) : null;

  const pHabitos = Math.round(((tempoQualidadePct || 0) / 100) * 40);
  if (!habitos.length) pendencias.push('Crie ao menos um hábito que sustente este pilar.');
  else if (tempoQualidadePct < 80) pendencias.push(`Hábitos cumpridos em ${tempoQualidadePct}% do que a agenda pedia.`);

  // Sem tempo-alvo, a parte de tempo acompanha a constância dos hábitos.
  const pTempo = alvo
    ? Math.round(Math.min(1, minutosSemana / alvo) * 30)
    : Math.round(((tempoQualidadePct || 0) / 100) * 30);
  if (!alvo) pendencias.push('Defina um tempo-alvo semanal para medir o equilíbrio deste pilar.');
  else if (tempoAlvoPct < 80) {
    pendencias.push(`Tempo na semana: ${fmtMin(minutosSemana)} de ${fmtMin(alvo)} (${tempoAlvoPct}% do alvo).`);
  }

  const visoesAtivas = visoes.filter((v) => v.ativa !== false && !v.conquistada);
  const pDirecao = visoesAtivas.length ? 10 : 0;
  if (!visoesAtivas.length) pendencias.push('Conecte uma visão ou grande sonho a este pilar.');
  const pPorque = (pilar.porque || '').trim() ? 10 : 0;
  if (!pPorque) pendencias.push('Responda por que este pilar é tão importante para você.');
  const pMetas = meta.length ? 5 : 0;
  if (!meta.length) pendencias.push('Defina uma meta para este pilar.');
  const pHabilidades = habilidadesAtivas ? 5 : 0;
  if (!habilidadesAtivas) pendencias.push('Escolha uma habilidade valiosa para desenvolver.');

  const pPratica = pHabitos + pTempo;
  const pEstrutura = pDirecao + pPorque + pMetas + pHabilidades;
  const equilibrioIndice = pPratica + pEstrutura;
  let equilibrio = '🔴 Negligenciado';
  if (equilibrioIndice >= 80) equilibrio = '🟢 Equilibrado';
  else if (equilibrioIndice >= 50) equilibrio = '🟡 Precisa de atenção';

  return {
    totalVisoes: board.length,
    totalGrandesSonhos: sonhos.length,
    totalHabitos: habitos.length,
    tempoQualidadePct,
    minutosSemana,
    mediaGrandesSonhos,
    totalMetas: meta.length,
    metasAtivas,
    metasAtingidas,
    totalHabilidades: habilidade.length,
    habilidadesAtivas,
    xpConhecimento,
    statusHabitos,
    statusHabilidades,
    equilibrio,
    equilibrioIndice,
    pPratica,
    pEstrutura,
    metaSemanalMin: alvo,
    tempoAlvoPct,
    pendencias,
  };
}

// Equilíbrio da vida: a média esconde desequilíbrio, então o pilar mais fraco pesa metade.
function computeVida(pilares) {
  if (!pilares.length) return null;
  const idx = pilares.map((p) => p.stats.equilibrioIndice);
  const media = Math.round(idx.reduce((a, b) => a + b, 0) / idx.length);
  const menor = Math.min(...idx);
  const maior = Math.max(...idx);
  const indice = Math.round((media + menor) / 2);
  const fraco = pilares.find((p) => p.stats.equilibrioIndice === menor);

  let status = '🔴 Desequilibrada';
  if (indice >= 80) status = '🟢 Vida equilibrada';
  else if (indice >= 50) status = '🟡 Em ajuste';

  // Distribuição do tempo da semana: participação real x participação desejada (pelos alvos).
  const totalReal = pilares.reduce((a, p) => a + p.stats.minutosSemana, 0);
  const totalAlvo = pilares.reduce((a, p) => a + (p.stats.metaSemanalMin || 0), 0);
  const distribuicao = pilares.map((p) => ({
    pillarId: p._id,
    titulo: p.titulo,
    icone: p.icone,
    minutos: p.stats.minutosSemana,
    alvo: p.stats.metaSemanalMin,
    pctReal: totalReal ? Math.round((p.stats.minutosSemana / totalReal) * 100) : 0,
    pctAlvo: totalAlvo && p.stats.metaSemanalMin ? Math.round((p.stats.metaSemanalMin / totalAlvo) * 100) : null,
  }));

  return {
    indice,
    media,
    menor,
    dispersao: maior - menor,
    status,
    pilarMaisFraco: fraco && menor < 80 ? { _id: fraco._id, titulo: fraco.titulo, icone: fraco.icone } : null,
    acaoSugerida: fraco && menor < 80 ? fraco.stats.pendencias[0] || null : null,
    totalMinutosSemana: totalReal,
    totalAlvoSemana: totalAlvo || null,
    distribuicao,
  };
}

function normalizePilar(args, current = null) {
  const pick = (key, fallback) => (args[key] !== undefined ? args[key] : fallback);
  const titulo = String(pick('titulo', current?.titulo) || '').trim();
  if (!titulo) throw httpError('Dê um nome ao pilar.');
  const texto = (key, col) => String(pick(key, current?.[col]) || '').trim() || null;
  return {
    titulo,
    icone: String(pick('icone', current?.icone) || '').trim().slice(0, 16) || null,
    capaStorageId: pick('capaStorageId', current?.capa_storage_id) || null,
    motivacao: texto('motivacao', 'motivacao'),
    porque: texto('porque', 'porque'),
    forca: (() => {
      const f = pick('forca', current?.forca) || null;
      if (f && !['autonomia', 'competencia', 'pertencimento'].includes(f)) throw httpError('Força interna inválida.');
      return f;
    })(),
    nivelPiramide: (() => {
      const raw = pick('nivelPiramide', current?.nivel_piramide);
      if (raw === null || raw === undefined || raw === '') return null;
      const n = Math.round(Number(raw));
      if (!(n >= 1 && n <= 5)) throw httpError('Nível da pirâmide de 1 a 5.');
      return n;
    })(),
    metaSemanalMin: (() => {
      const raw = pick('metaSemanalMin', current?.meta_semanal_min);
      if (raw === null || raw === undefined || raw === '') return null;
      const n = Math.round(Number(raw));
      if (!Number.isFinite(n) || n < 0) throw httpError('Tempo-alvo inválido.');
      return n || null;
    })(),
  };
}

// ── Queries ──────────────────────────────────────────────────────────────────

export const alinhamentoPilarQueries = {
  // Pilares com indicadores (cria os 3 pilares padrão no primeiro acesso).
  'alinhamento:listPilares': async (req, args) => {
    const owner = await requireOwner(req);
    await garantirPilaresPadrao(owner);
    const today = todayStr();
    const [pilRes, registros, visRes, topRes] = await Promise.all([
      alinhamentoPool.query(
        `SELECT ${PILLAR_COLS} FROM aln_pillars WHERE owner_email = $1 ORDER BY ordem ASC, created_at ASC`,
        [owner]
      ),
      loadRegistros(owner),
      alinhamentoPool.query(
        `SELECT ${VISION_COLS} FROM aln_visions WHERE owner_email = $1 AND pillar_id IS NOT NULL`,
        [owner]
      ),
      alinhamentoPool.query(
        `SELECT pillar_id, COUNT(*)::int AS n FROM aln_pillar_items WHERE owner_email = $1 GROUP BY pillar_id`,
        [owner]
      ),
    ]);
    const porPilar = (rows) => porChave(rows.filter((r) => r.pillar_id), 'pillar_id');
    const pilarDaMeta = new Map(registros.meta.map((g) => [g.id, g.pillar_id]));
    const metas = porPilar(registros.meta);
    const habs = porPilar(registros.habilidade);
    // Tarefas e hábitos contam em todos os pilares a que servem (pillar_id, pillar_ids ou pilar da meta).
    const tarefas = new Map();
    for (const t of registros.tarefa) {
      for (const pid of pilaresDoRegistro(t, pilarDaMeta)) {
        if (!tarefas.has(pid)) tarefas.set(pid, []);
        tarefas.get(pid).push(t);
      }
    }
    const ckPorTarefa = porChave(registros.checkin, 'task_id');
    const cks = (pid) => (tarefas.get(pid) || []).flatMap((t) => ckPorTarefa.get(t.id) || []);
    const agg = await sonhoAgg(owner);
    const visoes = porChave(
      visRes.rows.map((v) => decorate(v, today, req, agg)),
      'pillarId'
    );
    const topicos = new Map(topRes.rows.map((r) => [r.pillar_id, r.n]));

    const pilares = pilRes.rows.map((row) => ({
      ...pilarOut(req, row),
      totalTopicos: topicos.get(row.id) || 0,
      stats: computePilarStats(
        {
          meta: metas.get(row.id),
          habilidade: habs.get(row.id),
          tarefa: tarefas.get(row.id),
          checkin: cks(row.id),
        },
        visoes.get(row.id) || [],
        row,
        today
      ),
    }));
    // Hábitos ativos sem pilar não entram no equilíbrio de nenhuma área.
    const habitosSemPilar = registros.tarefa.filter((t) => t.diaria && t.ativo !== false && !pilaresDoRegistro(t, pilarDaMeta).size).length;
    // "Cuide de você primeiro": Bem-estar (autonomia) para trás enquanto a Carreira (pertencimento) avança.
    const alertas = [];
    const bem = pilares.filter((p) => p.forca === 'autonomia');
    const carreira = pilares.filter((p) => p.forca === 'pertencimento');
    if (bem.some((p) => p.stats.equilibrioIndice < 50) && carreira.some((p) => p.stats.equilibrioIndice > 70)) {
      alertas.push('🥰 Cuide de você primeiro: o Bem-estar está abaixo de 50% enquanto a Carreira passa de 70%.');
    }
    const semForca = pilares.filter((p) => !p.forca).length;
    if (semForca) alertas.push(`${semForca} pilar(es) sem força interna (Autonomia, Competência ou Pertencimento).`);
    return { pilares, vida: computeVida(pilares), habitosSemPilar, alertas };
  },

  // Página do pilar: indicadores, execução ligada a ele, tópicos e todas as visões (para conectar).
  'alinhamento:getPilar': async (req, args) => {
    const owner = await requireOwner(req);
    const row = await loadPillar(owner, args.id);
    const today = todayStr();
    const [todos, visRes, topRes, valRes] = await Promise.all([
      loadRegistros(owner),
      alinhamentoPool.query(`SELECT ${VISION_COLS} FROM aln_visions WHERE owner_email = $1 ORDER BY created_at ASC`, [
        owner,
      ]),
      alinhamentoPool.query(
        `SELECT id, pillar_id, secao, texto, created_at FROM aln_pillar_items WHERE pillar_id = $1 ORDER BY created_at ASC`,
        [row.id]
      ),
      // Valores (Valores & ID) com a marca de quais este pilar honra.
      alinhamentoPool.query(
        `SELECT v.id, v.nome, v.emoji, v.categoria,
                EXISTS (SELECT 1 FROM aln_valor_links l WHERE l.valor_id = v.id AND l.ref_tipo = 'pilar' AND l.ref_id = $2) AS ligado
           FROM aln_valores v WHERE v.owner_email = $1 ORDER BY v.categoria, v.ordem`,
        [owner, row.id]
      ),
    ]);
    // Mesma regra da lista de pilares: hábitos/tarefas por pillar_id, pillar_ids ou pilar da meta.
    const pilarDaMeta = new Map(todos.meta.map((g) => [g.id, g.pillar_id]));
    const tarefaDoPilar = todos.tarefa.filter((t) => pilaresDoRegistro(t, pilarDaMeta).has(row.id));
    const idsTarefa = new Set(tarefaDoPilar.map((t) => t.id));
    const registros = {
      meta: todos.meta.filter((g) => g.pillar_id === row.id),
      habilidade: todos.habilidade.filter((h) => h.pillar_id === row.id),
      conquista: [],
      tarefa: tarefaDoPilar,
      checkin: todos.checkin.filter((c) => idsTarefa.has(c.task_id)),
    };
    const agg = await sonhoAgg(owner);
    const visoes = visRes.rows.map((v) => decorate(v, today, req, agg));
    const ckPorTarefa = porChave(registros.checkin, 'task_id');
    return {
      pilar: pilarOut(req, row),
      stats: computePilarStats(
        registros,
        visoes.filter((v) => v.pillarId === row.id),
        row,
        today
      ),
      metas: registros.meta.map((r) => registroOut(req, r)),
      habilidades: registros.habilidade.map((r) => registroOut(req, r)),
      tarefas: registros.tarefa.map((r) => tarefaOut(req, r, ckPorTarefa, today)),
      topicos: topRes.rows.map(toConvex),
      valores: valRes.rows.map(toConvex),
      visoes: visoes.map((v) => ({
        _id: v._id,
        titulo: v.titulo,
        tipo: v.tipo,
        icone: v.icone,
        capaUrl: v.capaUrl,
        pillarId: v.pillarId,
        identityId: null,
        dataConquista: v.dataConquista,
        progressoPct: v.sonho ? v.sonho.progresso : v.progressoPct,
        statusJornada: v.statusJornada,
        ativa: v.ativa,
      })),
    };
  },
};

// ── Mutations ────────────────────────────────────────────────────────────────

export const alinhamentoPilarMutations = {
  'alinhamento:createPilar': async (req, args) => {
    const owner = await requireOwner(req);
    const v = normalizePilar(args);
    const res = await alinhamentoPool.query(
      `INSERT INTO aln_pillars (owner_email, titulo, icone, capa_storage_id, motivacao, porque, meta_semanal_min, nivel_piramide, forca, ordem)
       VALUES ($1::varchar, $2, $3, $4, $5, $6, $7, $8, $9,
               (SELECT COALESCE(MAX(ordem), -1) + 1 FROM aln_pillars WHERE owner_email = $1::varchar))
       RETURNING id`,
      [owner, v.titulo, v.icone, v.capaStorageId, v.motivacao, v.porque, v.metaSemanalMin, v.nivelPiramide, v.forca]
    );
    return { _id: res.rows[0].id };
  },

  // Campos parciais (ex.: só { id, porque }).
  'alinhamento:updatePilar': async (req, args) => {
    const owner = await requireOwner(req);
    const current = await loadPillar(owner, args.id);
    const v = normalizePilar(args, current);
    await alinhamentoPool.query(
      `UPDATE aln_pillars SET titulo = $1, icone = $2, capa_storage_id = $3, motivacao = $4, porque = $5,
         meta_semanal_min = $6, nivel_piramide = $9, forca = $10, updated_at = NOW()
       WHERE id = $7 AND owner_email = $8`,
      [v.titulo, v.icone, v.capaStorageId, v.motivacao, v.porque, v.metaSemanalMin, current.id, owner, v.nivelPiramide, v.forca]
    );
    return { _id: current.id };
  },

  'alinhamento:removePilar': async (req, args) => {
    const owner = await requireOwner(req);
    const res = await alinhamentoPool.query(
      'DELETE FROM aln_pillars WHERE id = $1 AND owner_email = $2 RETURNING id',
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Pilar não encontrado.', 404);
    return { success: true };
  },

  // Conecta (pillarId) ou desconecta (null) uma visão de um pilar.
  'alinhamento:conectarPilar': async (req, args) => {
    const owner = await requireOwner(req);
    const pillarId = args.pillarId || null;
    if (pillarId) await loadPillar(owner, pillarId);
    const res = await alinhamentoPool.query(
      'UPDATE aln_visions SET pillar_id = $1, updated_at = NOW() WHERE id = $2 AND owner_email = $3 RETURNING id',
      [pillarId, args.visionId, owner]
    );
    if (!res.rows[0]) throw httpError('Visão não encontrada.', 404);
    return { success: true };
  },

  // Tópicos do pilar (lista de texto).
  'alinhamento:addPilarItem': async (req, args) => {
    const owner = await requireOwner(req);
    const pilar = await loadPillar(owner, args.pillarId);
    const texto = String(args.texto || '').trim();
    if (!texto) throw httpError('Escreva o tópico.');
    const res = await alinhamentoPool.query(
      `INSERT INTO aln_pillar_items (pillar_id, owner_email, secao, texto) VALUES ($1, $2, 'topico', $3) RETURNING id`,
      [pilar.id, owner, texto]
    );
    return { _id: res.rows[0].id };
  },

  'alinhamento:updatePilarItem': async (req, args) => {
    const owner = await requireOwner(req);
    const texto = String(args.texto || '').trim();
    if (!texto) throw httpError('Escreva o tópico.');
    const res = await alinhamentoPool.query(
      'UPDATE aln_pillar_items SET texto = $1 WHERE id = $2 AND owner_email = $3 RETURNING id',
      [texto, args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Tópico não encontrado.', 404);
    return { _id: res.rows[0].id };
  },

  'alinhamento:removePilarItem': async (req, args) => {
    const owner = await requireOwner(req);
    const res = await alinhamentoPool.query(
      'DELETE FROM aln_pillar_items WHERE id = $1 AND owner_email = $2 RETURNING id',
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Tópico não encontrado.', 404);
    return { success: true };
  },
};
