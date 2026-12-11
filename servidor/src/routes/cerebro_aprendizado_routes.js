// ============================================================
// cerebro_aprendizado_routes.js — Segundo Cérebro: Os 3 Níveis do Aprendizado 🧠
//   📋 Conceitos Essenciais (acumule referências) → ⏰ Prática Deliberada (coloque em prática)
//   → 🧙 Maestria (internalize).
//   Alvos: tópicos (pelo nome), estudos das Sementes (H3) e Habilidades do Triforce.
//   Prática deliberada: sessões (o que pratiquei, feedback/erro, ajuste, dificuldade, minutos);
//     minutos em habilidades somam nas horas da habilidade no Triforce.
//   Maestria: explico com minhas palavras · apliquei em projeto real · ensinei alguém ·
//     revisei ao longo do tempo · horas de prática (meta).
//   Revisão espaçada: destaques das sementes e frases em intervalos de 1, 7, 30, 90 e 180 dias.
// ============================================================
import { cerebroPool } from '../db_cerebro.js';
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { requireOwner, httpError, todayStr, optionalDate } from './alinhamento_routes.js';
import { addDaysStr } from './alinhamento_identidade_routes.js';
import { topicosComProva } from './cerebro_pclr_routes.js';

const schemaReady = (async () => {
  try {
    await cerebroPool.query(`
      CREATE TABLE IF NOT EXISTS cer_praticas (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        alvo_tipo VARCHAR(12) NOT NULL,
        alvo_id VARCHAR(120) NOT NULL,
        alvo_nome VARCHAR(255),
        dia DATE NOT NULL,
        minutos INTEGER NOT NULL DEFAULT 0,
        pratiquei TEXT,
        feedback TEXT,
        ajuste TEXT,
        dificuldade SMALLINT,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_cer_praticas_alvo ON cer_praticas(owner_email, alvo_tipo, alvo_id);
      CREATE TABLE IF NOT EXISTS cer_maestria (
        owner_email VARCHAR(255) NOT NULL,
        alvo_tipo VARCHAR(12) NOT NULL,
        alvo_id VARCHAR(120) NOT NULL,
        explicacao TEXT,
        aplicado TEXT,
        ensinei TEXT,
        meta_horas INTEGER,
        nivel_manual VARCHAR(12),
        updated_at TIMESTAMPTZ DEFAULT NOW(),
        PRIMARY KEY (owner_email, alvo_tipo, alvo_id)
      );
      CREATE TABLE IF NOT EXISTS cer_revisoes (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        item_tipo VARCHAR(12) NOT NULL,
        item_ref VARCHAR(200) NOT NULL,
        texto TEXT NOT NULL,
        contexto VARCHAR(255),
        cor VARCHAR(12),
        etapa SMALLINT NOT NULL DEFAULT 0,
        proxima DATE NOT NULL,
        ultima DATE,
        acertos INTEGER NOT NULL DEFAULT 0,
        erros INTEGER NOT NULL DEFAULT 0,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE UNIQUE INDEX IF NOT EXISTS uq_cer_revisoes_ref ON cer_revisoes(owner_email, item_ref);
    `);
  } catch (err) {
    console.error('[Cerebro] Erro ao criar aprendizado:', err.message);
  }
})();

export const TIPOS_ALVO = ['topico', 'semente', 'habilidade'];
export const NIVEIS = ['vazio', 'conceitos', 'pratica', 'maestria'];
const INTERVALOS = [1, 7, 30, 90, 180];
const META_HORAS_PADRAO = 20;
const norm = (s) => String(s || '').trim().toLowerCase();
const q = (sql, params) => cerebroPool.query(sql, params).then((r) => r.rows);
const qa = (sql, params) =>
  alinhamentoPool
    .query(sql, params)
    .then((r) => r.rows)
    .catch(() => []);
const qs = (sql, params) => q(sql, params).catch(() => []);
const texto = (v, max = 5000) => {
  if (v === undefined || v === null) return null;
  const s = String(v).trim();
  return s ? s.slice(0, max) : null;
};
const diasEntre = (a, b) => Math.round((Date.parse(b) - Date.parse(a)) / 86400000);

async function dono(req) {
  await schemaReady;
  return requireOwner(req);
}

