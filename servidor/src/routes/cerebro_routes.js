// ============================================================
// cerebro_routes.js — Segundo Cérebro APP (organização mental)
// Módulo inicial: Biblioteca (livros).
// Emulação estilo Convex (path-based) sobre PostgreSQL (tabelas cer_*)
// Tenant = usuário logado (e-mail do JWT compartilhado do FlowOS).
// ============================================================
import { cerebroPool } from '../db_cerebro.js';
import { toConvex, getUserEmailFromRequest } from './convex_emu_core.js';

// ── Bootstrap de schema (idempotente, mesmo padrão do fin_*/auto_*) ───────────
const schemaReady = (async () => {
  try {
    await cerebroPool.query(`
      CREATE TABLE IF NOT EXISTS cer_livros (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        titulo VARCHAR(255) NOT NULL,
        autor VARCHAR(255),
        camada_aprendizado VARCHAR(120),
        status VARCHAR(20) NOT NULL DEFAULT 'quero_ler',
        favorito BOOLEAN NOT NULL DEFAULT FALSE,
        data_inicio DATE,
        data_termino DATE,
        paginas_lidas INTEGER NOT NULL DEFAULT 0,
        total_paginas INTEGER,
        habilidades TEXT[] NOT NULL DEFAULT '{}',
        nota SMALLINT,
        ano_leitura SMALLINT,
        fonte_inspiracao VARCHAR(255),
        frases JSONB NOT NULL DEFAULT '[]'::jsonb,
        topicos TEXT[] NOT NULL DEFAULT '{}',
        arquivos JSONB NOT NULL DEFAULT '[]'::jsonb,
        link TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_cer_livros_owner ON cer_livros(owner_email, updated_at DESC);
      ALTER TABLE cer_livros ADD COLUMN IF NOT EXISTS conta VARCHAR(160);
      ALTER TABLE cer_livros ADD COLUMN IF NOT EXISTS capa_url TEXT;

      -- Notas (captura rápida, organizadas pelo método PARA). Também usadas pelo Triforce,
      -- que liga a nota a um projeto/pilar/habilidade/meta/visão/tarefa (ref_*).
      CREATE TABLE IF NOT EXISTS cer_notas (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        titulo VARCHAR(255),
        texto TEXT NOT NULL,
        para VARCHAR(12) NOT NULL DEFAULT 'recurso',
        tags TEXT[] NOT NULL DEFAULT '{}',
        fixada BOOLEAN NOT NULL DEFAULT FALSE,
        origem VARCHAR(30),
        ref_tipo VARCHAR(20),
        ref_id VARCHAR(64),
        ref_titulo VARCHAR(255),
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_cer_notas_owner ON cer_notas(owner_email, updated_at DESC);
      CREATE INDEX IF NOT EXISTS idx_cer_notas_ref ON cer_notas(owner_email, ref_tipo, ref_id);

      -- Contas de E-mail gerenciadas pelo usuário no Segundo Cérebro
      CREATE TABLE IF NOT EXISTS cer_emails (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        endereco VARCHAR(255) NOT NULL,
        nome_rotulo VARCHAR(120),
        provedor VARCHAR(60) NOT NULL DEFAULT 'Gmail',
        finalidade VARCHAR(80) NOT NULL DEFAULT 'Pessoal',
        status VARCHAR(30) NOT NULL DEFAULT 'ativo',
        email_recuperacao VARCHAR(255),
        telefone_vinculado VARCHAR(60),
        observacoes TEXT,
        principal BOOLEAN NOT NULL DEFAULT FALSE,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_cer_emails_owner ON cer_emails(owner_email, principal DESC, updated_at DESC);
      ALTER TABLE cer_emails ADD COLUMN IF NOT EXISTS senha TEXT;
      ALTER TABLE cer_emails ADD COLUMN IF NOT EXISTS plataformas TEXT;

      -- Links importantes salvos pelo usuário no Segundo Cérebro
      CREATE TABLE IF NOT EXISTS cer_links (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        titulo VARCHAR(255) NOT NULL,
        url TEXT NOT NULL,
        categoria VARCHAR(80) NOT NULL DEFAULT 'Geral',
        descricao TEXT,
        tags TEXT[] NOT NULL DEFAULT '{}',
        favorito BOOLEAN NOT NULL DEFAULT FALSE,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_cer_links_owner ON cer_links(owner_email, favorito DESC, updated_at DESC);
    `);
    console.log('[Cerebro] Schema cer_* pronto.');
  } catch (err) {
    console.error('[Cerebro] Erro ao criar schema:', err.message);
  }
})();

