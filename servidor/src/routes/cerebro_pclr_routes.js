// ============================================================
// cerebro_pclr_routes.js — Segundo Cérebro: Fluxograma PCLR 🔁
//   🎯 Metas anuais → 🔎 Pesquisa (mestres · materiais · glossário mental) → 📥 Captura (Kindle, Readwise,
//   Notion) → 💎 Lapidação (skills ▸ tópicos ▸ conceitos) → 🧠 Repetição espaçada → ➡️ Aplicação
//   (planos de ação · produtos & serviços · reuniões · vida acadêmica) → 🔁 de volta ao consumo.
//   Camadas PCLR: 1 Consumo · 2 Síntese · 3 Internalização · 4 Agrupamento · 5 Aplicação & Otimização.
// ============================================================
import { cerebroPool } from '../db_cerebro.js';
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { requireOwner, httpError, todayStr, optionalDate } from './alinhamento_routes.js';
import { addDaysStr } from './alinhamento_identidade_routes.js';

const q = (sql, params) => cerebroPool.query(sql, params).then((r) => r.rows);
const qs = (sql, params) => q(sql, params).catch(() => []);
const qa = (sql, params) =>
  alinhamentoPool
    .query(sql, params)
    .then((r) => r.rows)
    .catch(() => []);
const norm = (s) => String(s || '').trim().toLowerCase();
const texto = (v, max = 20000) => {
  if (v === undefined || v === null) return null;
  const s = String(v).trim();
  return s ? s.slice(0, max) : null;
};
const UUID = /^[0-9a-f-]{36}$/i;
const ITENS_META = { livro: 'cer_livros', curso: 'cer_cursos', pesquisa: 'cer_pesquisas', estudo: 'cer_estudos' };

async function existe(tabela) {
  for (let i = 0; i < 30; i++) {
    const t = await cerebroPool.query('SELECT to_regclass($1) AS t', [tabela]);
    if (t.rows[0].t) return true;
    await new Promise((r) => setTimeout(r, 500));
  }
  return false;
}

const schemaReady = (async () => {
  try {
    await cerebroPool.query(`
      CREATE TABLE IF NOT EXISTS cer_disciplinas (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        nome VARCHAR(255) NOT NULL,
        instituicao VARCHAR(255),
        tipo VARCHAR(20),
        periodo VARCHAR(40),
        professor VARCHAR(255),
        status VARCHAR(20) NOT NULL DEFAULT 'cursando',
        topicos TEXT[] NOT NULL DEFAULT '{}',
        notas TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_cer_disciplinas_owner ON cer_disciplinas(owner_email);
      CREATE TABLE IF NOT EXISTS cer_avaliacoes (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        disciplina_id UUID NOT NULL REFERENCES cer_disciplinas(id) ON DELETE CASCADE,
        titulo VARCHAR(255) NOT NULL,
        tipo VARCHAR(20),
        data DATE,
        peso NUMERIC(6,2),
        nota NUMERIC(6,2),
        nota_max NUMERIC(6,2),
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_cer_avaliacoes_disc ON cer_avaliacoes(disciplina_id, data);
    `);
    // Vínculo com a meta anual (Triforce) em livros, cursos, pesquisas e estudos.
    for (const t of Object.values(ITENS_META)) {
      if (await existe(t)) await cerebroPool.query(`ALTER TABLE ${t} ADD COLUMN IF NOT EXISTS meta_id VARCHAR(64)`);
    }
    if (await existe('cer_pesquisas')) await cerebroPool.query('ALTER TABLE cer_pesquisas ADD COLUMN IF NOT EXISTS origem_ideia_id VARCHAR(64)');
    if (await existe('cer_conceitos')) {
      await cerebroPool.query(`
        ALTER TABLE cer_conceitos ADD COLUMN IF NOT EXISTS porque TEXT;
        ALTER TABLE cer_conceitos ADD COLUMN IF NOT EXISTS onde TEXT;
        ALTER TABLE cer_conceitos ADD COLUMN IF NOT EXISTS quando TEXT;
      `);
    }
    if (await existe('cer_notas')) await cerebroPool.query('ALTER TABLE cer_notas ADD COLUMN IF NOT EXISTS disciplina_id VARCHAR(64)');
  } catch (err) {
    console.error('[Cerebro] Erro ao criar PCLR:', err.message);
  }
})();