// Chave estável de um destaque (semente + texto) para a revisão espaçada.
function hash(s) {
  let h = 0;
  for (const ch of String(s)) h = (Math.imul(31, h) + ch.charCodeAt(0)) | 0;
  return (h >>> 0).toString(36);
}

// ── Dados de base (uma leitura para todos os alvos) ──
async function base(owner) {
  const [livros, cursos, pesquisas, notas, sementes, topicos, praticas, maestria, revisoes, skills, tarefasSkill, itensSkill, conceitos] =
    await Promise.all([
      qs('SELECT id, titulo, status, topicos FROM cer_livros WHERE owner_email = $1', [owner]),
      qs('SELECT id, titulo, status, feito, topicos, skill_ids, task_ids FROM cer_cursos WHERE owner_email = $1', [owner]),
      qs('SELECT id, titulo, status, consumido, topicos, skill_ids FROM cer_pesquisas WHERE owner_email = $1', [owner]),
      qs(`SELECT id, tags, status_insight FROM cer_notas WHERE owner_email = $1 AND array_length(tags, 1) > 0`, [owner]),
      qs(
        `SELECT id, parent_id, nivel, titulo, icone, length(COALESCE(conteudo, '')) AS tamanho,
                jsonb_array_length(destaques) AS n_destaques, jsonb_array_length(links) + jsonb_array_length(arquivos) AS n_anexos
           FROM cer_sementes WHERE owner_email = $1`,
        [owner]
      ),
      qs('SELECT id, nome, descricao, skill_ids FROM cer_topicos WHERE owner_email = $1', [owner]),
      qs('SELECT alvo_tipo, alvo_id, dia::text AS dia, minutos FROM cer_praticas WHERE owner_email = $1', [owner]),
      qs('SELECT * FROM cer_maestria WHERE owner_email = $1', [owner]),
      qs('SELECT item_ref, etapa, acertos FROM cer_revisoes WHERE owner_email = $1', [owner]),
      qa('SELECT id, nome, tipo, status, horas::float8 AS horas, goal_id FROM aln_skills WHERE owner_email = $1', [owner]),
      qa('SELECT skill_id, COUNT(*) FILTER (WHERE feita_em IS NOT NULL)::int AS feitas FROM aln_tasks WHERE owner_email = $1 AND skill_id IS NOT NULL GROUP BY skill_id', [owner]),
      qa('SELECT skill_id, COUNT(*)::int AS n FROM aln_skill_items WHERE owner_email = $1 GROUP BY skill_id', [owner]),
      qs('SELECT topico FROM cer_conceitos WHERE owner_email = $1 AND topico IS NOT NULL', [owner]),
    ]);
  return { livros, cursos, pesquisas, notas, sementes, topicos, praticas, maestria, revisoes, skills, tarefasSkill, itensSkill, conceitos };
}