// ── Constantes ────────────────────────────────────────────────────────────────

const STATUS_LIVRO = ['quero_ler', 'lendo', 'pausado', 'lido', 'abandonado'];

// DATE vira texto 'YYYY-MM-DD' no SELECT para não sofrer conversão de fuso no pg/toConvex.
const LIVRO_COLS = `
  id, titulo, autor, camada_aprendizado, status, favorito,
  data_inicio::text AS data_inicio, data_termino::text AS data_termino,
  paginas_lidas, total_paginas, habilidades, nota, ano_leitura, fonte_inspiracao,
  frases, topicos, arquivos, link, conta, capa_url, created_at, updated_at`;

// ── Helpers ───────────────────────────────────────────────────────────────────

function todayStr() {
  return new Date().toLocaleDateString('en-CA', { timeZone: 'America/Sao_Paulo' });
}

function diffDays(fromStr, toStr) {
  const [ay, am, ad] = fromStr.split('-').map(Number);
  const [by, bm, bd] = toStr.split('-').map(Number);
  return Math.round((Date.UTC(by, bm - 1, bd) - Date.UTC(ay, am - 1, ad)) / 86400000);
}

function httpError(message, statusCode = 400) {
  const err = new Error(message);
  err.statusCode = statusCode;
  return err;
}

async function requireOwner(req) {
  await schemaReady;
  const email = await getUserEmailFromRequest(req);
  if (!email) throw httpError('Não autorizado.', 401);
  return email.toLowerCase();
}

function cleanText(value, max = 255) {
  if (value === undefined || value === null) return null;
  const s = String(value).trim();
  return s ? s.slice(0, max) : null;
}

function cleanDate(value, label) {
  if (value === undefined || value === null || value === '') return null;
  const s = String(value).slice(0, 10);
  if (!/^\d{4}-\d{2}-\d{2}$/.test(s)) throw httpError(`${label} inválida (AAAA-MM-DD).`);
  return s;
}

function cleanInt(value, { min = 0, max = 100000 } = {}) {
  if (value === undefined || value === null || value === '') return null;
  const n = parseInt(value, 10);
  if (!Number.isFinite(n)) return null;
  return Math.min(max, Math.max(min, n));
}

// Lista de tags (habilidades/tópicos): trim, sem vazios, sem duplicatas (case-insensitive).
function cleanTags(value) {
  if (!Array.isArray(value)) return [];
  const seen = new Set();
  const out = [];
  for (const raw of value) {
    const tag = String(raw ?? '').trim().slice(0, 80);
    const key = tag.toLowerCase();
    if (!tag || seen.has(key)) continue;
    seen.add(key);
    out.push(tag);
  }
  return out;
}

function cleanFrases(value) {
  if (!Array.isArray(value)) return [];
  return value
    .map((f) => {
      const texto = String((typeof f === 'string' ? f : f?.texto) ?? '').trim();
      if (!texto) return null;
      const pagina = typeof f === 'object' ? cleanInt(f?.pagina, { min: 1 }) : null;
      return { texto: texto.slice(0, 2000), pagina };
    })
    .filter(Boolean);
}

function cleanArquivos(value) {
  if (!Array.isArray(value)) return [];
  return value
    .map((a) => {
      const storageId = cleanText(a?.storageId);
      if (!storageId) return null;
      return {
        storageId,
        nome: cleanText(a?.nome) || storageId,
        mime: cleanText(a?.mime, 120),
        tamanho: cleanInt(a?.tamanho, { min: 0, max: 1e10 }),
      };
    })
    .filter(Boolean);
}