export const TIPOS_DISCIPLINA = ['faculdade', 'pos', 'mestrado', 'certificacao', 'idioma', 'curso_livre', 'outro'];
export const STATUS_DISCIPLINA = ['planejada', 'cursando', 'concluida', 'trancada'];
export const TIPOS_AVALIACAO = ['prova', 'trabalho', 'seminario', 'projeto', 'exercicio', 'outro'];

async function dono(req) {
  await schemaReady;
  return requireOwner(req);
}

// ── Metas anuais ──
async function metasAnuais(owner) {
  return qa(
    `SELECT id, titulo, progresso, alvo::float8 AS alvo, atual::float8 AS atual, unidade, ciclo, foco FROM aln_goals
      WHERE owner_email = $1 AND atingida_em IS NULL AND (ciclo IS NULL OR ciclo IN ('anual','semestral'))
      ORDER BY foco DESC, created_at DESC`,
    [owner]
  );
}

async function vinculados(owner) {
  const out = [];
  for (const [tipo, tabela] of Object.entries(ITENS_META)) {
    const rows = await qs(`SELECT id, titulo, meta_id FROM ${tabela} WHERE owner_email = $1 AND meta_id IS NOT NULL`, [owner]);
    for (const r of rows) out.push({ tipo, id: r.id, titulo: r.titulo, metaId: r.meta_id });
  }
  return out;
}

// ── CSV (Readwise / Notion) ──
function parseCsv(texto) {
  const linhas = [];
  let campo = '';
  let linha = [];
  let aspas = false;
  for (let i = 0; i < texto.length; i++) {
    const c = texto[i];
    if (aspas) {
      if (c === '"' && texto[i + 1] === '"') {
        campo += '"';
        i++;
      } else if (c === '"') aspas = false;
      else campo += c;
    } else if (c === '"') aspas = true;
    else if (c === ',') {
      linha.push(campo);
      campo = '';
    } else if (c === '\n' || c === '\r') {
      if (c === '\r' && texto[i + 1] === '\n') i++;
      linha.push(campo);
      if (linha.some((x) => x !== '')) linhas.push(linha);
      linha = [];
      campo = '';
    } else campo += c;
  }
  if (campo || linha.length) {
    linha.push(campo);
    if (linha.some((x) => x !== '')) linhas.push(linha);
  }
  if (!linhas.length) return [];
  const cab = linhas[0].map((h) => h.replace(/^﻿/, '').trim());
  return linhas.slice(1).map((l) => Object.fromEntries(cab.map((h, i) => [h, (l[i] ?? '').trim()])));
}

// Livro por título (cria se não existir).
async function livroPorTitulo(owner, titulo, autor, cache) {
  const k = norm(titulo);
  if (cache.has(k)) return cache.get(k);
  let l = (await q('SELECT id FROM cer_livros WHERE owner_email = $1 AND lower(titulo) = $2 LIMIT 1', [owner, k]))[0];
  let criado = false;
  if (!l) {
    l = (
      await q(`INSERT INTO cer_livros (owner_email, titulo, autor, status) VALUES ($1, $2, $3, 'lido') RETURNING id`, [
        owner,
        String(titulo).slice(0, 255),
        texto(autor, 255),
      ])
    )[0];
    criado = true;
  }
  const v = { id: l.id, criado };
  cache.set(k, v);
  return v;
}

async function inserirFrase(owner, t, { livroId = null, autor = null } = {}, existentes) {
  const k = norm(t);
  if (!k || existentes.has(k)) return false;
  existentes.add(k);
  await q(
    `INSERT INTO cer_frases (owner_email, numero, texto, autor, livro_id)
     VALUES ($1::varchar, (SELECT COALESCE(MAX(numero), 0) + 1 FROM cer_frases WHERE owner_email = $1::varchar), $2, $3, $4)`,
    [owner, String(t).trim().slice(0, 2000), texto(autor, 255), livroId]
  );
  return true;
}