// Avalia um alvo: referências, práticas, critérios de maestria e nível.
function avaliar(tipo, alvo, b) {
  const id = tipo === 'topico' ? norm(alvo.nome) : alvo.id;
  const m = b.maestria.find((x) => x.alvo_tipo === tipo && x.alvo_id === id) || {};
  const pr = b.praticas.filter((p) => p.alvo_tipo === tipo && p.alvo_id === id);
  const minutosPratica = pr.reduce((a, p) => a + (p.minutos || 0), 0);
  const diasPratica = [...new Set(pr.map((p) => p.dia))].sort();
  const espacada = pr.length >= 3 && diasPratica.length >= 2 && diasEntre(diasPratica[0], diasPratica[diasPratica.length - 1]) >= 14;
  let referencias = 0;
  let aplicadoAuto = 0;
  let explicadoAuto = false;
  let revisadoAuto = false;
  let horasExtras = 0;
  const tem = (arr) => (arr || []).some((t) => norm(t) === id);

  if (tipo === 'topico') {
    referencias = b.livros.filter((l) => tem(l.topicos)).length + b.cursos.filter((c) => tem(c.topicos)).length +
      b.pesquisas.filter((p) => tem(p.topicos)).length + (b.conceitos || []).filter((c) => norm(c.topico) === id).length;
    aplicadoAuto = b.pesquisas.filter((p) => tem(p.topicos) && p.status === 'aplicada').length +
      b.notas.filter((n) => tem(n.tags) && ['aplicado', 'validado'].includes(n.status_insight)).length;
    const cad = b.topicos.find((t) => norm(t.nome) === id);
    explicadoAuto = (cad?.descricao || '').length >= 140;
  } else if (tipo === 'semente') {
    referencias = (alvo.n_destaques || 0) + (alvo.n_anexos || 0) + (alvo.tamanho > 0 ? 1 : 0);
    explicadoAuto = (alvo.tamanho || 0) >= 300;
    const revs = b.revisoes.filter((r) => r.item_ref.startsWith(`semente:${alvo.id}:`));
    revisadoAuto = revs.length > 0 && revs.every((r) => r.etapa >= 2);
  } else {
    referencias = (b.itensSkill.find((x) => x.skill_id === alvo.id)?.n || 0) +
      b.cursos.filter((c) => (c.skill_ids || []).includes(alvo.id)).length +
      b.pesquisas.filter((p) => (p.skill_ids || []).includes(alvo.id)).length;
    aplicadoAuto = b.tarefasSkill.find((x) => x.skill_id === alvo.id)?.feitas || 0;
    // Horas da habilidade no Triforce já incluem as práticas registradas aqui (somadas ao salvar).
    horasExtras = Math.max(0, (Number(alvo.horas) || 0) - minutosPratica / 60);
  }
  const horas = Math.round((minutosPratica / 60 + horasExtras) * 10) / 10;
  const metaHoras = m.meta_horas || META_HORAS_PADRAO;
  const criterios = [
    {
      chave: 'explico',
      label: '✍️ Explico com as minhas palavras',
      ok: explicadoAuto || (m.explicacao || '').length >= 140,
      detalhe: tipo === 'semente' ? 'Conteúdo da semente com 300+ caracteres, ou a explicação abaixo.' : 'Escreva a explicação (técnica Feynman) abaixo.',
    },
    {
      chave: 'apliquei',
      label: '🛠️ Apliquei num projeto real',
      ok: aplicadoAuto > 0 || !!texto(m.aplicado),
      detalhe: aplicadoAuto > 0 ? `${aplicadoAuto} evidência(s) automática(s) (tarefas, pesquisas ou insights aplicados).` : 'Descreva onde aplicou, ou conclua uma tarefa/insight ligado.',
    },
    { chave: 'ensinei', label: '🗣️ Ensinei alguém', ok: !!texto(m.ensinei), detalhe: 'Conteúdo, mentoria, explicação para alguém.' },
    {
      chave: 'revisei',
      label: '🔁 Revisei ao longo do tempo',
      ok: revisadoAuto || espacada,
      detalhe: 'Revisões espaçadas em dia, ou 3+ práticas espalhadas por 14+ dias.',
    },
    { chave: 'horas', label: `⏱️ ${metaHoras}h de prática`, ok: horas >= metaHoras, detalhe: `${horas}h de ${metaHoras}h.` },
  ];
  const cumpridos = criterios.filter((c) => c.ok).length;
  let nivel = 'vazio';
  if (referencias > 0) nivel = 'conceitos';
  if (pr.length > 0 || aplicadoAuto > 0 || texto(m.aplicado)) nivel = 'pratica';
  if (cumpridos === criterios.length) nivel = 'maestria';
  if (m.nivel_manual && NIVEIS.includes(m.nivel_manual)) nivel = m.nivel_manual;
  let proximo = null;
  if (nivel === 'vazio') proximo = 'Acumule referências: ligue livros, cursos, pesquisas ou escreva o conteúdo.';
  else if (nivel === 'conceitos') proximo = 'Só teoria até aqui: registre a primeira prática deliberada.';
  else if (nivel === 'pratica') proximo = `Rumo à maestria: falta ${criterios.filter((c) => !c.ok).map((c) => c.label.replace(/^\S+\s/, '').toLowerCase()).join(', ')}.`;
  return {
    tipo,
    id,
    nome: tipo === 'topico' ? alvo.nome : tipo === 'semente' ? alvo.titulo : alvo.nome,
    icone: alvo.icone || null,
    nivel,
    manual: !!m.nivel_manual,
    referencias,
    praticas: pr.length,
    minutosPratica,
    horas,
    metaHoras,
    criterios,
    cumpridos,
    proximo,
    explicacao: m.explicacao || null,
    aplicado: m.aplicado || null,
    ensinei: m.ensinei || null,
  };
}

