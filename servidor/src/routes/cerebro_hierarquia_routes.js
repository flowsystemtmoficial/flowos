// ============================================================
// cerebro_hierarquia_routes.js — Segundo Cérebro: Hierarquia do Aprendizado 🎯
//   📋 Conceitos (pequenos blocos de informação) ⊂ 💬 Tópicos (síntese de vários conceitos similares)
//   ⊂ 🧠 Skills (aplicação do conhecimento agregado — Habilidades do Triforce).
//   Conceitos: nome, definição curta, exemplo, como aplico, origem e o tópico a que pertencem (pelo nome).
//   Criados à mão, a partir dos destaques das Sementes ou importados das habilidades do Triforce.
// ============================================================
import { cerebroPool } from '../db_cerebro.js';
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { requireOwner, httpError } from './alinhamento_routes.js';

const schemaReady = (async () => {
  try {
    await cerebroPool.query(`
      CREATE TABLE IF NOT EXISTS cer_conceitos (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        nome VARCHAR(160) NOT NULL,
        definicao TEXT,
        exemplo TEXT,
        como_aplico TEXT,
        importancia VARCHAR(16),
        topico VARCHAR(80),
        origem_tipo VARCHAR(12),
        origem_id VARCHAR(64),
        origem_titulo VARCHAR(255),
        quando_nao_usar TEXT,
        beneficios TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_cer_conceitos_owner ON cer_conceitos(owner_email, lower(topico));
      ALTER TABLE cer_conceitos ADD COLUMN IF NOT EXISTS quando_nao_usar TEXT;
      ALTER TABLE cer_conceitos ADD COLUMN IF NOT EXISTS beneficios TEXT;
    `);
  } catch (err) {
    console.error('[Cerebro] Erro ao criar conceitos:', err.message);
  }
})();

export const ORIGENS = ['manual', 'livro', 'curso', 'pesquisa', 'semente', 'habilidade', 'frase'];
export const IMPORTANCIAS = ['mais_valioso', 'importante', 'exemplo', 'principal'];
const norm = (s) => String(s || '').trim().toLowerCase();
const q = (sql, params) => cerebroPool.query(sql, params).then((r) => r.rows);
const qs = (sql, params) => q(sql, params).catch(() => []);
const qa = (sql, params) =>
  alinhamentoPool
    .query(sql, params)
    .then((r) => r.rows)
    .catch(() => []);
const texto = (v, max = 5000) => {
  if (v === undefined || v === null) return null;
  const s = String(v).trim();
  return s ? s.slice(0, max) : null;
};

async function dono(req) {
  await schemaReady;
  return requireOwner(req);
}

const COLS = 'id, nome, definicao, exemplo, como_aplico, importancia, topico, origem_tipo, origem_id, origem_titulo, porque, onde, quando, quando_nao_usar, beneficios, created_at, updated_at';
const out = (r) => ({ ...toConvex(r), ultimaEdicao: r.updated_at });

// Nome curto a partir de um destaque: o trecho antes de ":" / "—" / "." ou as primeiras palavras.
function nomeDoTexto(t) {
  const s = String(t).trim();
  const corte = s.match(/^(.{3,80}?)\s*[:—–-]\s+/) || s.match(/^(.{3,80}?)[.!?](\s|$)/);
  if (corte) return corte[1].trim();
  const palavras = s.split(/\s+/).slice(0, 7).join(' ');
  return palavras.length < s.length ? `${palavras}…` : palavras;
}