// ── PCLR: contagens e gargalos ──
async function painelPclr(owner) {
  const today = todayStr();
  const n = (sql, p = [owner]) => qs(sql, p).then((r) => r[0]?.n || 0);
  const metas = await metasAnuais(owner);
  const vinc = await vinculados(owner);
  const [
    fontes, livros, cursos, pesquisas, aPesquisar, conceitos, conceitosGlossario,
    frases, inbox, capturas30,
    topicos, topicosSintese, conceitosSemTopico, skills,
    revHoje, revTotal, conceitosSemRevisao,
    aplicadasSemMedicao, comPlano, comProduto, comReuniao, comAcademica, medidas,
    cicloPesquisas, disciplinas, avaliacoesProx,
  ] = await Promise.all([
    n('SELECT COUNT(*)::int AS n FROM cer_fontes WHERE owner_email = $1'),
    n('SELECT COUNT(*)::int AS n FROM cer_livros WHERE owner_email = $1'),
    n('SELECT COUNT(*)::int AS n FROM cer_cursos WHERE owner_email = $1'),
    n('SELECT COUNT(*)::int AS n FROM cer_pesquisas WHERE owner_email = $1'),
    n(`SELECT COUNT(*)::int AS n FROM cer_pesquisas WHERE owner_email = $1 AND status IN ('a_pesquisar','pesquisando')`),
    n('SELECT COUNT(*)::int AS n FROM cer_conceitos WHERE owner_email = $1'),
    n(`SELECT COUNT(*)::int AS n FROM cer_conceitos WHERE owner_email = $1 AND definicao IS NOT NULL AND (porque IS NOT NULL OR onde IS NOT NULL OR quando IS NOT NULL)`),
    n('SELECT COUNT(*)::int AS n FROM cer_frases WHERE owner_email = $1'),
    n(`SELECT COUNT(*)::int AS n FROM cer_notas WHERE owner_email = $1 AND para = 'inbox'`),
    n(
      `SELECT ((SELECT COUNT(*) FROM cer_frases WHERE owner_email = $1 AND created_at >= $2::date)
             + (SELECT COUNT(*) FROM cer_notas WHERE owner_email = $1 AND created_at >= $2::date))::int AS n`,
      [owner, addDaysStr(today, -29)]
    ),
    n('SELECT COUNT(*)::int AS n FROM cer_topicos WHERE owner_email = $1'),
    n(`SELECT COUNT(*)::int AS n FROM cer_topicos WHERE owner_email = $1 AND length(COALESCE(sintese, '')) >= 140`),
    n('SELECT COUNT(*)::int AS n FROM cer_conceitos WHERE owner_email = $1 AND topico IS NULL'),
    qa('SELECT COUNT(*)::int AS n FROM aln_skills WHERE owner_email = $1', [owner]).then((r) => r[0]?.n || 0),
    n('SELECT COUNT(*)::int AS n FROM cer_revisoes WHERE owner_email = $1 AND proxima <= $2::date', [owner, today]),
    n('SELECT COUNT(*)::int AS n FROM cer_revisoes WHERE owner_email = $1'),
    n(`SELECT COUNT(*)::int AS n FROM cer_conceitos WHERE owner_email = $1 AND definicao IS NULL`),
    n(`SELECT COUNT(*)::int AS n FROM cer_notas WHERE owner_email = $1 AND 'insight' = ANY(tags) AND status_insight IN ('aplicado','testando') AND kpi_depois IS NULL`),
    n(`SELECT COUNT(*)::int AS n FROM cer_notas WHERE owner_email = $1 AND 'insight' = ANY(tags) AND project_id IS NOT NULL`),
    n(`SELECT COUNT(*)::int AS n FROM cer_notas WHERE owner_email = $1 AND 'insight' = ANY(tags) AND array_length(produto_ids, 1) > 0`),
    n(`SELECT COUNT(*)::int AS n FROM cer_notas WHERE owner_email = $1 AND 'insight' = ANY(tags) AND array_length(reuniao_ids, 1) > 0`),
    n(`SELECT COUNT(*)::int AS n FROM cer_notas WHERE owner_email = $1 AND 'insight' = ANY(tags) AND disciplina_id IS NOT NULL`),
    n(`SELECT COUNT(*)::int AS n FROM cer_notas WHERE owner_email = $1 AND 'insight' = ANY(tags) AND kpi_depois IS NOT NULL`),
    n('SELECT COUNT(*)::int AS n FROM cer_pesquisas WHERE owner_email = $1 AND origem_ideia_id IS NOT NULL'),
    n(`SELECT COUNT(*)::int AS n FROM cer_disciplinas WHERE owner_email = $1 AND status = 'cursando'`),
    n('SELECT COUNT(*)::int AS n FROM cer_avaliacoes WHERE owner_email = $1 AND data BETWEEN $2::date AND $3::date AND nota IS NULL', [
      owner,
      today,
      addDaysStr(today, 14),
    ]),
  ]);
  const metasSemPesquisa = metas.filter((m) => !vinc.some((v) => v.metaId === m.id));
  const gargalo = (cond, msg) => (cond ? msg : null);
  return {
    etapas: [
      {
        chave: 'metas', titulo: 'Metas anuais', emoji: '🎯', rota: '/cerebro/metas', total: metas.length,
        detalhe: `${metas.length - metasSemPesquisa.length}/${metas.length} com estudos ligados`,
        gargalo: gargalo(metasSemPesquisa.length, `${metasSemPesquisa.length} meta(s) anual(is) sem pesquisa: o que estudar para atingi-las?`)
      },
      {
        chave: 'pesquisa', titulo: 'Pesquisa', emoji: '🔎', rota: '/cerebro/pesquisas', total: fontes + livros + cursos + pesquisas,
        detalhe: `🧙 ${fontes} mestres (quem) · 📚 ${livros + cursos + pesquisas} materiais (como) · 📖 ${conceitosGlossario}/${conceitos} no glossário completo`,
        gargalo: gargalo(aPesquisar > 5, `${aPesquisar} pesquisa(s) na fila: escolha 1 ligada a uma meta.`)
      },
      {
        chave: 'captura', titulo: 'Captura', emoji: '📥', rota: '/cerebro/importar', total: frases + inbox,
        detalhe: `${frases} frases/destaques · ${inbox} nota(s) no inbox · ${capturas30} capturas em 30 dias`,
        gargalo: gargalo(inbox > 0, `${inbox} captura(s) no inbox ainda não lapidada(s).`)
      },
      {
        chave: 'lapidacao', titulo: 'Lapidação', emoji: '💎', rota: '/cerebro/hierarquia', total: skills + topicos + conceitos,
        detalhe: `🧠 ${skills} skills · 💬 ${topicos} tópicos · 📋 ${conceitos} conceitos`,
        gargalo: gargalo(conceitosSemTopico || topicos - topicosSintese, `${conceitosSemTopico} conceito(s) sem tópico · ${topicos - topicosSintese} tópico(s) sem síntese.`)
      },
      {
        chave: 'repeticao', titulo: 'Repetição espaçada', emoji: '🧠', rota: '/cerebro/revisar', total: revTotal,
        detalhe: `${revHoje} para revisar hoje · ${revTotal} na fila`,
        gargalo: gargalo(revHoje > 0 || conceitosSemRevisao, `${revHoje} revisão(ões) hoje${conceitosSemRevisao ? ` · ${conceitosSemRevisao} conceito(s) sem definição não entram na revisão` : ''}.`)
      },
      {
        chave: 'aplicacao', titulo: 'Aplicação', emoji: '➡️', rota: '/cerebro/ideias', total: comPlano + comProduto + comReuniao + comAcademica,
        detalhe: `✅ ${comPlano} planos · 🚀 ${comProduto} produtos · 💼 ${comReuniao} reuniões · 🧑‍🎓 ${comAcademica} vida acadêmica`,
        gargalo: gargalo(aplicadasSemMedicao, `${aplicadasSemMedicao} ideia(s) aplicada(s) sem medição.`)
      },
    ],
    camadas: [
      { n: 1, titulo: 'Consumo', total: livros + cursos + pesquisas, rota: '/cerebro/biblioteca' },
      { n: 2, titulo: 'Síntese', total: topicosSintese, rota: '/cerebro/topicos' },
      { n: 3, titulo: 'Internalização', total: revTotal, rota: '/cerebro/revisar' },
      { n: 4, titulo: 'Agrupamento', total: conceitos - conceitosSemTopico, rota: '/cerebro/hierarquia' },
      { n: 5, titulo: 'Aplicação & Otimização', total: medidas, rota: '/cerebro/ideias?aba=resultados' },
    ],
    ciclo: { pesquisasGeradas: cicloPesquisas },
    academico: { disciplinas, avaliacoesProximas: avaliacoesProx },
  };
}