// Normaliza o payload de criação/edição. `current` = linha atual (edição parcial).
function normalizeInput(args, current = null) {
  const has = (key) => args[key] !== undefined;
  const pick = (key, fallback) => (has(key) ? args[key] : fallback);
  const today = todayStr();

  const titulo = cleanText(pick('titulo', current?.titulo));
  if (!titulo) throw httpError('Informe o título do livro.');

  const status = pick('status', current?.status) || 'quero_ler';
  if (!STATUS_LIVRO.includes(status)) throw httpError('Status de leitura inválido.');

  const totalPaginas = cleanInt(pick('totalPaginas', current?.total_paginas), { min: 1 });
  let paginasLidas = cleanInt(pick('paginasLidas', current?.paginas_lidas)) ?? 0;
  if (totalPaginas) paginasLidas = Math.min(paginasLidas, totalPaginas);

  let dataInicio = cleanDate(pick('dataInicio', current?.data_inicio), 'Data de início');
  let dataTermino = cleanDate(pick('dataTermino', current?.data_termino), 'Data de término');

  // Coerência do status com datas/páginas.
  if (status === 'lendo' && !dataInicio) dataInicio = today;
  if (status === 'lido') {
    if (!dataTermino) dataTermino = today;
    if (totalPaginas) paginasLidas = totalPaginas;
  }
  if (dataInicio && dataTermino && dataTermino < dataInicio) {
    throw httpError('A data de término não pode ser anterior à data de início.');
  }

  let anoLeitura = cleanInt(pick('anoLeitura', current?.ano_leitura), { min: 1900, max: 2200 });
  if (!anoLeitura && status === 'lido' && dataTermino) anoLeitura = Number(dataTermino.slice(0, 4));

  const notaRaw = pick('nota', current?.nota);
  const nota = notaRaw === null || notaRaw === '' || notaRaw === undefined ? null : cleanInt(notaRaw, { min: 0, max: 5 });

  return {
    titulo,
    autor: cleanText(pick('autor', current?.autor)),
    camadaAprendizado: cleanText(pick('camadaAprendizado', current?.camada_aprendizado), 120),
    status,
    favorito: !!pick('favorito', current?.favorito),
    dataInicio,
    dataTermino,
    paginasLidas,
    totalPaginas,
    habilidades: cleanTags(pick('habilidades', current?.habilidades)),
    nota,
    anoLeitura,
    fonteInspiracao: cleanText(pick('fonteInspiracao', current?.fonte_inspiracao)),
    frases: cleanFrases(pick('frases', current?.frases)),
    topicos: cleanTags(pick('topicos', current?.topicos)),
    arquivos: cleanArquivos(pick('arquivos', current?.arquivos)),
    link: cleanText(pick('link', current?.link), 2000),
    conta: cleanText(pick('conta', current?.conta), 160),
    capaUrl: cleanText(pick('capaUrl', current?.capa_url), 2000),
  };
}

// Campos derivados: progresso, "lido" e tempo de leitura.
function decorate(row, today) {
  const livro = toConvex(row);
  const total = row.total_paginas || 0;
  const lidas = row.paginas_lidas || 0;
  livro.progresso = row.status === 'lido' ? 100 : total > 0 ? Math.round((lidas / total) * 100) : 0;
  livro.lido = row.status === 'lido';
  livro.paginasRestantes = total > 0 ? Math.max(0, total - lidas) : null;

  // Tempo de leitura: início → término (lido) ou início → hoje (em andamento).
  let diasLeitura = null;
  if (row.data_inicio) {
    const fim = row.status === 'lido' || row.status === 'abandonado' ? row.data_termino : today;
    if (fim) diasLeitura = Math.max(0, diffDays(row.data_inicio, fim)) + 1;
  }
  livro.diasLeitura = diasLeitura;
  livro.ultimaEdicao = livro.updatedAt;
  return livro;
}