// Toda a estrutura: skills (Triforce) → tópicos (cer_topicos.skill_ids) → conceitos (pelo nome do tópico).
async function estrutura(owner) {
  const [skills, topicos, conceitos, livros, cursos, pesquisas] = await Promise.all([
    qa(`SELECT id, nome, tipo, status FROM aln_skills WHERE owner_email = $1 ORDER BY (status = 'ativa') DESC, nome`, [owner]),
    qs('SELECT id, nome, descricao, sintese, skill_ids FROM cer_topicos WHERE owner_email = $1', [owner]),
    qs(`SELECT ${COLS} FROM cer_conceitos WHERE owner_email = $1 ORDER BY lower(nome)`, [owner]),
    qs('SELECT topicos FROM cer_livros WHERE owner_email = $1', [owner]),
    qs('SELECT topicos FROM cer_cursos WHERE owner_email = $1', [owner]),
    qs('SELECT topicos FROM cer_pesquisas WHERE owner_email = $1', [owner]),
  ]);
  // Tópicos: cadastrados + em uso (tags) + usados por conceitos.
  const nomes = new Map();
  for (const t of topicos) nomes.set(norm(t.nome), t.nome);
  for (const r of [...livros, ...cursos, ...pesquisas]) for (const t of r.topicos || []) if (!nomes.has(norm(t))) nomes.set(norm(t), t);
  for (const c of conceitos) if (c.topico && !nomes.has(norm(c.topico))) nomes.set(norm(c.topico), c.topico);
  const listaTopicos = [...nomes.entries()].map(([k, nome]) => {
    const cad = topicos.find((t) => norm(t.nome) === k);
    const cs = conceitos.filter((c) => norm(c.topico) === k);
    let alerta = null;
    if (!cs.length) alerta = 'Sem conceitos: quais são os blocos essenciais deste tópico?';
    else if (!texto(cad?.sintese)) alerta = `${cs.length} conceito(s) sem síntese: escreva a síntese completa.`;
    return {
      nome,
      cadastrado: !!cad,
      id: cad?.id || null,
      sintese: cad?.sintese || null,
      skillIds: cad?.skill_ids || [],
      conceitos: cs.map(out),
      alerta,
    };
  });
  const arvore = skills.map((s) => {
    const tps = listaTopicos.filter((t) => t.skillIds.includes(s.id));
    const proprios = conceitos.filter((c) => c.origem_tipo === 'habilidade' && c.origem_id === s.id && !c.topico);
    return {
      _id: s.id,
      nome: s.nome,
      tipo: s.tipo,
      status: s.status,
      topicos: tps.map((t) => ({ nome: t.nome, id: t.id, conceitos: t.conceitos.length, sintese: !!texto(t.sintese) })),
      conceitosDiretos: proprios.map(out),
      totalConceitos: tps.reduce((a, t) => a + t.conceitos.length, 0) + proprios.length,
    };
  });
  return { skills, listaTopicos, conceitos, arvore };
}