function alvos(b) {
  const nomes = new Map();
  for (const t of b.topicos) nomes.set(norm(t.nome), t.nome);
  for (const item of [...b.livros, ...b.cursos, ...b.pesquisas]) for (const t of item.topicos || []) if (!nomes.has(norm(t))) nomes.set(norm(t), t);
  return {
    topicos: [...nomes.values()].map((nome) => avaliar('topico', { nome }, b)),
    estudos: b.sementes.filter((s) => s.nivel === 3).map((s) => avaliar('semente', s, b)),
    habilidades: b.skills.map((s) => avaliar('habilidade', s, b)),
  };
}

function encontrar(b, tipo, id) {
  if (tipo === 'topico') {
    const t = b.topicos.find((x) => norm(x.nome) === norm(id));
    return { nome: t?.nome || String(id) };
  }
  if (tipo === 'semente') return b.sementes.find((s) => s.id === id);
  return b.skills.find((s) => s.id === id);
}

// Sincroniza a fila de revisão com os destaques das sementes e as frases (sem duplicar).
async function sincronizarRevisoes(owner) {
  const today = todayStr();
  const [sementes, frases, atuais] = await Promise.all([
    qs('SELECT id, titulo, destaques FROM cer_sementes WHERE owner_email = $1', [owner]),
    qs('SELECT id, texto, autor, mostrar FROM cer_frases WHERE owner_email = $1', [owner]),
    qs('SELECT item_ref FROM cer_revisoes WHERE owner_email = $1', [owner]),
  ]);
  const existentes = new Set(atuais.map((r) => r.item_ref));
  const novos = [];
  for (const s of sementes) {
    for (const d of s.destaques || []) {
      if (!d?.texto) continue;
      const ref = `semente:${s.id}:${hash(d.texto)}`;
      if (!existentes.has(ref)) novos.push([ref, 'destaque', d.texto, s.titulo, d.cor || null]);
    }
  }
  for (const f of frases) {
    const ref = `frase:${f.id}`;
    if (!existentes.has(ref)) novos.push([ref, 'frase', f.texto, f.autor || null, null]);
  }
  // Conceitos: frente = nome, verso = definição.
  const conceitos = await qs('SELECT id, nome, definicao FROM cer_conceitos WHERE owner_email = $1 AND definicao IS NOT NULL', [owner]);
  for (const c of conceitos) {
    const ref = `conceito:${c.id}`;
    if (!existentes.has(ref)) novos.push([ref, 'conceito', c.definicao, c.nome, null]);
  }
  for (const [ref, tipo, t, ctx, cor] of novos) {
    await q(
      `INSERT INTO cer_revisoes (owner_email, item_tipo, item_ref, texto, contexto, cor, proxima) VALUES ($1,$2,$3,$4,$5,$6,$7)
       ON CONFLICT (owner_email, item_ref) DO NOTHING`,
      [owner, tipo, ref, String(t).slice(0, 2000), ctx ? String(ctx).slice(0, 255) : null, cor, today]
    );
  }
  return novos.length;
}

