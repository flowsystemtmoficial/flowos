// ============================================================
// cerebro_camadas_routes.js — Segundo Cérebro: as 5 Camadas 🌐
//   1 Abertura da mente (aquisição) · 2 Organização (tópicos, conceitos, sementes)
//   3 🧪 Estudos autorais — misturar tópicos + habilidades num estudo inovador e pessoal
//   4 💡 Brainstorm de aplicação — ideias (insights) ligadas a projetos, com hipótese e ICE
//   5 📊 Otimização — resultado-chave medido (antes · meta · depois) que volta para o conhecimento
//   Placar: expansão da mente · retenção · clareza mental · aplicação.
// ============================================================
import { cerebroPool } from '../db_cerebro.js';
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { requireOwner, httpError, todayStr, optionalDate } from './alinhamento_routes.js';
import { addDaysStr } from './alinhamento_identidade_routes.js';

const schemaReady = (async () => {
  try {
    await cerebroPool.query(`
      CREATE TABLE IF NOT EXISTS cer_estudos (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        titulo VARCHAR(255) NOT NULL,
        topicos TEXT[] NOT NULL DEFAULT '{}',
        skill_ids TEXT[] NOT NULL DEFAULT '{}',
        conceito_ids TEXT[] NOT NULL DEFAULT '{}',
        tese TEXT,
        conexoes TEXT,
        ninguem_diz TEXT,
        desenvolvimento TEXT,
        status VARCHAR(20) NOT NULL DEFAULT 'rascunho',
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_cer_estudos_owner ON cer_estudos(owner_email, updated_at DESC);
    `);
    for (let i = 0; i < 20; i++) {
      const t = await cerebroPool.query("SELECT to_regclass('cer_notas') AS t");
      if (t.rows[0].t) break;
      await new Promise((r) => setTimeout(r, 500));
    }
    await cerebroPool.query(`
      ALTER TABLE cer_notas ADD COLUMN IF NOT EXISTS hipotese TEXT;
      ALTER TABLE cer_notas ADD COLUMN IF NOT EXISTS impacto SMALLINT;
      ALTER TABLE cer_notas ADD COLUMN IF NOT EXISTS confianca SMALLINT;
      ALTER TABLE cer_notas ADD COLUMN IF NOT EXISTS esforco SMALLINT;
      ALTER TABLE cer_notas ADD COLUMN IF NOT EXISTS origem_estudo_id VARCHAR(64);
      ALTER TABLE cer_notas ADD COLUMN IF NOT EXISTS origem_conceito_id VARCHAR(64);
      ALTER TABLE cer_notas ADD COLUMN IF NOT EXISTS kpi_antes NUMERIC(16,4);
      ALTER TABLE cer_notas ADD COLUMN IF NOT EXISTS kpi_meta NUMERIC(16,4);
      ALTER TABLE cer_notas ADD COLUMN IF NOT EXISTS kpi_depois NUMERIC(16,4);
      ALTER TABLE cer_notas ADD COLUMN IF NOT EXISTS kpi_unidade VARCHAR(30);
      ALTER TABLE cer_notas ADD COLUMN IF NOT EXISTS kpi_maior_melhor BOOLEAN NOT NULL DEFAULT TRUE;
      ALTER TABLE cer_notas ADD COLUMN IF NOT EXISTS data_medicao DATE;
      ALTER TABLE cer_notas ADD COLUMN IF NOT EXISTS aprendizado TEXT;
      ALTER TABLE cer_notas ADD COLUMN IF NOT EXISTS meta_id VARCHAR(64);
    `);
  } catch (err) {
    console.error('[Cerebro] Erro ao criar camadas:', err.message);
  }
})();

export const STATUS_ESTUDO = ['rascunho', 'em_construcao', 'concluido'];
// Ciclo da ideia de aplicação (mesmo campo status_insight dos Insights).
export const FASES = ['novo', 'em_analise', 'testando', 'aplicado', 'medido', 'validado', 'descartado'];
const UUID = /^[0-9a-f-]{36}$/i;
const norm = (s) => String(s || '').trim().toLowerCase();
const q = (sql, params) => cerebroPool.query(sql, params).then((r) => r.rows);
const qs = (sql, params) => q(sql, params).catch(() => []);
const qa = (sql, params) =>
  alinhamentoPool
    .query(sql, params)
    .then((r) => r.rows)
    .catch(() => []);
