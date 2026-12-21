// ============================================================
// cerebro_comunidades_routes.js — Segundo Cérebro: Comunidades 👥
//   Uma comunidade agrupa vários cursos (cer_cursos.comunidade_id) e pode ter um e-mail de acesso
//   (cer_emails). Os cursos da comunidade herdam esse e-mail, a não ser que tenham o próprio.
// ============================================================
import { cerebroPool } from '../db_cerebro.js';
import { requireOwner, httpError } from './alinhamento_routes.js';
import { toConvex } from './convex_emu_core.js';
import { comConexoes, COLS_CURSO_SQL } from './cerebro_cursos_routes.js';

export const STATUS_COMUNIDADE = ['ativa', 'pausada', 'encerrada'];
const UUID = /^[0-9a-f-]{36}$/i;
const COLS = `id, nome, plataforma, link, descricao, status, valor::float8 AS valor, email_id, email_endereco, notas,
  created_at, updated_at`;

const schemaReady = (async () => {
  try {
    await cerebroPool.query(`
      CREATE TABLE IF NOT EXISTS cer_comunidades (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        nome VARCHAR(255) NOT NULL,
        plataforma VARCHAR(120),
        link TEXT,
        descricao TEXT,
        status VARCHAR(20) NOT NULL DEFAULT 'ativa',
        valor NUMERIC(12,2),
        email_id UUID,
        email_endereco VARCHAR(255),
        notas TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_cer_comunidades_owner ON cer_comunidades(owner_email, updated_at DESC);
    `);
  } catch (err) {
    console.error('[Cerebro] Erro ao criar cer_comunidades:', err.message);
  }
})();

const texto = (v, max = 255) => {
  if (v === undefined || v === null) return null;
  const s = String(v).trim();
  return s ? s.slice(0, max) : null;
};

async function dono(req) {
  await schemaReady;
  return requireOwner(req);
}

async function carregar(owner, id) {
  if (!id || !UUID.test(String(id))) throw httpError('Comunidade não encontrada.', 404);
  const r = (await cerebroPool.query(`SELECT ${COLS} FROM cer_comunidades WHERE id = $1 AND owner_email = $2`, [id, owner])).rows[0];
  if (!r) throw httpError('Comunidade não encontrada.', 404);
  return r;
}

async function emailsDoDono(owner) {
  const rows = await cerebroPool
    .query(
      `SELECT id, endereco, nome_rotulo, senha, plataformas FROM cer_emails
        WHERE owner_email = $1 ORDER BY principal DESC, updated_at DESC`,
      [owner]
    )
    .then((r) => r.rows)
    .catch(() => []);
  return rows.map((e) => ({
    _id: e.id,
    endereco: e.endereco,
    nomeRotulo: e.nome_rotulo,
    senha: e.senha,
    plataformas: e.plataformas,
  }));
}

// Resumo dos cursos de uma comunidade.
function resumoCursos(cursos) {
  const ativos = cursos.filter((c) => c.status !== 'abandonado');
  return {
    totalCursos: cursos.length,
    cursosConcluidos: cursos.filter((c) => c.feito).length,
    progressoMedio: ativos.length ? Math.round(ativos.reduce((a, c) => a + c.progressoPct, 0) / ativos.length) : null,
  };
}

function montar(row, cursos, emails) {
  const em = row.email_id ? emails.find((e) => e._id === row.email_id) : null;
  return {
    ...toConvex(row),
    emailConta: em || null,
    ...resumoCursos(cursos),
  };
}

async function cursosDe(owner, comunidadeIds) {
  if (!comunidadeIds.length) return [];
  const rows = (
    await cerebroPool.query(
      `SELECT ${COLS_CURSO_SQL()} FROM cer_cursos WHERE owner_email = $1 AND comunidade_id = ANY($2::uuid[])
        ORDER BY created_at ASC`,
      [owner, comunidadeIds]
    )
  ).rows;
  return comConexoes(owner, rows);
}

