// ============================================================
// cerebro_acervo_routes.js — Segundo Cérebro: Frases 💬 · Insights 💡 · Sementes do Conhecimento 🌱
//   Frases: banco central (nº, dia do ano, mostrar, categoria, livro, fonte, pesquisa, criação) + frase do dia
//     e importação das frases já guardadas em livros, pesquisas e fontes.
//   Insights: as notas com a tag "insight" ganham categoria, data, status, tipo, KPI de produtos e conexões
//     com o Triforce (plano de ação, produtos & serviços, reuniões & sprints, produção de conteúdo) e tópicos.
//   Sementes: árvore H1 (grande área) → H2 (sub-área) → H3 (estudo), com conteúdo, destaques por cor
//     (laranja = conceito principal, vermelho = + importante, amarelo = exemplo/dado), links e arquivos.
// ============================================================
import { cerebroPool } from '../db_cerebro.js';
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { requireOwner, httpError, todayStr, optionalDate } from './alinhamento_routes.js';

const schemaReady = (async () => {
  try {
    await cerebroPool.query(`
      CREATE TABLE IF NOT EXISTS cer_frases (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        numero INTEGER NOT NULL,
        texto TEXT NOT NULL,
        autor VARCHAR(255),
        categoria VARCHAR(80),
        mostrar BOOLEAN NOT NULL DEFAULT TRUE,
        dia_ano SMALLINT,
        livro_id UUID,
        fonte_id UUID,
        pesquisa_id UUID,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_cer_frases_owner ON cer_frases(owner_email, numero);
      CREATE TABLE IF NOT EXISTS cer_sementes (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        parent_id UUID REFERENCES cer_sementes(id) ON DELETE CASCADE,
        nivel SMALLINT NOT NULL DEFAULT 1,
        titulo VARCHAR(255) NOT NULL,
        icone VARCHAR(16),
        conteudo TEXT,
        destaques JSONB NOT NULL DEFAULT '[]'::jsonb,
        links JSONB NOT NULL DEFAULT '[]'::jsonb,
        arquivos JSONB NOT NULL DEFAULT '[]'::jsonb,
        ordem INTEGER NOT NULL DEFAULT 0,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_cer_sementes_owner ON cer_sementes(owner_email, parent_id, ordem);
    `);
    // Insights estendem cer_notas (criada por cerebro_routes.js): espera a tabela existir no primeiro boot.
    for (let i = 0; i < 20; i++) {
      const t = await cerebroPool.query("SELECT to_regclass('cer_notas') AS t");
      if (t.rows[0].t) break;
      await new Promise((r) => setTimeout(r, 500));
    }
    await cerebroPool.query(`
      ALTER TABLE cer_notas ADD COLUMN IF NOT EXISTS categoria VARCHAR(80);
      ALTER TABLE cer_notas ADD COLUMN IF NOT EXISTS data_insight DATE;
      ALTER TABLE cer_notas ADD COLUMN IF NOT EXISTS status_insight VARCHAR(20);
      ALTER TABLE cer_notas ADD COLUMN IF NOT EXISTS tipo_insight VARCHAR(20);
      ALTER TABLE cer_notas ADD COLUMN IF NOT EXISTS kpi TEXT;
      ALTER TABLE cer_notas ADD COLUMN IF NOT EXISTS project_id VARCHAR(64);
      ALTER TABLE cer_notas ADD COLUMN IF NOT EXISTS produto_ids TEXT[] NOT NULL DEFAULT '{}';
      ALTER TABLE cer_notas ADD COLUMN IF NOT EXISTS conteudo_ids TEXT[] NOT NULL DEFAULT '{}';
      ALTER TABLE cer_notas ADD COLUMN IF NOT EXISTS reuniao_ids TEXT[] NOT NULL DEFAULT '{}';
    `);
  } catch (err) {
    console.error('[Cerebro] Erro ao criar frases/insights/sementes:', err.message);
  }
})();