export const cerebroHierarquiaQueries = {
  // Os 3 círculos: contagens, árvore Skill ▸ Tópicos ▸ Conceitos e elos soltos.
  'cerebro:hierarquia': async (req) => {
    const owner = await dono(req);
    const e = await estrutura(owner);
    const conceitosSoltos = e.conceitos.filter((c) => !c.topico && !(c.origem_tipo === 'habilidade' && c.origem_id));
    const topicosSemSkill = e.listaTopicos.filter((t) => !t.skillIds.length);
    const skillsSemTopico = e.arvore.filter((s) => !s.topicos.length);
    const topicosSemConceito = e.listaTopicos.filter((t) => !t.conceitos.length);
    const semSintese = e.listaTopicos.filter((t) => t.conceitos.length && !texto(t.sintese));
    const pendentesImportar = (
      await qa(`SELECT COUNT(*)::int AS n FROM aln_skill_items WHERE owner_email = $1 AND tipo = 'topico'`, [owner])
    )[0]?.n || 0;
    const importados = e.conceitos.filter((c) => c.origem_tipo === 'habilidade').length;
    return {
      contagem: { skills: e.skills.length, topicos: e.listaTopicos.length, conceitos: e.conceitos.length },
      arvore: e.arvore,
      topicos: e.listaTopicos.map((t) => ({ ...t, conceitos: t.conceitos.length })),
      soltos: {
        conceitos: conceitosSoltos.map(out),
        topicosSemSkill: topicosSemSkill.map((t) => ({ nome: t.nome, id: t.id, conceitos: t.conceitos.length })),
        skillsSemTopico: skillsSemTopico.map((s) => ({ _id: s._id, nome: s.nome })),
        topicosSemConceito: topicosSemConceito.map((t) => ({ nome: t.nome, id: t.id })),
        semSintese: semSintese.map((t) => ({ nome: t.nome, id: t.id, conceitos: t.conceitos.length })),
      },
      importarHabilidades: Math.max(0, pendentesImportar - importados),
    };
  },

  // { topico?, soltos? } — conceitos (de um tópico, ou sem tópico).
  'cerebro:listConceitos': async (req, args) => {
    const owner = await dono(req);
    let rows;
    if (args?.topico) {
      rows = await q(`SELECT ${COLS} FROM cer_conceitos WHERE owner_email = $1 AND lower(topico) = lower($2) ORDER BY lower(nome)`, [owner, args.topico]);
    } else if (args?.soltos) {
      rows = await q(`SELECT ${COLS} FROM cer_conceitos WHERE owner_email = $1 AND topico IS NULL ORDER BY updated_at DESC`, [owner]);
    } else {
      rows = await q(`SELECT ${COLS} FROM cer_conceitos WHERE owner_email = $1 ORDER BY updated_at DESC`, [owner]);
    }
    const e = await estrutura(owner);
    return {
      conceitos: rows.map(out),
      topicos: e.listaTopicos.map((t) => t.nome).sort((a, b) => a.localeCompare(b, 'pt-BR')),
    };
  },

  // Árvore de uma habilidade (para a página da habilidade no Triforce).
  'cerebro:arvoreSkill': async (req, args) => {
    const owner = await dono(req);
    const e = await estrutura(owner);
    const s = e.arvore.find((x) => x._id === args?.skillId);
    if (!s) return { topicos: [], conceitosDiretos: [], totalConceitos: 0 };
    const topicos = e.listaTopicos
      .filter((t) => t.skillIds.includes(s._id))
      .map((t) => ({ nome: t.nome, id: t.id, sintese: t.sintese, conceitos: t.conceitos }));
    return { topicos, conceitosDiretos: s.conceitosDiretos, totalConceitos: s.totalConceitos };
  },
};