export const cerebroComunidadesQueries = {
  'cerebro:listComunidades': async (req) => {
    const owner = await dono(req);
    const rows = (await cerebroPool.query(`SELECT ${COLS} FROM cer_comunidades WHERE owner_email = $1 ORDER BY updated_at DESC`, [owner])).rows;
    const [cursos, emails] = await Promise.all([cursosDe(owner, rows.map((r) => r.id)), emailsDoDono(owner)]);
    const comunidades = rows.map((r) =>
      montar(
        r,
        cursos.filter((c) => c.comunidade?._id === r.id),
        emails
      )
    );
    return {
      comunidades,
      resumo: {
        total: comunidades.length,
        ativas: comunidades.filter((c) => c.status === 'ativa').length,
        cursos: comunidades.reduce((a, c) => a + c.totalCursos, 0),
        investido: Math.round(comunidades.reduce((a, c) => a + (Number(c.valor) || 0), 0) * 100) / 100,
      },
      emails,
    };
  },

  'cerebro:getComunidade': async (req, args) => {
    const owner = await dono(req);
    const row = await carregar(owner, args?.id);
    const [cursos, emails] = await Promise.all([cursosDe(owner, [row.id]), emailsDoDono(owner)]);
    return { comunidade: montar(row, cursos, emails), cursos, emails };
  },
};

export const cerebroComunidadesMutations = {
  // { id?, nome, plataforma?, link?, descricao?, status?, valor?, emailId?, notas? } — campos ausentes mantêm o valor.
  'cerebro:salvarComunidade': async (req, args) => {
    const owner = await dono(req);
    const cur = args?.id ? await carregar(owner, args.id) : null;
    const pick = (k, col) => (args[k] !== undefined ? args[k] : cur?.[col]);
    const nome = texto(pick('nome', 'nome'));
    if (!nome) throw httpError('Dê um nome à comunidade.');
    const status = pick('status', 'status') || 'ativa';
    if (!STATUS_COMUNIDADE.includes(status)) throw httpError('Status inválido.');
    const link = texto(pick('link', 'link'), 1000);
    if (link && !/^https?:\/\/\S+$/i.test(link)) throw httpError('Link inválido (use http:// ou https://).');
    const v = pick('valor', 'valor');
    const valor = v == null || v === '' ? null : Math.max(0, Number(String(v).replace(',', '.')) || 0);
    const emailRaw = args.emailId !== undefined ? args.emailId : cur?.email_id;
    const emailId = emailRaw && UUID.test(String(emailRaw)) ? String(emailRaw) : null;
    let emailEndereco = null;
    if (emailId) {
      const e = (await cerebroPool.query('SELECT endereco FROM cer_emails WHERE id = $1 AND owner_email = $2', [emailId, owner])).rows[0];
      if (!e) throw httpError('E-mail não encontrado.', 404);
      emailEndereco = e.endereco;
    }
    const vals = [nome, texto(pick('plataforma', 'plataforma'), 120), link, texto(pick('descricao', 'descricao'), 5000), status, valor, emailId, emailEndereco, texto(pick('notas', 'notas'), 20000)];
    let row;
    if (cur) {
      row = (
        await cerebroPool.query(
          `UPDATE cer_comunidades SET nome = $1, plataforma = $2, link = $3, descricao = $4, status = $5, valor = $6,
             email_id = $7, email_endereco = $8, notas = $9, updated_at = NOW()
           WHERE id = $10 AND owner_email = $11 RETURNING ${COLS}`,
          [...vals, cur.id, owner]
        )
      ).rows[0];
    } else {
      row = (
        await cerebroPool.query(
          `INSERT INTO cer_comunidades (nome, plataforma, link, descricao, status, valor, email_id, email_endereco, notas, owner_email)
           VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) RETURNING ${COLS}`,
          [...vals, owner]
        )
      ).rows[0];
    }
    const [cursos, emails] = await Promise.all([cursosDe(owner, [row.id]), emailsDoDono(owner)]);
    return montar(row, cursos, emails);
  },

  // Os cursos não são apagados: voltam a ser avulsos.
  'cerebro:excluirComunidade': async (req, args) => {
    const owner = await dono(req);
    const row = await carregar(owner, args?.id);
    await cerebroPool.query('UPDATE cer_cursos SET comunidade_id = NULL, updated_at = NOW() WHERE comunidade_id = $1 AND owner_email = $2', [row.id, owner]);
    await cerebroPool.query('DELETE FROM cer_comunidades WHERE id = $1 AND owner_email = $2', [row.id, owner]);
    return { success: true };
  },
};