export const STATUS_INSIGHT = ['novo', 'em_analise', 'testando', 'aplicado', 'medido', 'validado', 'descartado'];
export const TIPOS_INSIGHT = ['ideia', 'aprendizado', 'oportunidade', 'problema', 'melhoria', 'feedback', 'tendencia'];
export const CORES_DESTAQUE = ['laranja', 'vermelho', 'amarelo'];
const UUID = /^[0-9a-f-]{36}$/i;
const norm = (s) => String(s || '').trim().toLowerCase();
const q = (sql, params) => cerebroPool.query(sql, params).then((r) => r.rows);
const qa = (sql, params) =>
  alinhamentoPool
    .query(sql, params)
    .then((r) => r.rows)
    .catch(() => []);
const texto = (v, max = 255) => {
  if (v === undefined || v === null) return null;
  const s = String(v).trim();
  return s ? s.slice(0, max) : null;
};
const tags = (v, max = 80) => {
  if (!Array.isArray(v)) return [];
  const vistos = new Set();
  const out = [];
  for (const raw of v) {
    const t = String(raw ?? '').trim().slice(0, max);
    if (!t || vistos.has(t.toLowerCase())) continue;
    vistos.add(t.toLowerCase());
    out.push(t);
  }
  return out;
};
const ids = (v) => tags(v, 64).filter((x) => UUID.test(x));
const uuidOuNull = (v) => (v && UUID.test(String(v)) ? String(v) : null);

async function dono(req) {
  await schemaReady;
  return requireOwner(req);
}

// Dia do ano (1–366) de uma data YYYY-MM-DD.
function diaDoAno(dia) {
  const [y, m, d] = dia.split('-').map(Number);
  return Math.floor((Date.UTC(y, m - 1, d) - Date.UTC(y, 0, 1)) / 86400000) + 1;
}

// ── Frases ──────────────────────────────────────────────────────────────────

const FRASE_COLS = `f.id, f.numero, f.texto, f.autor, f.categoria, f.mostrar, f.dia_ano, f.livro_id, f.fonte_id, f.pesquisa_id,
  f.created_at, f.updated_at, l.titulo AS livro, l.autor AS livro_autor, fo.nome AS fonte, p.titulo AS pesquisa`;
const FRASE_FROM = `cer_frases f
  LEFT JOIN cer_livros l ON l.id = f.livro_id
  LEFT JOIN cer_fontes fo ON fo.id = f.fonte_id
  LEFT JOIN cer_pesquisas p ON p.id = f.pesquisa_id`;

async function listarFrases(owner) {
  const rows = await q(`SELECT ${FRASE_COLS} FROM ${FRASE_FROM} WHERE f.owner_email = $1 ORDER BY f.numero`, [owner]).catch(() =>
    q(`SELECT f.*, NULL AS livro, NULL AS livro_autor, NULL AS fonte, NULL AS pesquisa FROM cer_frases f WHERE f.owner_email = $1 ORDER BY f.numero`, [owner])
  );
  // Rotação: as frases com "mostrar" se revezam, uma por dia; dia do ano fixo tem prioridade.
  const rotacao = rows.filter((r) => r.mostrar && !r.dia_ano);
  return rows.map((r) => {
    const pos = rotacao.findIndex((x) => x.id === r.id);
    return {
      ...toConvex(r),
      diaDoAno: r.dia_ano ?? (pos >= 0 && rotacao.length ? (pos % 366) + 1 : null),
      fixo: !!r.dia_ano,
      dataCriacao: r.created_at,
    };
  });
}

function fraseDoDia(frases, dia = todayStr()) {
  const doy = diaDoAno(dia);
  const fixa = frases.find((f) => f.mostrar && f.fixo && f.diaDoAno === doy);
  if (fixa) return { frase: fixa, diaDoAno: doy };
  const rot = frases.filter((f) => f.mostrar && !f.fixo);
  return { frase: rot.length ? rot[(doy - 1) % rot.length] : null, diaDoAno: doy };
}

// ── Insights ────────────────────────────────────────────────────────────────

const INSIGHT_COLS = `id, titulo, texto, tags, fixada, origem, categoria, data_insight::text AS data_insight, status_insight,
  tipo_insight, kpi, project_id, produto_ids, conteudo_ids, reuniao_ids, created_at, updated_at`;