export const cerebroAprendizadoQueries = {
  // A pirâmide: alvos por nível, sugestões de próximo passo e revisões de hoje.
  'cerebro:aprendizado': async (req) => {
    const owner = await dono(req);
    const today = todayStr();
    const b = await base(owner);
    const a = alvos(b);
    await sincronizarRevisoes(owner).catch(() => 0);
    const revisoesHoje = (await qs('SELECT COUNT(*)::int AS n FROM cer_revisoes WHERE owner_email = $1 AND proxima <= $2::date', [owner, today]))[0]?.n || 0;
    const todos = [...a.topicos, ...a.estudos, ...a.habilidades];
    const contar = (lista) => Object.fromEntries(NIVEIS.map((n) => [n, lista.filter((x) => x.nivel === n).length]));
    const sugestoes = [];
    const soTeoria = todos.filter((x) => x.nivel === 'conceitos').sort((x, y) => y.referencias - x.referencias);
    if (soTeoria.length) sugestoes.push(`⏰ ${soTeoria.length} só com teoria — comece praticando: ${soTeoria.slice(0, 3).map((x) => x.nome).join(', ')}.`);
    const quase = todos.filter((x) => x.nivel === 'pratica' && x.cumpridos >= 3);
    if (quase.length) sugestoes.push(`🧙 Perto da maestria: ${quase.slice(0, 3).map((x) => `${x.nome} (${x.cumpridos}/5)`).join(', ')}.`);
    if (revisoesHoje) sugestoes.push(`🔁 ${revisoesHoje} item(ns) para revisar hoje — internalize.`);
    const recentes = await qs(
      `SELECT id, alvo_tipo, alvo_id, alvo_nome, dia::text AS dia, minutos, pratiquei FROM cer_praticas WHERE owner_email = $1
        ORDER BY dia DESC, created_at DESC LIMIT 8`,
      [owner]
    );
    return {
      niveis: { topicos: contar(a.topicos), estudos: contar(a.estudos), habilidades: contar(a.habilidades), total: contar(todos) },
      alvos: todos.sort((x, y) => NIVEIS.indexOf(y.nivel) - NIVEIS.indexOf(x.nivel) || y.cumpridos - x.cumpridos),
      sugestoes,
      revisoesHoje,
      minutosSemana: b.praticas.filter((p) => p.dia >= addDaysStr(today, -6)).reduce((s, p) => s + (p.minutos || 0), 0),
      praticasRecentes: recentes.map(toConvex),
    };
  },

  // Um alvo: nível, critérios de maestria, campos manuais e práticas.
  'cerebro:nivelAlvo': async (req, args) => {
    const owner = await dono(req);
    if (!TIPOS_ALVO.includes(args?.tipo)) throw httpError('Tipo inválido.');
    const b = await base(owner);
    const alvo = encontrar(b, args.tipo, args.id);
    if (!alvo) throw httpError('Não encontrado.', 404);
    const av = avaliar(args.tipo, alvo, b);
    const praticas = await q(
      `SELECT id, dia::text AS dia, minutos, pratiquei, feedback, ajuste, dificuldade, created_at FROM cer_praticas
        WHERE owner_email = $1 AND alvo_tipo = $2 AND alvo_id = $3 ORDER BY dia DESC, created_at DESC`,
      [owner, args.tipo, av.id]
    );
    return { ...av, sessoes: praticas.map(toConvex) };
  },

  'cerebro:revisoesHoje': async (req) => {
    const owner = await dono(req);
    await sincronizarRevisoes(owner);
    // Prova chegando: conceitos dos tópicos da disciplina entram antes (mesmo que a próxima revisão seja depois).
    const prova = await topicosComProva(owner).catch(() => []);
    const prioridade = prova.length
      ? (await qs('SELECT id FROM cer_conceitos WHERE owner_email = $1 AND lower(topico) = ANY($2::text[])', [owner, prova])).map((c) => `conceito:${c.id}`)
      : [];
    const rows = await q(
      `SELECT id, item_tipo, item_ref, texto, contexto, cor, etapa, acertos, erros, proxima::text AS proxima,
              (item_ref = ANY($3::text[])) AS prioritario FROM cer_revisoes
        WHERE owner_email = $1 AND (proxima <= $2::date OR (item_ref = ANY($3::text[]) AND (ultima IS NULL OR ultima < $2::date)))
        ORDER BY (item_ref = ANY($3::text[])) DESC, etapa, proxima, random() LIMIT 25`,
      [owner, todayStr(), prioridade]
    );
    const total = (await q('SELECT COUNT(*)::int AS n FROM cer_revisoes WHERE owner_email = $1 AND proxima <= $2::date', [owner, todayStr()]))[0].n;
    return { itens: rows.map(toConvex), total };
  },
};