async function loadLivro(owner, id) {
  if (!id) throw httpError('Livro não informado.');
  const res = await cerebroPool.query(
    `SELECT ${LIVRO_COLS} FROM cer_livros WHERE id = $1 AND owner_email = $2 LIMIT 1`,
    [id, owner]
  );
  if (!res.rows[0]) throw httpError('Livro não encontrado.', 404);
  return res.rows[0];
}

function inputParams(input) {
  return [
    input.titulo, input.autor, input.camadaAprendizado, input.status, input.favorito,
    input.dataInicio, input.dataTermino, input.paginasLidas, input.totalPaginas,
    input.habilidades, input.nota, input.anoLeitura, input.fonteInspiracao,
    JSON.stringify(input.frases), input.topicos, JSON.stringify(input.arquivos), input.link,
    input.conta, input.capaUrl,
  ];
}

// ── Notas (PARA: projeto · área · recurso · arquivo) ──────────────────────────
const PARA = ['projeto', 'area', 'recurso', 'arquivo', 'inbox'];
const REF_TIPOS = ['projeto', 'pilar', 'habilidade', 'meta', 'visao', 'tarefa', 'livro'];
const NOTA_COLS = 'id, titulo, texto, para, tags, fixada, origem, ref_tipo, ref_id, ref_titulo, created_at, updated_at';

function normalizeNota(args, current = null) {
  const pick = (k, col = k) => (args[k] !== undefined ? args[k] : current?.[col]);
  const texto = String(pick('texto') ?? '').trim();
  if (!texto) throw httpError('Escreva a nota.');
  const para = pick('para') || 'inbox';
  if (!PARA.includes(para)) throw httpError('Categoria PARA inválida.');
  const refTipo = pick('refTipo', 'ref_tipo') || null;
  if (refTipo && !REF_TIPOS.includes(refTipo)) throw httpError('Referência inválida.');
  return {
    titulo: cleanText(pick('titulo')),
    texto: texto.slice(0, 20000),
    para,
    tags: cleanTags(pick('tags') || []),
    fixada: !!pick('fixada'),
    origem: cleanText(pick('origem'), 30),
    refTipo,
    refId: refTipo ? cleanText(pick('refId', 'ref_id'), 64) : null,
    refTitulo: refTipo ? cleanText(pick('refTitulo', 'ref_titulo')) : null,
  };
}

// ── Queries ──────────────────────────────────────────────────────────────────