async function triforceInsights(owner) {
  const [projetos, itens, conteudos] = await Promise.all([
    qa(
      `SELECT id, titulo, icone, status FROM aln_projects WHERE owner_email = $1
        ORDER BY (status IN ('concluido','cancelado')), created_at DESC`,
      [owner]
    ),
    qa(
      `SELECT i.id, i.tipo, i.titulo, i.data::text AS data, p.titulo AS projeto FROM aln_project_items i
         JOIN aln_projects p ON p.id = i.project_id
        WHERE i.owner_email = $1 AND i.tipo IN ('produto','reuniao','sprint') ORDER BY i.data DESC NULLS LAST, i.created_at DESC`,
      [owner]
    ),
    qa(
      `SELECT id, titulo, status_conteudo, tipo_conteudo FROM aln_tasks
        WHERE owner_email = $1 AND (tipo_tarefa = 'conteudo' OR tipo_conteudo IS NOT NULL) ORDER BY created_at DESC LIMIT 100`,
      [owner]
    ),
  ]);
  return {
    projetos: projetos.map((p) => ({ _id: p.id, titulo: p.titulo, icone: p.icone, status: p.status })),
    produtos: itens.filter((i) => i.tipo === 'produto').map((i) => ({ _id: i.id, titulo: i.titulo, sub: i.projeto })),
    reunioes: itens
      .filter((i) => i.tipo !== 'produto')
      .map((i) => ({ _id: i.id, titulo: i.titulo, sub: `${i.tipo === 'sprint' ? 'Sprint' : 'Reunião'}${i.projeto ? ` · ${i.projeto}` : ''}${i.data ? ` · ${i.data.split('-').reverse().join('/')}` : ''}` })),
    conteudos: conteudos.map((t) => ({ _id: t.id, titulo: t.titulo, sub: [t.tipo_conteudo, t.status_conteudo].filter(Boolean).join(' · ') || null })),
  };
}

function insightOut(n, tf) {
  const pick = (lista, arr) => (arr || []).map((id) => lista.find((x) => x._id === id)).filter(Boolean);
  return {
    ...toConvex(n),
    topicos: (n.tags || []).filter((t) => norm(t) !== 'insight'),
    planoAcao: tf.projetos.find((p) => p._id === n.project_id) || null,
    produtos: pick(tf.produtos, n.produto_ids),
    reunioes: pick(tf.reunioes, n.reuniao_ids),
    conteudos: pick(tf.conteudos, n.conteudo_ids),
    dataInsight: n.data_insight || String(n.created_at instanceof Date ? n.created_at.toISOString() : n.created_at).slice(0, 10),
    status: n.status_insight || 'novo',
    tipo: n.tipo_insight || null,
    ultimaEdicao: n.updated_at,
  };
}

// ── Sementes ────────────────────────────────────────────────────────────────

const SEMENTE_COLS = `id, parent_id, nivel, titulo, icone, conteudo, destaques, links, arquivos, ordem, created_at, updated_at`;
const destaques = (v) =>
  (Array.isArray(v) ? v : [])
    .map((d) => ({ texto: texto(d?.texto, 2000), cor: CORES_DESTAQUE.includes(d?.cor) ? d.cor : 'laranja' }))
    .filter((d) => d.texto)
    .slice(0, 200);
const links = (v) =>
  (Array.isArray(v) ? v : [])
    .map((l) => ({ titulo: texto(l?.titulo, 255), url: texto(l?.url, 1000) }))
    .filter((l) => l.url && /^https?:\/\/\S+$/i.test(l.url))
    .slice(0, 100);
const arquivos = (v) =>
  (Array.isArray(v) ? v : [])
    .map((a) => ({
      storageId: texto(a?.storageId),
      nome: texto(a?.nome) || texto(a?.storageId),
      mime: texto(a?.mime, 120),
      tamanho: Number.isFinite(Number(a?.tamanho)) ? Number(a.tamanho) : null,
    }))
    .filter((a) => a.storageId)
    .slice(0, 50);