export const cerebroAprendizadoMutations = {
  // { tipo, id, nome?, dia?, minutos, pratiquei?, feedback?, ajuste?, dificuldade? }
  'cerebro:salvarPratica': async (req, args) => {
    const owner = await dono(req);
    if (!TIPOS_ALVO.includes(args?.tipo)) throw httpError('Tipo inválido.');
    const alvoId = args.tipo === 'topico' ? norm(args.id) : String(args.id || '');
    if (!alvoId) throw httpError('Escolha o que você praticou.');
    const minutos = Math.max(0, Math.min(1440, Math.round(Number(args.minutos) || 0)));
    const pratiquei = texto(args.pratiquei);
    if (!pratiquei && !minutos) throw httpError('Descreva o que praticou ou informe os minutos.');
    const dific = args.dificuldade == null || args.dificuldade === '' ? null : Math.max(1, Math.min(5, Math.round(Number(args.dificuldade))));
    const r = await q(
      `INSERT INTO cer_praticas (owner_email, alvo_tipo, alvo_id, alvo_nome, dia, minutos, pratiquei, feedback, ajuste, dificuldade)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) RETURNING id`,
      [owner, args.tipo, alvoId, texto(args.nome, 255), optionalDate(args.dia, 'Dia') || todayStr(), minutos, pratiquei,
        texto(args.feedback), texto(args.ajuste), dific]
    );
    // Prática em habilidade soma nas horas da habilidade no Triforce.
    if (args.tipo === 'habilidade' && minutos) {
      await qa('UPDATE aln_skills SET horas = COALESCE(horas, 0) + $1 WHERE id = $2 AND owner_email = $3', [minutos / 60, alvoId, owner]);
    }
    return { id: r[0].id };
  },

  'cerebro:excluirPratica': async (req, args) => {
    const owner = await dono(req);
    const p = (await q('SELECT alvo_tipo, alvo_id, minutos FROM cer_praticas WHERE id = $1 AND owner_email = $2', [args?.id, owner]))[0];
    if (!p) return { success: true };
    await q('DELETE FROM cer_praticas WHERE id = $1 AND owner_email = $2', [args.id, owner]);
    if (p.alvo_tipo === 'habilidade' && p.minutos) {
      await qa('UPDATE aln_skills SET horas = GREATEST(0, COALESCE(horas, 0) - $1) WHERE id = $2 AND owner_email = $3', [p.minutos / 60, p.alvo_id, owner]);
    }
    return { success: true };
  },

  // { tipo, id, explicacao?, aplicado?, ensinei?, metaHoras?, nivelManual? (null = automático) }
  'cerebro:salvarMaestria': async (req, args) => {
    const owner = await dono(req);
    if (!TIPOS_ALVO.includes(args?.tipo)) throw httpError('Tipo inválido.');
    const alvoId = args.tipo === 'topico' ? norm(args.id) : String(args.id || '');
    const cur = (await q('SELECT * FROM cer_maestria WHERE owner_email = $1 AND alvo_tipo = $2 AND alvo_id = $3', [owner, args.tipo, alvoId]))[0] || {};
    const pick = (k, col) => (args[k] !== undefined ? args[k] : cur[col]);
    const meta = pick('metaHoras', 'meta_horas');
    const nivelManual = pick('nivelManual', 'nivel_manual');
    await q(
      `INSERT INTO cer_maestria (owner_email, alvo_tipo, alvo_id, explicacao, aplicado, ensinei, meta_horas, nivel_manual, updated_at)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,NOW())
       ON CONFLICT (owner_email, alvo_tipo, alvo_id) DO UPDATE SET explicacao = EXCLUDED.explicacao, aplicado = EXCLUDED.aplicado,
         ensinei = EXCLUDED.ensinei, meta_horas = EXCLUDED.meta_horas, nivel_manual = EXCLUDED.nivel_manual, updated_at = NOW()`,
      [
        owner,
        args.tipo,
        alvoId,
        texto(pick('explicacao', 'explicacao'), 20000),
        texto(pick('aplicado', 'aplicado')),
        texto(pick('ensinei', 'ensinei')),
        meta == null || meta === '' ? null : Math.max(1, Math.min(10000, Math.round(Number(meta)))),
        NIVEIS.includes(nivelManual) ? nivelManual : null,
      ]
    );
    return { success: true };
  },

  // Revisão espaçada: { id, lembrei } → avança (1·7·30·90·180 dias) ou volta para amanhã.
  'cerebro:responderRevisao': async (req, args) => {
    const owner = await dono(req);
    const r = (await q('SELECT id, etapa FROM cer_revisoes WHERE id = $1 AND owner_email = $2', [args?.id, owner]))[0];
    if (!r) throw httpError('Item não encontrado.', 404);
    const today = todayStr();
    const lembrei = args.lembrei !== false;
    const etapa = lembrei ? Math.min(INTERVALOS.length - 1, r.etapa + 1) : 0;
    const proxima = addDaysStr(today, lembrei ? INTERVALOS[Math.min(r.etapa, INTERVALOS.length - 1)] : 1);
    await q(
      `UPDATE cer_revisoes SET etapa = $1, proxima = $2, ultima = $3, acertos = acertos + $4, erros = erros + $5 WHERE id = $6`,
      [etapa, proxima, today, lembrei ? 1 : 0, lembrei ? 0 : 1, r.id]
    );
    return { proxima, etapa };
  },
};