export const cerebroPclrQueries = {
  'cerebro:pclr': async (req) => {
    const owner = await dono(req);
    return painelPclr(owner);
  },

  // Metas anuais do Triforce com o que está ligado a cada uma (para o seletor e a tela de metas).
  'cerebro:metasAnuais': async (req) => {
    const owner = await dono(req);
    const [metas, vinc] = await Promise.all([metasAnuais(owner), vinculados(owner)]);
    return {
      metas: metas.map((m) => ({
        _id: m.id,
        titulo: m.titulo,
        progresso: m.progresso,
        foco: m.foco,
        itens: vinc.filter((v) => v.metaId === m.id),
      })),
      vinculos: vinc,
    };
  },

  // O que estudar para atingir uma meta: mestres, materiais, glossário e habilidades.
  'cerebro:estudosDaMeta': async (req, args) => {
    const owner = await dono(req);
    const metaId = String(args?.metaId || '');
    const [livros, cursos, pesquisas, estudos, skills] = await Promise.all([
      qs('SELECT id, titulo, autor, status, topicos FROM cer_livros WHERE owner_email = $1 AND meta_id = $2', [owner, metaId]),
      qs('SELECT id, titulo, criador, status, topicos FROM cer_cursos WHERE owner_email = $1 AND meta_id = $2', [owner, metaId]),
      qs('SELECT id, titulo, status, topicos, fonte_id FROM cer_pesquisas WHERE owner_email = $1 AND meta_id = $2', [owner, metaId]),
      qs('SELECT id, titulo, status, topicos FROM cer_estudos WHERE owner_email = $1 AND meta_id = $2', [owner, metaId]),
      qa('SELECT id, nome, tipo FROM aln_skills WHERE owner_email = $1 AND goal_id = $2', [owner, metaId]),
    ]);
    const cursosOk = cursos;
    const topicos = [...new Set([...livros, ...cursosOk, ...pesquisas, ...estudos].flatMap((x) => x.topicos || []).map((t) => t))];
    const fontesIds = [...new Set(pesquisas.map((p) => p.fonte_id).filter(Boolean))];
    const [glossario, mestres] = await Promise.all([
      topicos.length
        ? qs(
          `SELECT id, nome, definicao, topico FROM cer_conceitos WHERE owner_email = $1 AND lower(topico) = ANY($2::text[]) ORDER BY lower(nome) LIMIT 60`,
          [owner, topicos.map(norm)]
        )
        : [],
      fontesIds.length ? qs('SELECT id, nome, rede_social FROM cer_fontes WHERE owner_email = $1 AND id = ANY($2::uuid[])', [owner, fontesIds]) : [],
    ]);
    return {
      mestres: mestres.map(toConvex),
      materiais: [
        ...livros.map((l) => ({ tipo: 'livro', _id: l.id, titulo: l.titulo, sub: l.autor, status: l.status })),
        ...cursosOk.map((c) => ({ tipo: 'curso', _id: c.id, titulo: c.titulo, sub: c.criador, status: c.status })),
        ...pesquisas.map((p) => ({ tipo: 'pesquisa', _id: p.id, titulo: p.titulo, sub: null, status: p.status })),
        ...estudos.map((e) => ({ tipo: 'estudo', _id: e.id, titulo: e.titulo, sub: null, status: e.status })),
      ],
      glossario: glossario.map(toConvex),
      topicos,
      habilidades: skills.map((s) => ({ _id: s.id, nome: s.nome, tipo: s.tipo })),
    };
  },

  'cerebro:vidaAcademica': async (req) => {
    const owner = await dono(req);
    const today = todayStr();
    const [disc, aval] = await Promise.all([
      q(`SELECT * FROM cer_disciplinas WHERE owner_email = $1 ORDER BY (status = 'cursando') DESC, nome`, [owner]),
      q(
        `SELECT id, disciplina_id, titulo, tipo, data::text AS data, peso::float8 AS peso, nota::float8 AS nota, nota_max::float8 AS nota_max
           FROM cer_avaliacoes WHERE owner_email = $1 ORDER BY data NULLS LAST`,
        [owner]
      ),
    ]);
    const disciplinas = disc.map((d) => {
      const av = aval.filter((a) => a.disciplina_id === d.id);
      const comNota = av.filter((a) => a.nota != null);
      const pesoTotal = comNota.reduce((s, a) => s + (a.peso || 1), 0);
      // Média ponderada normalizada para 0–10.
      const media = pesoTotal
        ? Math.round((comNota.reduce((s, a) => s + ((a.nota / (a.nota_max || 10)) * 10) * (a.peso || 1), 0) / pesoTotal) * 10) / 10
        : null;
      const proxima = av.find((a) => a.nota == null && a.data && a.data >= today) || null;
      return {
        ...toConvex(d),
        avaliacoes: av.map(toConvex),
        media,
        proxima: proxima ? toConvex(proxima) : null,
        diasProxima: proxima ? Math.round((Date.parse(proxima.data) - Date.parse(today)) / 86400000) : null,
      };
    });
    return {
      disciplinas,
      proximas: aval
        .filter((a) => a.nota == null && a.data && a.data >= today)
        .slice(0, 8)
        .map((a) => ({ ...toConvex(a), disciplina: disc.find((d) => d.id === a.disciplina_id)?.nome || '' })),
    };
  },
};