export const cerebroAcervoQueries = {
  'cerebro:listFrases': async (req) => {
    const owner = await dono(req);
    const [frases, livros, fontes, pesquisas] = await Promise.all([
      listarFrases(owner),
      q('SELECT id, titulo, autor FROM cer_livros WHERE owner_email = $1 ORDER BY titulo', [owner]),
      q('SELECT id, nome FROM cer_fontes WHERE owner_email = $1 ORDER BY nome', [owner]).catch(() => []),
      q('SELECT id, titulo FROM cer_pesquisas WHERE owner_email = $1 ORDER BY updated_at DESC', [owner]).catch(() => []),
    ]);
    const hoje = fraseDoDia(frases);
    // Frases ainda guardadas só dentro de livros/pesquisas/fontes (para importar).
    const existentes = new Set(frases.map((f) => norm(f.texto)));
    const [fl, fp, ff] = await Promise.all([
      q('SELECT frases FROM cer_livros WHERE owner_email = $1', [owner]),
      q('SELECT frases FROM cer_pesquisas WHERE owner_email = $1', [owner]).catch(() => []),
      q('SELECT frases FROM cer_fontes WHERE owner_email = $1', [owner]).catch(() => []),
    ]);
    const paraImportar = [...fl, ...fp, ...ff]
      .flatMap((r) => r.frases || [])
      .filter((f) => f?.texto && !existentes.has(norm(f.texto))).length;
    return {
      frases,
      fraseDoDia: hoje.frase,
      diaDoAno: hoje.diaDoAno,
      categorias: [...new Set(frases.map((f) => f.categoria).filter(Boolean))].sort((a, b) => a.localeCompare(b, 'pt-BR')),
      paraImportar,
      opcoes: {
        livros: livros.map((l) => ({ _id: l.id, titulo: l.titulo, sub: l.autor })),
        fontes: fontes.map((f) => ({ _id: f.id, titulo: f.nome })),
        pesquisas: pesquisas.map((p) => ({ _id: p.id, titulo: p.titulo })),
      },
    };
  },

  'cerebro:fraseDoDia': async (req) => {
    const owner = await dono(req);
    return fraseDoDia(await listarFrases(owner));
  },

  'cerebro:listInsights': async (req) => {
    const owner = await dono(req);
    const [rows, tf] = await Promise.all([
      q(`SELECT ${INSIGHT_COLS} FROM cer_notas WHERE owner_email = $1 AND 'insight' = ANY(tags) ORDER BY COALESCE(data_insight, created_at::date) DESC, updated_at DESC`, [owner]),
      triforceInsights(owner),
    ]);
    const insights = rows.map((n) => insightOut(n, tf));
    return {
      insights,
      resumo: Object.fromEntries(STATUS_INSIGHT.map((s) => [s, insights.filter((i) => i.status === s).length])),
      categorias: [...new Set(insights.map((i) => i.categoria).filter(Boolean))].sort((a, b) => a.localeCompare(b, 'pt-BR')),
      topicos: [...new Set(insights.flatMap((i) => i.topicos))].sort((a, b) => a.localeCompare(b, 'pt-BR')),
      opcoes: tf,
    };
  },

  // Sumário: todas as sementes (sem conteúdo) para montar a árvore H1 → H2 → H3.
  'cerebro:listSementes': async (req) => {
    const owner = await dono(req);
    const rows = await q(
      `SELECT id, parent_id, nivel, titulo, icone, ordem, updated_at,
              jsonb_array_length(destaques) AS n_destaques, jsonb_array_length(links) + jsonb_array_length(arquivos) AS n_anexos,
              length(COALESCE(conteudo, '')) AS tamanho
         FROM cer_sementes WHERE owner_email = $1 ORDER BY nivel, ordem, created_at`,
      [owner]
    );
    return { sementes: rows.map(toConvex) };
  },

  'cerebro:getSemente': async (req, args) => {
    const owner = await dono(req);
    const s = (await q(`SELECT ${SEMENTE_COLS} FROM cer_sementes WHERE id = $1 AND owner_email = $2`, [args?.id, owner]))[0];
    if (!s) throw httpError('Semente não encontrada.', 404);
    const [filhos, trilha] = await Promise.all([
      q('SELECT id, nivel, titulo, icone, ordem FROM cer_sementes WHERE parent_id = $1 AND owner_email = $2 ORDER BY ordem, created_at', [s.id, owner]),
      q(
        `WITH RECURSIVE t AS (
           SELECT id, parent_id, titulo, nivel FROM cer_sementes WHERE id = $1
           UNION ALL SELECT c.id, c.parent_id, c.titulo, c.nivel FROM cer_sementes c JOIN t ON c.id = t.parent_id)
         SELECT id, titulo, nivel FROM t WHERE id <> $1 ORDER BY nivel`,
        [s.id]
      ),
    ]);
    return {
      semente: { ...toConvex(s), destaques: s.destaques || [], links: s.links || [], arquivos: s.arquivos || [] },
      filhos: filhos.map(toConvex),
      trilha: trilha.map(toConvex),
    };
  },
};