export const cerebroHierarquiaMutations = {
  // { id?, nome, definicao?, exemplo?, comoAplico?, importancia?, topico?, origemTipo?, origemId?, origemTitulo? }
  'cerebro:salvarConceito': async (req, args) => {
    const owner = await dono(req);
    const cur = args?.id ? (await q(`SELECT ${COLS} FROM cer_conceitos WHERE id = $1 AND owner_email = $2`, [args.id, owner]))[0] : null;
    if (args?.id && !cur) throw httpError('Conceito não encontrado.', 404);
    const pick = (k, col) => (args[k] !== undefined ? args[k] : cur?.[col]);
    const nome = texto(pick('nome', 'nome'), 160);
    if (!nome) throw httpError('Dê um nome ao conceito.');
    const imp = pick('importancia', 'importancia');
    const ori = pick('origemTipo', 'origem_tipo') || 'manual';
    const vals = [
      nome,
      texto(pick('definicao', 'definicao')),
      texto(pick('exemplo', 'exemplo')),
      texto(pick('comoAplico', 'como_aplico')),
      IMPORTANCIAS.includes(imp) ? imp : null,
      texto(pick('topico', 'topico'), 80),
      ORIGENS.includes(ori) ? ori : 'manual',
      texto(pick('origemId', 'origem_id'), 64),
      texto(pick('origemTitulo', 'origem_titulo'), 255),
      texto(pick('porque', 'porque')),
      texto(pick('onde', 'onde')),
      texto(pick('quando', 'quando')),
      texto(pick('quandoNaoUsar', 'quando_nao_usar')),
      texto(pick('beneficios', 'beneficios')),
    ];
    if (cur) {
      await q(
        `UPDATE cer_conceitos SET nome = $1, definicao = $2, exemplo = $3, como_aplico = $4, importancia = $5, topico = $6,
           origem_tipo = $7, origem_id = $8, origem_titulo = $9, porque = $10, onde = $11, quando = $12, quando_nao_usar = $13,
           beneficios = $14, updated_at = NOW()
         WHERE id = $15 AND owner_email = $16`,
        [...vals, cur.id, owner]
      );
      return { id: cur.id };
    }
    const r = await q(
      `INSERT INTO cer_conceitos (nome, definicao, exemplo, como_aplico, importancia, topico, origem_tipo, origem_id, origem_titulo, porque, onde,
         quando, quando_nao_usar, beneficios, owner_email) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15) RETURNING id`,
      [...vals, owner]
    );
    return { id: r[0].id };
  },

  'cerebro:excluirConceito': async (req, args) => {
    const owner = await dono(req);
    await q('DELETE FROM cer_conceitos WHERE id = $1 AND owner_email = $2', [args?.id, owner]);
    return { success: true };
  },

  // Destaques 🟧/🟥 de uma semente viram conceitos (sem duplicar): { sementeId, topico? }.
  'cerebro:conceitosDeDestaques': async (req, args) => {
    const owner = await dono(req);
    const s = (await q('SELECT id, titulo, destaques FROM cer_sementes WHERE id = $1 AND owner_email = $2', [args?.sementeId, owner]))[0];
    if (!s) throw httpError('Semente não encontrada.', 404);
    const existentes = new Set(
      (await q('SELECT definicao FROM cer_conceitos WHERE owner_email = $1 AND origem_id = $2', [owner, s.id])).map((c) => norm(c.definicao))
    );
    let criados = 0;
    for (const d of s.destaques || []) {
      if (!d?.texto || !['laranja', 'vermelho'].includes(d.cor) || existentes.has(norm(d.texto))) continue;
      await q(
        `INSERT INTO cer_conceitos (owner_email, nome, definicao, importancia, topico, origem_tipo, origem_id, origem_titulo)
         VALUES ($1, $2, $3, $4, $5, 'semente', $6, $7)`,
        [owner, nomeDoTexto(d.texto).slice(0, 160), d.texto, d.cor === 'vermelho' ? 'importante' : 'principal', texto(args.topico, 80), s.id, s.titulo]
      );
      existentes.add(norm(d.texto));
      criados += 1;
    }
    return { criados };
  },

  // Importa os "Tópicos & Conceitos" das habilidades do Triforce (conceito · definição · como aplico).
  'cerebro:importarConceitosHabilidades': async (req) => {
    const owner = await dono(req);
    const [itens, ja] = await Promise.all([
      qa(
        `SELECT i.id, i.titulo, i.notas, i.aplicacao, s.id AS skill_id, s.nome AS skill FROM aln_skill_items i
           JOIN aln_skills s ON s.id = i.skill_id WHERE i.owner_email = $1 AND i.tipo = 'topico'`,
        [owner]
      ),
      q(`SELECT origem_titulo, nome, origem_id FROM cer_conceitos WHERE owner_email = $1 AND origem_tipo = 'habilidade'`, [owner]),
    ]);
    const chaves = new Set(ja.map((c) => `${c.origem_id}|${norm(c.nome)}`));
    let criados = 0;
    for (const it of itens) {
      const k = `${it.skill_id}|${norm(it.titulo)}`;
      if (!it.titulo || chaves.has(k)) continue;
      await q(
        `INSERT INTO cer_conceitos (owner_email, nome, definicao, como_aplico, origem_tipo, origem_id, origem_titulo)
         VALUES ($1, $2, $3, $4, 'habilidade', $5, $6)`,
        [owner, String(it.titulo).slice(0, 160), texto(it.notas), texto(it.aplicacao), it.skill_id, it.skill]
      );
      chaves.add(k);
      criados += 1;
    }
    return { criados };
  },
};