export const cerebroPclrMutations = {
  // { tipo: livro|curso|pesquisa|estudo, id, metaId | null }
  'cerebro:vincularMeta': async (req, args) => {
    const owner = await dono(req);
    const tabela = ITENS_META[args?.tipo];
    if (!tabela) throw httpError('Tipo inválido.');
    const metaId = args.metaId && UUID.test(String(args.metaId)) ? String(args.metaId) : null;
    await q(`UPDATE ${tabela} SET meta_id = $1 WHERE id = $2 AND owner_email = $3`, [metaId, args.id, owner]);
    return { success: true };
  },

  // Kindle "My Clippings.txt": destaques viram frases ligadas ao livro (criado se não existir).
  'cerebro:importarKindle': async (req, args) => {
    const owner = await dono(req);
    const conteudo = String(args?.conteudo || '');
    if (conteudo.length > 5_000_000) throw httpError('Arquivo grande demais (máx. 5 MB).');
    const existentes = new Set((await q('SELECT texto FROM cer_frases WHERE owner_email = $1', [owner])).map((f) => norm(f.texto)));
    const cache = new Map();
    let frases = 0;
    let notas = 0;
    for (const bloco of conteudo.split(/={5,}/)) {
      const linhas = bloco.replace(/^﻿/, '').split(/\r?\n/).map((l) => l.trim()).filter((l, i, a) => l || (i > 0 && a[i - 1]));
      const limpas = linhas.filter(Boolean);
      if (limpas.length < 3) continue;
      const cab = limpas[0];
      const meta = limpas[1].toLowerCase();
      const corpo = limpas.slice(2).join(' ').trim();
      if (!corpo || /marcador|bookmark/.test(meta)) continue;
      const m = cab.match(/^(.*?)\s*\(([^()]*)\)\s*$/);
      const titulo = (m ? m[1] : cab).trim();
      const autor = m ? m[2].trim() : null;
      if (!titulo) continue;
      const livro = await livroPorTitulo(owner, titulo, autor, cache);
      if (/nota|note/.test(meta) && !/destaque|highlight/.test(meta)) {
        await q(
          `INSERT INTO cer_notas (owner_email, texto, para, tags, origem, ref_tipo, ref_id, ref_titulo) VALUES ($1, $2, 'inbox', '{}', 'kindle', 'livro', $3, $4)`,
          [owner, corpo.slice(0, 20000), livro.id, titulo.slice(0, 255)]
        );
        notas += 1;
      } else if (await inserirFrase(owner, corpo, { livroId: livro.id, autor }, existentes)) {
        frases += 1;
      }
    }
    return { frases, notas, livrosCriados: [...cache.values()].filter((l) => l.criado).length };
  },

  // Readwise (CSV exportado): Highlight, Book Title, Book Author, Note, Tags…
  'cerebro:importarReadwise': async (req, args) => {
    const owner = await dono(req);
    const linhas = parseCsv(String(args?.conteudo || ''));
    if (!linhas.length) throw httpError('CSV vazio ou inválido.');
    const pega = (l, ...nomes) => {
      for (const n of nomes) {
        const k = Object.keys(l).find((x) => norm(x) === norm(n));
        if (k && l[k]) return l[k];
      }
      return '';
    };
    const existentes = new Set((await q('SELECT texto FROM cer_frases WHERE owner_email = $1', [owner])).map((f) => norm(f.texto)));
    const cache = new Map();
    let frases = 0;
    let notas = 0;
    for (const l of linhas) {
      const destaque = pega(l, 'Highlight', 'Destaque');
      const titulo = pega(l, 'Book Title', 'Title', 'Título') || 'Sem título';
      const autor = pega(l, 'Book Author', 'Author', 'Autor');
      const nota = pega(l, 'Note', 'Nota');
      const tags = pega(l, 'Tags', 'Document tags')
        .split(/[,;]/)
        .map((t) => t.trim())
        .filter(Boolean);
      if (!destaque) continue;
      const livro = await livroPorTitulo(owner, titulo, autor, cache);
      if (tags.length) {
        await q(
          `UPDATE cer_livros SET topicos = (SELECT ARRAY(SELECT DISTINCT unnest(topicos || $1::text[]))) WHERE id = $2`,
          [tags.slice(0, 20), livro.id]
        );
      }
      if (await inserirFrase(owner, destaque, { livroId: livro.id, autor }, existentes)) frases += 1;
      if (nota) {
        await q(
          `INSERT INTO cer_notas (owner_email, texto, para, tags, origem, ref_tipo, ref_id, ref_titulo) VALUES ($1, $2, 'inbox', $3, 'readwise', 'livro', $4, $5)`,
          [owner, `${nota}\n\n“${destaque.slice(0, 500)}”`, tags.slice(0, 20), livro.id, titulo.slice(0, 255)]
        );
        notas += 1;
      }
    }
    return { frases, notas, livrosCriados: [...cache.values()].filter((x) => x.criado).length };
  },

  // Notion exportado: Markdown → Sementes (# H1 · ## H2 · ### H3) | CSV → notas no inbox.
  'cerebro:importarNotion': async (req, args) => {
    const owner = await dono(req);
    const conteudo = String(args?.conteudo || '');
    const nome = texto(args?.nome, 200) || 'Importado do Notion';
    if (args?.formato === 'csv') {
      const linhas = parseCsv(conteudo);
      let notas = 0;
      for (const l of linhas) {
        const chaves = Object.keys(l);
        const titulo = l[chaves[0]] || null;
        const corpo = chaves
          .slice(1)
          .filter((k) => l[k])
          .map((k) => `${k}: ${l[k]}`)
          .join('\n');
        if (!titulo && !corpo) continue;
        await q(`INSERT INTO cer_notas (owner_email, titulo, texto, para, tags, origem) VALUES ($1, $2, $3, 'inbox', '{}', 'notion')`, [
          owner,
          titulo ? String(titulo).slice(0, 255) : null,
          (corpo || titulo).slice(0, 20000),
        ]);
        notas += 1;
      }
      return { notas, sementes: 0 };
    }
    // Markdown: monta a árvore de sementes respeitando os níveis de heading.
    const linhas = conteudo.replace(/^﻿/, '').split(/\r?\n/);
    const raiz = { nivel: 0, titulo: nome.replace(/\.md$/i, '').replace(/\s+[0-9a-f]{32}$/i, ''), conteudo: [], filhos: [] };
    const pilha = [raiz];
    for (const l of linhas) {
      const h = l.match(/^(#{1,3})\s+(.+)$/);
      if (h) {
        const nivel = h[1].length;
        while (pilha.length > 1 && pilha[pilha.length - 1].nivel >= nivel) pilha.pop();
        const no = { nivel, titulo: h[2].trim(), conteudo: [], filhos: [] };
        pilha[pilha.length - 1].filhos.push(no);
        pilha.push(no);
      } else {
        pilha[pilha.length - 1].conteudo.push(l);
      }
    }
    let sementes = 0;
    const criar = async (no, parentId, nivel) => {
      if (nivel > 3) {
        // Mais fundo que H3: vira conteúdo do pai.
        return;
      }
      const corpo = [no.conteudo.join('\n').trim(), ...no.filhos.filter(() => nivel === 3).map((f) => `## ${f.titulo}\n${f.conteudo.join('\n')}`)]
        .filter(Boolean)
        .join('\n\n');
      const r = await q(
        `INSERT INTO cer_sementes (owner_email, parent_id, nivel, titulo, conteudo, ordem)
         VALUES ($1::varchar, $2::uuid, $3, $4, $5, (SELECT COALESCE(MAX(ordem), 0) + 1 FROM cer_sementes WHERE owner_email = $1::varchar AND parent_id IS NOT DISTINCT FROM $2::uuid))
         RETURNING id`,
        [owner, parentId, nivel, String(no.titulo).slice(0, 255), corpo ? corpo.slice(0, 200000) : null]
      );
      sementes += 1;
      if (nivel < 3) for (const f of no.filhos) await criar(f, r[0].id, nivel + 1);
    };
    // O arquivo vira uma grande área (H1); headings # viram sub-áreas, ## estudos.
    if (raiz.filhos.length === 1 && raiz.filhos[0].nivel === 1 && !raiz.conteudo.join('').trim()) {
      await criar(raiz.filhos[0], null, 1);
    } else {
      await criar(raiz, null, 1);
    }
    return { sementes, notas: 0 };
  },

  // ── Vida Acadêmica ──
  // { id?, nome, instituicao?, tipo?, periodo?, professor?, status?, topicos?, notas? }
  'cerebro:salvarDisciplina': async (req, args) => {
    const owner = await dono(req);
    const nome = texto(args?.nome, 255);
    if (!nome) throw httpError('Dê um nome à disciplina.');
    const tipo = TIPOS_DISCIPLINA.includes(args.tipo) ? args.tipo : null;
    const status = STATUS_DISCIPLINA.includes(args.status) ? args.status : 'cursando';
    const topicos = Array.isArray(args.topicos) ? [...new Set(args.topicos.map((t) => String(t).trim()).filter(Boolean))].slice(0, 50) : [];
    const vals = [nome, texto(args.instituicao, 255), tipo, texto(args.periodo, 40), texto(args.professor, 255), status, topicos, texto(args.notas)];
    if (args.id) {
      const r = await q(
        `UPDATE cer_disciplinas SET nome = $1, instituicao = $2, tipo = $3, periodo = $4, professor = $5, status = $6, topicos = $7, notas = $8,
           updated_at = NOW() WHERE id = $9 AND owner_email = $10 RETURNING id`,
        [...vals, args.id, owner]
      );
      if (!r[0]) throw httpError('Disciplina não encontrada.', 404);
      return { id: r[0].id };
    }
    const r = await q(
      `INSERT INTO cer_disciplinas (nome, instituicao, tipo, periodo, professor, status, topicos, notas, owner_email)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9) RETURNING id`,
      [...vals, owner]
    );
    return { id: r[0].id };
  },

  'cerebro:excluirDisciplina': async (req, args) => {
    const owner = await dono(req);
    await q('DELETE FROM cer_disciplinas WHERE id = $1 AND owner_email = $2', [args?.id, owner]);
    return { success: true };
  },

  // { id?, disciplinaId, titulo, tipo?, data?, peso?, nota?, notaMax? }
  'cerebro:salvarAvaliacao': async (req, args) => {
    const owner = await dono(req);
    const d = (await q('SELECT id FROM cer_disciplinas WHERE id = $1 AND owner_email = $2', [args?.disciplinaId, owner]))[0];
    if (!d) throw httpError('Disciplina não encontrada.', 404);
    const titulo = texto(args.titulo, 255);
    if (!titulo) throw httpError('Dê um nome à avaliação.');
    const num = (v) => (v == null || v === '' ? null : Number(String(v).replace(',', '.')));
    const vals = [
      titulo,
      TIPOS_AVALIACAO.includes(args.tipo) ? args.tipo : 'prova',
      optionalDate(args.data, 'Data'),
      num(args.peso),
      num(args.nota),
      num(args.notaMax) ?? 10,
    ];
    if (args.id) {
      await q(
        `UPDATE cer_avaliacoes SET titulo = $1, tipo = $2, data = $3, peso = $4, nota = $5, nota_max = $6 WHERE id = $7 AND owner_email = $8`,
        [...vals, args.id, owner]
      );
      return { id: args.id };
    }
    const r = await q(
      `INSERT INTO cer_avaliacoes (titulo, tipo, data, peso, nota, nota_max, disciplina_id, owner_email) VALUES ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING id`,
      [...vals, d.id, owner]
    );
    return { id: r[0].id };
  },

  'cerebro:excluirAvaliacao': async (req, args) => {
    const owner = await dono(req);
    await q('DELETE FROM cer_avaliacoes WHERE id = $1 AND owner_email = $2', [args?.id, owner]);
    return { success: true };
  },
};

// Tópicos das disciplinas com prova nos próximos 7 dias (revisão prioritária).
export async function topicosComProva(owner) {
  const today = todayStr();
  const rows = await qs(
    `SELECT DISTINCT unnest(d.topicos) AS t FROM cer_disciplinas d JOIN cer_avaliacoes a ON a.disciplina_id = d.id
      WHERE d.owner_email = $1 AND a.nota IS NULL AND a.data BETWEEN $2::date AND $3::date`,
    [owner, today, addDaysStr(today, 7)]
  );
  return rows.map((r) => norm(r.t));
}