export const cerebroQueries = {
  // Notas: todas, ou só as de uma referência (ex.: { refTipo: 'projeto', refId }).
  'cerebro:listNotas': async (req, args) => {
    const owner = await requireOwner(req);
    const params = [owner];
    let filtro = '';
    if (args?.refTipo && args?.refId) {
      params.push(args.refTipo, String(args.refId));
      filtro = 'AND ref_tipo = $2 AND ref_id = $3';
    }
    const res = await cerebroPool.query(
      `SELECT ${NOTA_COLS} FROM cer_notas WHERE owner_email = $1 ${filtro}
        ORDER BY fixada DESC, updated_at DESC LIMIT 500`,
      params
    );
    const notas = res.rows.map(toConvex);
    return {
      notas,
      resumo: Object.fromEntries(PARA.map((p) => [p, notas.filter((n) => n.para === p).length])),
      tags: [...new Set(notas.flatMap((n) => n.tags || []))].sort((a, b) => a.localeCompare(b, 'pt-BR')),
    };
  },

  'cerebro:getUserContext': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) return { isAuthenticated: false };
    return {
      isAuthenticated: true,
      user: { _id: email, email, name: email.split('@')[0], role: 'cerebro_admin' },
    };
  },

  // Lista a biblioteca inteira + resumo + sugestões de autocomplete (um round-trip para a home).
  'cerebro:listLivros': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const anoAtual = Number(today.slice(0, 4));

    const res = await cerebroPool.query(
      `SELECT ${LIVRO_COLS} FROM cer_livros WHERE owner_email = $1 ORDER BY updated_at DESC`,
      [owner]
    );
    const livros = res.rows.map((row) => decorate(row, today));

    const lidos = livros.filter((l) => l.lido);
    const notas = lidos.map((l) => l.nota).filter((n) => n !== null && n !== undefined);
    const distinct = (values) =>
      [...new Set(values.filter(Boolean).map((v) => String(v).trim()))].sort((a, b) => a.localeCompare(b, 'pt-BR'));

    return {
      livros,
      resumo: {
        total: livros.length,
        lidos: lidos.length,
        lendo: livros.filter((l) => l.status === 'lendo').length,
        queroLer: livros.filter((l) => l.status === 'quero_ler').length,
        favoritos: livros.filter((l) => l.favorito).length,
        lidosNoAno: lidos.filter((l) => l.anoLeitura === anoAtual).length,
        anoAtual,
        paginasLidas: livros.reduce((acc, l) => acc + (l.paginasLidas || 0), 0),
        notaMedia: notas.length ? Math.round((notas.reduce((a, b) => a + b, 0) / notas.length) * 10) / 10 : null,
      },
      sugestoes: {
        camadas: distinct(livros.map((l) => l.camadaAprendizado)),
        habilidades: distinct(livros.flatMap((l) => l.habilidades || [])),
        topicos: distinct(livros.flatMap((l) => l.topicos || [])),
        fontes: distinct(livros.map((l) => l.fonteInspiracao)),
        autores: distinct(livros.map((l) => l.autor)),
        contas: distinct(livros.map((l) => l.conta)),
      },
      hoje: today,
    };
  },

  'cerebro:getLivro': async (req, args) => {
    const owner = await requireOwner(req);
    const row = await loadLivro(owner, args?.id);
    return decorate(row, todayStr());
  },

  // ── E-mails gerenciados no Segundo Cérebro ──────────────────────────────────

  'cerebro:listEmails': async (req) => {
    const owner = await requireOwner(req);
    const res = await cerebroPool.query(
      `SELECT id, endereco,
              nome_rotulo AS "nomeRotulo",
              provedor, finalidade, status,
              email_recuperacao AS "emailRecuperacao",
              telefone_vinculado AS "telefoneVinculado",
              senha, plataformas,
              observacoes, principal,
              created_at AS "createdAt",
              updated_at AS "updatedAt"
         FROM cer_emails
        WHERE owner_email = $1
        ORDER BY principal DESC,
                 CASE status WHEN 'ativo' THEN 0 WHEN 'secundario' THEN 1 ELSE 2 END,
                 updated_at DESC`,
      [owner]
    );
    // Comunidades e cursos ligados a cada conta (tabelas criadas por cerebro_comunidades/cursos_routes).
    const [com, cur] = await Promise.all([
      cerebroPool.query('SELECT id, nome, email_id FROM cer_comunidades WHERE owner_email = $1 AND email_id IS NOT NULL', [owner]).then((r) => r.rows).catch(() => []),
      cerebroPool.query('SELECT id, titulo, email_id FROM cer_cursos WHERE owner_email = $1 AND email_id IS NOT NULL', [owner]).then((r) => r.rows).catch(() => []),
    ]);
    const emails = res.rows.map((e) => ({
      ...e,
      comunidades: com.filter((c) => c.email_id === e.id).map((c) => ({ id: c.id, nome: c.nome })),
      cursos: cur.filter((c) => c.email_id === e.id).map((c) => ({ id: c.id, titulo: c.titulo })),
    }));
    return {
      emails,
      resumo: {
        total: emails.length,
        ativos: emails.filter((e) => e.status === 'ativo').length,
        principais: emails.filter((e) => e.principal === true).length,
      },
    };
  },

  // ── Links importantes no Segundo Cérebro ────────────────────────────────────

  'cerebro:listLinks': async (req) => {
    const owner = await requireOwner(req);
    const res = await cerebroPool.query(
      `SELECT id, titulo, url, categoria, descricao, tags, favorito,
              created_at AS "createdAt", updated_at AS "updatedAt"
         FROM cer_links
        WHERE owner_email = $1
        ORDER BY favorito DESC, updated_at DESC`,
      [owner]
    );
    const links = res.rows;
    const categorias = new Set(
      links.map((l) => (l.categoria || '').trim()).filter(Boolean)
    );
    return {
      links,
      resumo: {
        total: links.length,
        favoritos: links.filter((l) => l.favorito === true).length,
        categorias: categorias.size,
      },
    };
  },
};