export const cerebroAcervoMutations = {
  // { id?, texto, autor?, categoria?, mostrar?, diaAno?, livroId?, fonteId?, pesquisaId? }
  'cerebro:salvarFrase': async (req, args) => {
    const owner = await dono(req);
    const cur = args?.id ? (await q('SELECT * FROM cer_frases WHERE id = $1 AND owner_email = $2', [args.id, owner]))[0] : null;
    if (args?.id && !cur) throw httpError('Frase não encontrada.', 404);
    const pick = (k, col) => (args[k] !== undefined ? args[k] : cur?.[col]);
    const t = texto(pick('texto', 'texto'), 2000);
    if (!t) throw httpError('Escreva a frase.');
    const dia = pick('diaAno', 'dia_ano');
    const diaAno = dia == null || dia === '' ? null : Math.max(1, Math.min(366, Math.round(Number(dia))));
    const vals = [
      t,
      texto(pick('autor', 'autor')),
      texto(pick('categoria', 'categoria'), 80),
      pick('mostrar', 'mostrar') !== false,
      diaAno,
      uuidOuNull(pick('livroId', 'livro_id')),
      uuidOuNull(pick('fonteId', 'fonte_id')),
      uuidOuNull(pick('pesquisaId', 'pesquisa_id')),
    ];
    if (cur) {
      await q(
        `UPDATE cer_frases SET texto = $1, autor = $2, categoria = $3, mostrar = $4, dia_ano = $5, livro_id = $6, fonte_id = $7,
           pesquisa_id = $8, updated_at = NOW() WHERE id = $9 AND owner_email = $10`,
        [...vals, cur.id, owner]
      );
      return { id: cur.id };
    }
    const r = await q(
      `INSERT INTO cer_frases (owner_email, numero, texto, autor, categoria, mostrar, dia_ano, livro_id, fonte_id, pesquisa_id)
       VALUES ($1::varchar, (SELECT COALESCE(MAX(numero), 0) + 1 FROM cer_frases WHERE owner_email = $1::varchar), $2,$3,$4,$5,$6,$7,$8,$9)
       RETURNING id, numero`,
      [owner, ...vals]
    );
    return { id: r[0].id, numero: r[0].numero };
  },

  'cerebro:excluirFrase': async (req, args) => {
    const owner = await dono(req);
    await q('DELETE FROM cer_frases WHERE id = $1 AND owner_email = $2', [args?.id, owner]);
    return { success: true };
  },

  // Traz para o banco de frases as que estão só dentro de livros, pesquisas e fontes (sem duplicar).
  'cerebro:importarFrases': async (req) => {
    const owner = await dono(req);
    const existentes = new Set((await q('SELECT texto FROM cer_frases WHERE owner_email = $1', [owner])).map((f) => norm(f.texto)));
    const [livros, pesquisas, fontes] = await Promise.all([
      q('SELECT id, autor, frases FROM cer_livros WHERE owner_email = $1', [owner]),
      q('SELECT id, fonte_id, frases FROM cer_pesquisas WHERE owner_email = $1', [owner]).catch(() => []),
      q('SELECT id, nome, frases FROM cer_fontes WHERE owner_email = $1', [owner]).catch(() => []),
    ]);
    const novas = [];
    const add = (t, extra) => {
      const k = norm(t);
      if (!k || existentes.has(k)) return;
      existentes.add(k);
      novas.push({ texto: String(t).trim().slice(0, 2000), ...extra });
    };
    for (const l of livros) for (const f of l.frases || []) add(f?.texto, { livroId: l.id, autor: l.autor });
    for (const p of pesquisas) for (const f of p.frases || []) add(f?.texto, { pesquisaId: p.id, fonteId: p.fonte_id });
    for (const fo of fontes) for (const f of fo.frases || []) add(f?.texto, { fonteId: fo.id, autor: fo.nome });
    for (const n of novas) {
      await q(
        `INSERT INTO cer_frases (owner_email, numero, texto, autor, livro_id, fonte_id, pesquisa_id)
         VALUES ($1::varchar, (SELECT COALESCE(MAX(numero), 0) + 1 FROM cer_frases WHERE owner_email = $1::varchar), $2, $3, $4, $5, $6)`,
        [owner, n.texto, texto(n.autor), n.livroId || null, n.fonteId || null, n.pesquisaId || null]
      );
    }
    return { importadas: novas.length };
  },

  // { id?, titulo?, texto, categoria?, dataInsight?, status?, tipo?, kpi?, planoAcaoId?, produtos?, conteudos?, reunioes?, topicos? }
  'cerebro:salvarInsight': async (req, args) => {
    const owner = await dono(req);
    const cur = args?.id ? (await q(`SELECT ${INSIGHT_COLS} FROM cer_notas WHERE id = $1 AND owner_email = $2`, [args.id, owner]))[0] : null;
    if (args?.id && !cur) throw httpError('Insight não encontrado.', 404);
    const pick = (k, col) => (args[k] !== undefined ? args[k] : cur?.[col]);
    const t = texto(pick('texto', 'texto'), 20000);
    if (!t) throw httpError('Escreva o insight.');
    const status = pick('status', 'status_insight') || 'novo';
    if (!STATUS_INSIGHT.includes(status)) throw httpError('Status inválido.');
    const tipo = pick('tipo', 'tipo_insight') || null;
    if (tipo && !TIPOS_INSIGHT.includes(tipo)) throw httpError('Tipo inválido.');
    const topicos = args.topicos !== undefined ? tags(args.topicos) : (cur?.tags || []).filter((x) => norm(x) !== 'insight');
    const vals = [
      texto(pick('titulo', 'titulo')),
      t,
      ['insight', ...topicos.filter((x) => norm(x) !== 'insight')],
      texto(pick('categoria', 'categoria'), 80),
      optionalDate(pick('dataInsight', 'data_insight'), 'Data do insight') || todayStr(),
      status,
      tipo,
      texto(pick('kpi', 'kpi'), 2000),
      uuidOuNull(pick('planoAcaoId', 'project_id')),
      args.produtos !== undefined ? ids(args.produtos) : cur?.produto_ids || [],
      args.conteudos !== undefined ? ids(args.conteudos) : cur?.conteudo_ids || [],
      args.reunioes !== undefined ? ids(args.reunioes) : cur?.reuniao_ids || [],
    ];
    if (cur) {
      await q(
        `UPDATE cer_notas SET titulo = $1, texto = $2, tags = $3, categoria = $4, data_insight = $5, status_insight = $6,
           tipo_insight = $7, kpi = $8, project_id = $9, produto_ids = $10, conteudo_ids = $11, reuniao_ids = $12, updated_at = NOW()
         WHERE id = $13 AND owner_email = $14`,
        [...vals, cur.id, owner]
      );
      return { id: cur.id };
    }
    const r = await q(
      `INSERT INTO cer_notas (owner_email, para, origem, titulo, texto, tags, categoria, data_insight, status_insight, tipo_insight,
         kpi, project_id, produto_ids, conteudo_ids, reuniao_ids)
       VALUES ($1, 'recurso', 'cerebro:insights', $2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13) RETURNING id`,
      [owner, ...vals]
    );
    return { id: r[0].id };
  },

  'cerebro:excluirInsight': async (req, args) => {
    const owner = await dono(req);
    await q(`DELETE FROM cer_notas WHERE id = $1 AND owner_email = $2 AND 'insight' = ANY(tags)`, [args?.id, owner]);
    return { success: true };
  },

  // { id?, parentId?, titulo, icone?, conteudo?, destaques?, links?, arquivos? } — nível = pai + 1 (máx. 3).
  'cerebro:salvarSemente': async (req, args) => {
    const owner = await dono(req);
    const cur = args?.id ? (await q(`SELECT ${SEMENTE_COLS} FROM cer_sementes WHERE id = $1 AND owner_email = $2`, [args.id, owner]))[0] : null;
    if (args?.id && !cur) throw httpError('Semente não encontrada.', 404);
    const titulo = texto(args.titulo !== undefined ? args.titulo : cur?.titulo);
    if (!titulo) throw httpError('Dê um título.');
    const pick = (k, col) => (args[k] !== undefined ? args[k] : cur?.[col]);
    const vals = [
      titulo,
      texto(pick('icone', 'icone'), 16),
      texto(pick('conteudo', 'conteudo'), 200000),
      JSON.stringify(args.destaques !== undefined ? destaques(args.destaques) : cur?.destaques || []),
      JSON.stringify(args.links !== undefined ? links(args.links) : cur?.links || []),
      JSON.stringify(args.arquivos !== undefined ? arquivos(args.arquivos) : cur?.arquivos || []),
    ];
    if (cur) {
      await q(
        `UPDATE cer_sementes SET titulo = $1, icone = $2, conteudo = $3, destaques = $4::jsonb, links = $5::jsonb, arquivos = $6::jsonb,
           updated_at = NOW() WHERE id = $7 AND owner_email = $8`,
        [...vals, cur.id, owner]
      );
      return { id: cur.id };
    }
    let parentId = uuidOuNull(args.parentId);
    let nivel = 1;
    if (parentId) {
      const pai = (await q('SELECT id, nivel FROM cer_sementes WHERE id = $1 AND owner_email = $2', [parentId, owner]))[0];
      if (!pai) throw httpError('Área-mãe não encontrada.', 404);
      if (pai.nivel >= 3) throw httpError('Estudos (H3) não têm subníveis: crie outro estudo na mesma sub-área.');
      nivel = pai.nivel + 1;
    } else {
      parentId = null;
    }
    const r = await q(
      `INSERT INTO cer_sementes (owner_email, parent_id, nivel, titulo, icone, conteudo, destaques, links, arquivos, ordem)
       VALUES ($1::varchar, $2::uuid, $3, $4, $5, $6, $7::jsonb, $8::jsonb, $9::jsonb,
         (SELECT COALESCE(MAX(ordem), 0) + 1 FROM cer_sementes WHERE owner_email = $1::varchar AND parent_id IS NOT DISTINCT FROM $2::uuid))
       RETURNING id`,
      [owner, parentId, nivel, ...vals]
    );
    return { id: r[0].id };
  },

  // Reordena irmãos: { id, direcao: -1 | 1 }.
  'cerebro:moverSemente': async (req, args) => {
    const owner = await dono(req);
    const s = (await q('SELECT id, parent_id, ordem FROM cer_sementes WHERE id = $1 AND owner_email = $2', [args?.id, owner]))[0];
    if (!s) throw httpError('Semente não encontrada.', 404);
    const irmaos = await q(
      'SELECT id, ordem FROM cer_sementes WHERE owner_email = $1 AND parent_id IS NOT DISTINCT FROM $2 ORDER BY ordem, created_at',
      [owner, s.parent_id]
    );
    const i = irmaos.findIndex((x) => x.id === s.id);
    const j = i + (Number(args.direcao) < 0 ? -1 : 1);
    if (j < 0 || j >= irmaos.length) return { success: true };
    [irmaos[i], irmaos[j]] = [irmaos[j], irmaos[i]];
    for (const [k, x] of irmaos.entries()) await q('UPDATE cer_sementes SET ordem = $1 WHERE id = $2', [k + 1, x.id]);
    return { success: true };
  },

  'cerebro:excluirSemente': async (req, args) => {
    const owner = await dono(req);
    await q('DELETE FROM cer_sementes WHERE id = $1 AND owner_email = $2', [args?.id, owner]);
    return { success: true };
  },
};