const texto = (v, max = 20000) => {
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
const nota5 = (v) => (v == null || v === '' ? null : Math.max(1, Math.min(5, Math.round(Number(v)))));
const numero = (v) => {
  if (v == null || v === '') return null;
  const n = Number(String(v).replace(',', '.'));
  return Number.isFinite(n) ? n : null;
};
const pct = (a, b) => (b ? Math.round((a / b) * 100) : null);

async function dono(req) {
  await schemaReady;
  return requireOwner(req);
}

// ── Ideias de aplicação (insights estendidos) ──

const IDEIA_COLS = `id, titulo, texto, tags, categoria, data_insight::text AS data_insight, status_insight, tipo_insight, kpi,
  project_id, hipotese, impacto, confianca, esforco, origem_estudo_id, origem_conceito_id,
  kpi_antes::float8 AS kpi_antes, kpi_meta::float8 AS kpi_meta, kpi_depois::float8 AS kpi_depois, kpi_unidade, kpi_maior_melhor,
  data_medicao::text AS data_medicao, aprendizado, meta_id, disciplina_id, created_at, updated_at`;

// ICE: impacto × confiança × facilidade (6 − esforço), normalizado 0–100.
function ice(r) {
  if (!r.impacto || !r.confianca || !r.esforco) return null;
  return Math.round(((r.impacto * r.confianca * (6 - r.esforco)) / 125) * 100);
}

function resultado(r) {
  if (r.kpi_antes == null || r.kpi_depois == null) return null;
  const dif = r.kpi_depois - r.kpi_antes;
  const variacao = r.kpi_antes !== 0 ? Math.round((dif / Math.abs(r.kpi_antes)) * 1000) / 10 : null;
  const bom = r.kpi_maior_melhor === false ? dif < 0 : dif > 0;
  const status = dif === 0 ? 'neutro' : bom ? 'melhorou' : 'piorou';
  const metaAtingida = r.kpi_meta == null ? null : r.kpi_maior_melhor === false ? r.kpi_depois <= r.kpi_meta : r.kpi_depois >= r.kpi_meta;
  return { variacao, status, emoji: status === 'melhorou' ? '📈' : status === 'piorou' ? '📉' : '➖', metaAtingida };
}

function ideiaOut(r, ctx) {
  const ic = ice(r);
  return {
    ...toConvex(r),
    topicos: (r.tags || []).filter((t) => norm(t) !== 'insight'),
    status: r.status_insight || 'novo',
    ice: ic,
    quadrante:
      r.impacto && r.esforco
        ? r.impacto >= 3 && r.esforco <= 3
          ? 'ganho_rapido'
          : r.impacto >= 3
            ? 'grande_aposta'
            : r.esforco <= 3
              ? 'tarefa_simples'
              : 'evitar'
        : null,
    resultado: resultado(r),
    projeto: ctx.projetos.find((p) => p._id === r.project_id) || null,
    meta: ctx.metas.find((m) => m._id === r.meta_id) || null,
    disciplina: ctx.disciplinas.find((d) => d._id === r.disciplina_id) || null,
    estudo: ctx.estudos.find((e) => e.id === r.origem_estudo_id) ? { _id: r.origem_estudo_id, titulo: ctx.estudos.find((e) => e.id === r.origem_estudo_id).titulo } : null,
    ultimaEdicao: r.updated_at,
  };
}

async function contexto(owner) {
  const [projetos, metas, estudos, disciplinas] = await Promise.all([
    qa(
      `SELECT id, titulo, icone FROM aln_projects WHERE owner_email = $1 AND status NOT IN ('concluido','cancelado') ORDER BY foco DESC, created_at DESC`,
      [owner]
    ),
    qa(
      `SELECT id, titulo, alvo::float8 AS alvo, atual::float8 AS atual, unidade FROM aln_goals
        WHERE owner_email = $1 AND atingida_em IS NULL ORDER BY foco DESC, created_at DESC LIMIT 60`,
      [owner]
    ),
    qs('SELECT id, titulo FROM cer_estudos WHERE owner_email = $1', [owner]),
    qs(`SELECT id, nome FROM cer_disciplinas WHERE owner_email = $1 ORDER BY (status = 'cursando') DESC, nome`, [owner]),
  ]);
  return {
    projetos: projetos.map((p) => ({ _id: p.id, titulo: p.titulo, icone: p.icone })),
    metas: metas.map((m) => ({ _id: m.id, titulo: m.titulo, alvo: m.alvo, atual: m.atual, unidade: m.unidade })),
    estudos,
    disciplinas: disciplinas.map((d) => ({ _id: d.id, titulo: d.nome })),
  };
}

// ── Estudos autorais ──

const ESTUDO_COLS = 'id, titulo, topicos, skill_ids, conceito_ids, tese, conexoes, ninguem_diz, desenvolvimento, status, created_at, updated_at';

async function skillsDoDono(owner) {
  return (await qa('SELECT id, nome, tipo FROM aln_skills WHERE owner_email = $1 ORDER BY nome', [owner])).map((s) => ({
    _id: s.id,
    nome: s.nome,
    tipo: s.tipo,
  }));
}

// Combinações sugeridas: pares de tópicos ligados à mesma habilidade (ou com conceitos) ainda não misturados num estudo.
async function sugestoesCombinacao(owner, estudos) {
  const [topicos, conceitos] = await Promise.all([
    qs('SELECT nome, skill_ids FROM cer_topicos WHERE owner_email = $1', [owner]),
    qs('SELECT topico, COUNT(*)::int AS n FROM cer_conceitos WHERE owner_email = $1 AND topico IS NOT NULL GROUP BY topico', [owner]),
  ]);
  const ja = new Set(
    estudos.flatMap((e) => {
      const ts = (e.topicos || []).map(norm).sort();
      const out = [];
      for (let i = 0; i < ts.length; i++) for (let j = i + 1; j < ts.length; j++) out.push(`${ts[i]}|${ts[j]}`);
      return out;
    })
  );
  const n = (t) => conceitos.find((c) => norm(c.topico) === norm(t))?.n || 0;
  const pares = [];
  for (let i = 0; i < topicos.length; i++) {
    for (let j = i + 1; j < topicos.length; j++) {
      const a = topicos[i];
      const b = topicos[j];
      const chave = [norm(a.nome), norm(b.nome)].sort().join('|');
      if (ja.has(chave)) continue;
      const comum = (a.skill_ids || []).filter((x) => (b.skill_ids || []).includes(x));
      const forca = comum.length * 3 + Math.min(n(a.nome), 5) + Math.min(n(b.nome), 5);
      if (forca > 0) pares.push({ topicos: [a.nome, b.nome], skillIds: comum, forca });
    }
  }
  return pares.sort((x, y) => y.forca - x.forca).slice(0, 6);
}

export const cerebroCamadasQueries = {
  // As 5 camadas + placar (expansão · retenção · clareza · aplicação).
  'cerebro:camadas': async (req) => {
    const owner = await dono(req);
    const today = todayStr();
    const de30 = addDaysStr(today, -29);
    const conta = (sql, p = [owner]) => qs(sql, p).then((r) => r[0]?.n || 0);
    const [
      livros, cursos, pesquisas, fontes, frases, notas30, adquiridos30,
      topicos, topicosSintese, conceitos, sementes,
      estudos, estudosConcluidos,
      ideias, ideiasAplicadas,
      medidas, validadas, revisoes,
    ] = await Promise.all([
      conta('SELECT COUNT(*)::int AS n FROM cer_livros WHERE owner_email = $1'),
      conta('SELECT COUNT(*)::int AS n FROM cer_cursos WHERE owner_email = $1'),
      conta('SELECT COUNT(*)::int AS n FROM cer_pesquisas WHERE owner_email = $1'),
      conta('SELECT COUNT(*)::int AS n FROM cer_fontes WHERE owner_email = $1'),
      conta('SELECT COUNT(*)::int AS n FROM cer_frases WHERE owner_email = $1'),
      conta('SELECT COUNT(*)::int AS n FROM cer_notas WHERE owner_email = $1 AND created_at >= $2::date', [owner, de30]),
      conta(
        `SELECT ((SELECT COUNT(*) FROM cer_livros WHERE owner_email = $1 AND created_at >= $2::date)
               + (SELECT COUNT(*) FROM cer_cursos WHERE owner_email = $1 AND created_at >= $2::date)
               + (SELECT COUNT(*) FROM cer_pesquisas WHERE owner_email = $1 AND created_at >= $2::date)
               + (SELECT COUNT(*) FROM cer_notas WHERE owner_email = $1 AND created_at >= $2::date))::int AS n`,
        [owner, de30]
      ),
      conta('SELECT COUNT(*)::int AS n FROM cer_topicos WHERE owner_email = $1'),
      conta(`SELECT COUNT(*)::int AS n FROM cer_topicos WHERE owner_email = $1 AND length(COALESCE(sintese, '')) >= 140`),
      conta('SELECT COUNT(*)::int AS n FROM cer_conceitos WHERE owner_email = $1'),
      conta('SELECT COUNT(*)::int AS n FROM cer_sementes WHERE owner_email = $1'),
      conta('SELECT COUNT(*)::int AS n FROM cer_estudos WHERE owner_email = $1'),
      conta(`SELECT COUNT(*)::int AS n FROM cer_estudos WHERE owner_email = $1 AND status = 'concluido'`),
      conta(`SELECT COUNT(*)::int AS n FROM cer_notas WHERE owner_email = $1 AND 'insight' = ANY(tags)`),
      conta(`SELECT COUNT(*)::int AS n FROM cer_notas WHERE owner_email = $1 AND 'insight' = ANY(tags) AND status_insight IN ('aplicado','medido','validado')`),
      conta(`SELECT COUNT(*)::int AS n FROM cer_notas WHERE owner_email = $1 AND 'insight' = ANY(tags) AND kpi_depois IS NOT NULL`),
      conta(`SELECT COUNT(*)::int AS n FROM cer_notas WHERE owner_email = $1 AND 'insight' = ANY(tags) AND status_insight = 'validado'`),
      qs('SELECT COALESCE(SUM(acertos), 0)::int AS a, COALESCE(SUM(erros), 0)::int AS e FROM cer_revisoes WHERE owner_email = $1', [owner]),
    ]);
    const rv = revisoes[0] || { a: 0, e: 0 };
    const retencao = pct(rv.a, rv.a + rv.e);
    const clareza = topicos || estudos ? Math.round(((pct(topicosSintese, topicos) ?? 0) * 0.6) + Math.min(100, estudosConcluidos * 20) * 0.4) : null;
    const aplicacao = ideias ? Math.round(((pct(ideiasAplicadas, ideias) ?? 0) * 0.5) + ((pct(medidas, Math.max(1, ideiasAplicadas)) ?? 0) * 0.5)) : null;
    return {
      camadas: [
        { n: 1, titulo: 'Abertura da mente', sub: 'Aquisição de ideias e formação de redes neurais', total: livros + cursos + pesquisas + fontes + frases,
          detalhe: `${livros} livros · ${cursos} cursos · ${pesquisas} pesquisas · ${fontes} fontes · ${frases} frases` },
        { n: 2, titulo: 'Organização e estruturação', sub: 'Tópicos, conceitos e sementes', total: topicos + conceitos + sementes,
          detalhe: `${topicos} tópicos · ${conceitos} conceitos · ${sementes} sementes` },
        { n: 3, titulo: 'Estudos autorais', sub: 'Misturar tópicos e habilidades num estudo inovador e pessoal', total: estudos,
          detalhe: `${estudos} estudo(s) · ${estudosConcluidos} concluído(s)` },
        { n: 4, titulo: 'Brainstorm de aplicação', sub: 'Ideias de aplicação nos projetos', total: ideias,
          detalhe: `${ideias} ideia(s) · ${ideiasAplicadas} aplicada(s)` },
        { n: 5, titulo: 'Otimização por mensuração', sub: 'Resultados-chave medidos e avanço dos projetos', total: medidas,
          detalhe: `${medidas} medida(s) · ${validadas} validada(s)` },
      ],
      placar: {
        expansao: adquiridos30,
        notas30,
        retencao,
        respostasRevisao: rv.a + rv.e,
        clareza,
        aplicacao,
      },
    };
  },

  'cerebro:listEstudos': async (req) => {
    const owner = await dono(req);
    const [rows, skills] = await Promise.all([
      q(`SELECT ${ESTUDO_COLS} FROM cer_estudos WHERE owner_email = $1 ORDER BY updated_at DESC`, [owner]),
      skillsDoDono(owner),
    ]);
    const ideias = await qs(`SELECT origem_estudo_id, COUNT(*)::int AS n FROM cer_notas WHERE owner_email = $1 AND origem_estudo_id IS NOT NULL GROUP BY origem_estudo_id`, [owner]);
    const estudos = rows.map((e) => ({
      ...toConvex(e),
      habilidades: (e.skill_ids || []).map((id) => skills.find((s) => s._id === id)).filter(Boolean),
      ideias: ideias.find((i) => i.origem_estudo_id === e.id)?.n || 0,
      ultimaEdicao: e.updated_at,
    }));
    return { estudos, sugestoes: await sugestoesCombinacao(owner, rows) };
  },

  // Estudo + conceitos dos tópicos misturados + opções (tópicos, habilidades) + ideias geradas.
  'cerebro:getEstudo': async (req, args) => {
    const owner = await dono(req);
    const e = args?.id ? (await q(`SELECT ${ESTUDO_COLS} FROM cer_estudos WHERE id = $1 AND owner_email = $2`, [args.id, owner]))[0] : null;
    if (args?.id && !e) throw httpError('Estudo não encontrado.', 404);
    const [skills, topicosCad, usados, conceitos, ideias] = await Promise.all([
      skillsDoDono(owner),
      qs('SELECT nome, sintese FROM cer_topicos WHERE owner_email = $1', [owner]),
      qs(
        `SELECT DISTINCT unnest(topicos) AS t FROM (
           SELECT topicos FROM cer_livros WHERE owner_email = $1 UNION ALL SELECT topicos FROM cer_cursos WHERE owner_email = $1
           UNION ALL SELECT topicos FROM cer_pesquisas WHERE owner_email = $1) x`,
        [owner]
      ),
      qs('SELECT id, nome, definicao, topico FROM cer_conceitos WHERE owner_email = $1 ORDER BY lower(nome)', [owner]),
      e ? qs(`SELECT id, titulo, texto, status_insight FROM cer_notas WHERE owner_email = $1 AND origem_estudo_id = $2 ORDER BY created_at DESC`, [owner, e.id]) : [],
    ]);
    const nomes = new Map();
    for (const t of [...topicosCad.map((x) => x.nome), ...usados.map((x) => x.t), ...conceitos.map((c) => c.topico).filter(Boolean)]) {
      if (!nomes.has(norm(t))) nomes.set(norm(t), t);
    }
    const mist = (e?.topicos || []).map(norm);
    return {
      estudo: e ? { ...toConvex(e), ultimaEdicao: e.updated_at } : null,
      topicos: [...nomes.values()].sort((a, b) => a.localeCompare(b, 'pt-BR')),
      habilidades: skills,
      // Matéria-prima: sínteses e conceitos dos tópicos escolhidos.
      materia: (e?.topicos || []).map((t) => ({
        topico: t,
        sintese: topicosCad.find((x) => norm(x.nome) === norm(t))?.sintese || null,
        conceitos: conceitos.filter((c) => norm(c.topico) === norm(t)).map(toConvex),
      })),
      conceitos: conceitos.filter((c) => !mist.length || mist.includes(norm(c.topico))).map(toConvex),
      ideias: ideias.map((i) => ({ ...toConvex(i), status: i.status_insight || 'novo' })),
    };
  },

  // Ideias de aplicação: pipeline, matriz impacto × esforço e resultados medidos.
  'cerebro:ideiasAplicacao': async (req) => {
    const owner = await dono(req);
    const [rows, ctx] = await Promise.all([
      q(`SELECT ${IDEIA_COLS} FROM cer_notas WHERE owner_email = $1 AND 'insight' = ANY(tags) ORDER BY updated_at DESC`, [owner]),
      contexto(owner),
    ]);
    const ideias = rows.map((r) => ideiaOut(r, ctx));
    // Impacto que volta para o conhecimento: resultados por tópico e por estudo.
    const porTopico = new Map();
    for (const i of ideias.filter((x) => x.resultado)) {
      for (const t of i.topicos) {
        const a = porTopico.get(norm(t)) || { topico: t, ideias: 0, melhorou: 0, variacoes: [] };
        a.ideias += 1;
        if (i.resultado.status === 'melhorou') a.melhorou += 1;
        if (i.resultado.variacao != null) a.variacoes.push(i.resultado.variacao);
        porTopico.set(norm(t), a);
      }
    }
    const conhecimento = [...porTopico.values()]
      .map((a) => ({ topico: a.topico, ideias: a.ideias, melhorou: a.melhorou, variacaoMedia: a.variacoes.length ? Math.round((a.variacoes.reduce((x, y) => x + y, 0) / a.variacoes.length) * 10) / 10 : null }))
      .sort((x, y) => y.melhorou - x.melhorou || y.ideias - x.ideias);
    return {
      ideias,
      porFase: Object.fromEntries(FASES.map((f) => [f, ideias.filter((i) => i.status === f).length])),
      conhecimento,
      opcoes: {
        projetos: ctx.projetos,
        metas: ctx.metas,
        estudos: ctx.estudos.map((e) => ({ _id: e.id, titulo: e.titulo })),
        disciplinas: ctx.disciplinas,
      },
    };
  },
};

export const cerebroCamadasMutations = {
  // { id?, titulo, topicos?, habilidades?, conceitos?, tese?, conexoes?, ninguemDiz?, desenvolvimento?, status? }
  'cerebro:salvarEstudo': async (req, args) => {
    const owner = await dono(req);
    const cur = args?.id ? (await q(`SELECT ${ESTUDO_COLS} FROM cer_estudos WHERE id = $1 AND owner_email = $2`, [args.id, owner]))[0] : null;
    if (args?.id && !cur) throw httpError('Estudo não encontrado.', 404);
    const pick = (k, col) => (args[k] !== undefined ? args[k] : cur?.[col]);
    const titulo = texto(pick('titulo', 'titulo'), 255);
    if (!titulo) throw httpError('Dê um título ao estudo.');
    const status = pick('status', 'status') || 'rascunho';
    if (!STATUS_ESTUDO.includes(status)) throw httpError('Status inválido.');
    const vals = [
      titulo,
      args.topicos !== undefined ? tags(args.topicos) : cur?.topicos || [],
      args.habilidades !== undefined ? ids(args.habilidades) : cur?.skill_ids || [],
      args.conceitos !== undefined ? ids(args.conceitos) : cur?.conceito_ids || [],
      texto(pick('tese', 'tese')),
      texto(pick('conexoes', 'conexoes')),
      texto(pick('ninguemDiz', 'ninguem_diz')),
      texto(pick('desenvolvimento', 'desenvolvimento'), 200000),
      status,
    ];
    if (cur) {
      await q(
        `UPDATE cer_estudos SET titulo = $1, topicos = $2, skill_ids = $3, conceito_ids = $4, tese = $5, conexoes = $6, ninguem_diz = $7,
           desenvolvimento = $8, status = $9, updated_at = NOW() WHERE id = $10 AND owner_email = $11`,
        [...vals, cur.id, owner]
      );
      return { id: cur.id };
    }
    const r = await q(
      `INSERT INTO cer_estudos (titulo, topicos, skill_ids, conceito_ids, tese, conexoes, ninguem_diz, desenvolvimento, status, owner_email)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) RETURNING id`,
      [...vals, owner]
    );
    return { id: r[0].id };
  },

  'cerebro:excluirEstudo': async (req, args) => {
    const owner = await dono(req);
    await q('DELETE FROM cer_estudos WHERE id = $1 AND owner_email = $2', [args?.id, owner]);
    return { success: true };
  },

  // Ideia de aplicação (é um insight): { id?, titulo?, texto, hipotese?, impacto?, confianca?, esforco?, status?, planoAcaoId?,
  //   topicos?, origemEstudoId?, origemConceitoId?, kpi?, kpiAntes?, kpiMeta?, kpiUnidade?, kpiMaiorMelhor?, metaId? }
  'cerebro:salvarIdeia': async (req, args) => {
    const owner = await dono(req);
    const cur = args?.id ? (await q(`SELECT ${IDEIA_COLS} FROM cer_notas WHERE id = $1 AND owner_email = $2`, [args.id, owner]))[0] : null;
    if (args?.id && !cur) throw httpError('Ideia não encontrada.', 404);
    const pick = (k, col) => (args[k] !== undefined ? args[k] : cur?.[col]);
    const t = texto(pick('texto', 'texto'));
    if (!t) throw httpError('Descreva a ideia.');
    const status = pick('status', 'status_insight') || 'novo';
    if (!FASES.includes(status)) throw httpError('Fase inválida.');
    const topicos = args.topicos !== undefined ? tags(args.topicos) : (cur?.tags || []).filter((x) => norm(x) !== 'insight');
    const uuid = (k, col) => {
      const v = pick(k, col);
      return v && UUID.test(String(v)) ? String(v) : null;
    };
    const vals = [
      texto(pick('titulo', 'titulo'), 255),
      t,
      ['insight', ...topicos.filter((x) => norm(x) !== 'insight')],
      status,
      texto(pick('hipotese', 'hipotese')),
      nota5(pick('impacto', 'impacto')),
      nota5(pick('confianca', 'confianca')),
      nota5(pick('esforco', 'esforco')),
      uuid('planoAcaoId', 'project_id'),
      uuid('origemEstudoId', 'origem_estudo_id'),
      uuid('origemConceitoId', 'origem_conceito_id'),
      texto(pick('kpi', 'kpi'), 2000),
      numero(pick('kpiAntes', 'kpi_antes')),
      numero(pick('kpiMeta', 'kpi_meta')),
      texto(pick('kpiUnidade', 'kpi_unidade'), 30),
      pick('kpiMaiorMelhor', 'kpi_maior_melhor') !== false,
      uuid('metaId', 'meta_id'),
      uuid('disciplinaId', 'disciplina_id'),
    ];
    if (cur) {
      await q(
        `UPDATE cer_notas SET titulo = $1, texto = $2, tags = $3, status_insight = $4, hipotese = $5, impacto = $6, confianca = $7,
           esforco = $8, project_id = $9, origem_estudo_id = $10, origem_conceito_id = $11, kpi = $12, kpi_antes = $13, kpi_meta = $14,
           kpi_unidade = $15, kpi_maior_melhor = $16, meta_id = $17, disciplina_id = $18, updated_at = NOW()
         WHERE id = $19 AND owner_email = $20`,
        [...vals, cur.id, owner]
      );
      return { id: cur.id };
    }
    const r = await q(
      `INSERT INTO cer_notas (owner_email, para, origem, tipo_insight, data_insight, titulo, texto, tags, status_insight, hipotese, impacto,
         confianca, esforco, project_id, origem_estudo_id, origem_conceito_id, kpi, kpi_antes, kpi_meta, kpi_unidade, kpi_maior_melhor, meta_id,
         disciplina_id)
       VALUES ($1, 'projeto', 'cerebro:ideias', 'ideia', $2, $3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$20) RETURNING id`,
      [owner, todayStr(), ...vals]
    );
    return { id: r[0].id };
  },

  // Camada 5: { id, kpiDepois, dataMedicao?, aprendizado?, kpiAntes?, atualizarMeta? } — mede e decide.
  'cerebro:medirIdeia': async (req, args) => {
    const owner = await dono(req);
    const cur = (await q(`SELECT ${IDEIA_COLS} FROM cer_notas WHERE id = $1 AND owner_email = $2`, [args?.id, owner]))[0];
    if (!cur) throw httpError('Ideia não encontrada.', 404);
    const depois = numero(args.kpiDepois);
    if (depois == null) throw httpError('Informe o valor medido.');
    const antes = args.kpiAntes !== undefined ? numero(args.kpiAntes) : cur.kpi_antes;
    const res = resultado({ ...cur, kpi_antes: antes, kpi_depois: depois });
    // Melhorou → validada; piorou → volta a testar (ajuste); sem base de comparação → medida.
    const fase = args.status && FASES.includes(args.status) ? args.status : !res ? 'medido' : res.status === 'melhorou' ? 'validado' : 'medido';
    await q(
      `UPDATE cer_notas SET kpi_antes = $1, kpi_depois = $2, data_medicao = $3, aprendizado = COALESCE($4, aprendizado), status_insight = $5,
         updated_at = NOW() WHERE id = $6 AND owner_email = $7`,
      [antes, depois, optionalDate(args.dataMedicao, 'Data') || todayStr(), texto(args.aprendizado), fase, cur.id, owner]
    );
    // Opcional: o resultado atualiza o valor atual da meta ligada no Triforce.
    if (args.atualizarMeta && cur.meta_id) {
      await qa('UPDATE aln_goals SET atual = $1 WHERE id = $2 AND owner_email = $3', [depois, cur.meta_id, owner]);
    }
    return { resultado: res, status: fase };
  },
};