// ── Mutations ────────────────────────────────────────────────────────────────

export const cerebroMutations = {
  'cerebro:createLivro': async (req, args) => {
    const owner = await requireOwner(req);
    const input = normalizeInput(args || {});
    const res = await cerebroPool.query(
      `INSERT INTO cer_livros (
         titulo, autor, camada_aprendizado, status, favorito, data_inicio, data_termino,
         paginas_lidas, total_paginas, habilidades, nota, ano_leitura, fonte_inspiracao,
         frases, topicos, arquivos, link, conta, capa_url, owner_email
       ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14::jsonb,$15,$16::jsonb,$17,$18,$19,$20)
       RETURNING ${LIVRO_COLS}`,
      [...inputParams(input), owner]
    );
    return decorate(res.rows[0], todayStr());
  },

  // Edição parcial: campos ausentes em `args` mantêm o valor atual.
  'cerebro:updateLivro': async (req, args) => {
    const owner = await requireOwner(req);
    const current = await loadLivro(owner, args?.id);
    const input = normalizeInput(args, current);
    const res = await cerebroPool.query(
      `UPDATE cer_livros SET
         titulo = $1, autor = $2, camada_aprendizado = $3, status = $4, favorito = $5,
         data_inicio = $6, data_termino = $7, paginas_lidas = $8, total_paginas = $9,
         habilidades = $10, nota = $11, ano_leitura = $12, fonte_inspiracao = $13,
         frases = $14::jsonb, topicos = $15, arquivos = $16::jsonb, link = $17,
         conta = $18, capa_url = $19,
         updated_at = NOW()
       WHERE id = $20 AND owner_email = $21
       RETURNING ${LIVRO_COLS}`,
      [...inputParams(input), current.id, owner]
    );
    return decorate(res.rows[0], todayStr());
  },

  // Atalho da tela de detalhe: registra páginas lidas. Ao chegar no total, marca como lido.
  'cerebro:updateProgresso': async (req, args) => {
    const owner = await requireOwner(req);
    const current = await loadLivro(owner, args?.id);
    const paginasLidas = cleanInt(args?.paginasLidas) ?? 0;
    const total = current.total_paginas;

    let status = current.status;
    if (total && paginasLidas >= total) status = 'lido';
    else if (paginasLidas > 0 && (status === 'quero_ler' || status === 'lido')) status = 'lendo';

    const input = normalizeInput({ paginasLidas, status }, current);
    // Saindo de "lido" (páginas reduzidas): limpa o término automático.
    if (current.status === 'lido' && status !== 'lido') input.dataTermino = null;

    const res = await cerebroPool.query(
      `UPDATE cer_livros SET status = $1, paginas_lidas = $2, data_inicio = $3, data_termino = $4,
              ano_leitura = $5, updated_at = NOW()
        WHERE id = $6 AND owner_email = $7
        RETURNING ${LIVRO_COLS}`,
      [input.status, input.paginasLidas, input.dataInicio, input.dataTermino, input.anoLeitura, current.id, owner]
    );
    return decorate(res.rows[0], todayStr());
  },

  'cerebro:toggleFavorito': async (req, args) => {
    const owner = await requireOwner(req);
    const res = await cerebroPool.query(
      `UPDATE cer_livros SET favorito = NOT favorito, updated_at = NOW()
        WHERE id = $1 AND owner_email = $2
        RETURNING ${LIVRO_COLS}`,
      [args?.id, owner]
    );
    if (!res.rows[0]) throw httpError('Livro não encontrado.', 404);
    return decorate(res.rows[0], todayStr());
  },

  'cerebro:createNota': async (req, args) => {
    const owner = await requireOwner(req);
    const v = normalizeNota(args || {});
    const res = await cerebroPool.query(
      `INSERT INTO cer_notas (owner_email, titulo, texto, para, tags, fixada, origem, ref_tipo, ref_id, ref_titulo)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) RETURNING ${NOTA_COLS}`,
      [owner, v.titulo, v.texto, v.para, v.tags, v.fixada, v.origem, v.refTipo, v.refId, v.refTitulo]
    );
    return toConvex(res.rows[0]);
  },

  'cerebro:updateNota': async (req, args) => {
    const owner = await requireOwner(req);
    const cur = await cerebroPool.query(`SELECT ${NOTA_COLS} FROM cer_notas WHERE id = $1 AND owner_email = $2`, [
      args?.id,
      owner,
    ]);
    if (!cur.rows[0]) throw httpError('Nota não encontrada.', 404);
    const v = normalizeNota(args, cur.rows[0]);
    const res = await cerebroPool.query(
      `UPDATE cer_notas SET titulo = $1, texto = $2, para = $3, tags = $4, fixada = $5, ref_tipo = $6, ref_id = $7,
         ref_titulo = $8, updated_at = NOW() WHERE id = $9 AND owner_email = $10 RETURNING ${NOTA_COLS}`,
      [v.titulo, v.texto, v.para, v.tags, v.fixada, v.refTipo, v.refId, v.refTitulo, args.id, owner]
    );
    return toConvex(res.rows[0]);
  },

  'cerebro:deleteNota': async (req, args) => {
    const owner = await requireOwner(req);
    const res = await cerebroPool.query('DELETE FROM cer_notas WHERE id = $1 AND owner_email = $2 RETURNING id', [
      args?.id,
      owner,
    ]);
    if (!res.rows[0]) throw httpError('Nota não encontrada.', 404);
    return { success: true };
  },

  'cerebro:deleteLivro': async (req, args) => {
    const owner = await requireOwner(req);
    const res = await cerebroPool.query(
      'DELETE FROM cer_livros WHERE id = $1 AND owner_email = $2 RETURNING id',
      [args?.id, owner]
    );
    if (!res.rows[0]) throw httpError('Livro não encontrado.', 404);
    return { success: true };
  },

  // ── E-mails gerenciados no Segundo Cérebro (Mutations) ──────────────────────

  'cerebro:saveEmail': async (req, args) => {
    const owner = await requireOwner(req);
    const endereco = String(args?.endereco || '').trim().toLowerCase();
    if (!endereco || !endereco.includes('@')) {
      throw httpError('Informe um endereço de e-mail válido.');
    }
    const nomeRotulo = args?.nomeRotulo ? String(args.nomeRotulo).trim() : null;
    const provedor = String(args?.provedor || 'Gmail').trim();
    const finalidade = String(args?.finalidade || 'Pessoal').trim();
    const status = ['ativo', 'secundario', 'arquivado'].includes(args?.status) ? args.status : 'ativo';
    const emailRecuperacao = args?.emailRecuperacao ? String(args.emailRecuperacao).trim() : null;
    const telefoneVinculado = args?.telefoneVinculado ? String(args.telefoneVinculado).trim() : null;
    const senha = args?.senha !== undefined ? (args.senha ? String(args.senha) : null) : null;
    const plataformas = args?.plataformas ? String(args.plataformas).trim() : null;
    const observacoes = args?.observacoes ? String(args.observacoes).trim() : null;
    const principal = args?.principal === true;

    const cols = `id, endereco, nome_rotulo AS "nomeRotulo", provedor, finalidade, status,
      email_recuperacao AS "emailRecuperacao", telefone_vinculado AS "telefoneVinculado",
      senha, plataformas,
      observacoes, principal, created_at AS "createdAt", updated_at AS "updatedAt"`;

    if (args?.id) {
      const res = await cerebroPool.query(
        `UPDATE cer_emails
            SET endereco = $1, nome_rotulo = $2, provedor = $3, finalidade = $4,
                status = $5, email_recuperacao = $6, telefone_vinculado = $7,
                senha = $8, plataformas = $9,
                observacoes = $10, principal = $11, updated_at = NOW()
          WHERE id = $12 AND owner_email = $13
          RETURNING ${cols}`,
        [endereco, nomeRotulo, provedor, finalidade, status, emailRecuperacao, telefoneVinculado, senha, plataformas, observacoes, principal, args.id, owner]
      );
      if (!res.rows[0]) throw httpError('E-mail não encontrado.', 404);
      return res.rows[0];
    }

    const res = await cerebroPool.query(
      `INSERT INTO cer_emails
         (owner_email, endereco, nome_rotulo, provedor, finalidade, status,
          email_recuperacao, telefone_vinculado, senha, plataformas, observacoes, principal)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)
       RETURNING ${cols}`,
      [owner, endereco, nomeRotulo, provedor, finalidade, status, emailRecuperacao, telefoneVinculado, senha, plataformas, observacoes, principal]
    );
    return res.rows[0];
  },

  'cerebro:deleteEmail': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args?.id) throw httpError('ID do e-mail não informado.');
    const res = await cerebroPool.query(
      'DELETE FROM cer_emails WHERE id = $1 AND owner_email = $2 RETURNING id',
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('E-mail não encontrado.', 404);
    return { success: true };
  },

  // ── Links importantes no Segundo Cérebro (Mutations) ────────────────────────

  'cerebro:saveLink': async (req, args) => {
    const owner = await requireOwner(req);
    const titulo = String(args?.titulo || '').trim();
    if (!titulo) throw httpError('Informe um título para o link.');
    let url = String(args?.url || '').trim();
    if (!url) throw httpError('Informe a URL do link.');
    if (!/^https?:\/\//i.test(url)) url = `https://${url}`;

    const categoria = String(args?.categoria || 'Geral').trim() || 'Geral';
    const descricao = args?.descricao ? String(args.descricao).trim() : null;
    const tags = Array.isArray(args?.tags)
      ? args.tags.map((t) => String(t).trim()).filter(Boolean)
      : [];
    const favorito = args?.favorito === true;

    const cols = `id, titulo, url, categoria, descricao, tags, favorito,
      created_at AS "createdAt", updated_at AS "updatedAt"`;

    if (args?.id) {
      const res = await cerebroPool.query(
        `UPDATE cer_links
            SET titulo = $1, url = $2, categoria = $3, descricao = $4,
                tags = $5, favorito = $6, updated_at = NOW()
          WHERE id = $7 AND owner_email = $8
          RETURNING ${cols}`,
        [titulo, url, categoria, descricao, tags, favorito, args.id, owner]
      );
      if (!res.rows[0]) throw httpError('Link não encontrado.', 404);
      return res.rows[0];
    }

    const res = await cerebroPool.query(
      `INSERT INTO cer_links (owner_email, titulo, url, categoria, descricao, tags, favorito)
       VALUES ($1, $2, $3, $4, $5, $6, $7)
       RETURNING ${cols}`,
      [owner, titulo, url, categoria, descricao, tags, favorito]
    );
    return res.rows[0];
  },

  'cerebro:toggleLinkFavorito': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args?.id) throw httpError('ID do link não informado.');
    const res = await cerebroPool.query(
      `UPDATE cer_links
          SET favorito = NOT favorito, updated_at = NOW()
        WHERE id = $1 AND owner_email = $2
        RETURNING id, titulo, url, categoria, descricao, tags, favorito,
                  created_at AS "createdAt", updated_at AS "updatedAt"`,
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Link não encontrado.', 404);
    return res.rows[0];
  },

  'cerebro:deleteLink': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args?.id) throw httpError('ID do link não informado.');
    const res = await cerebroPool.query(
      'DELETE FROM cer_links WHERE id = $1 AND owner_email = $2 RETURNING id',
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Link não encontrado.', 404);
    return { success: true };
  },
};
