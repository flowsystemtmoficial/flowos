// ============================================================
// cerebro_cursos_routes.js — Segundo Cérebro: Cursos 🎓
//   Criador, status, feito, aulas assistidas / total, progresso (%), valor, tópicos, última edição,
//   e as conexões com o Triforce: Habilidades Valiosas (aln_skills) e Tarefas (aln_tasks).
//   Tabela cer_cursos no banco do Segundo Cérebro; as conexões guardam os IDs do Triforce
//   (mesmo dono: e-mail do JWT em minúsculas) e são resolvidas na leitura.
// ============================================================
import { cerebroPool } from '../db_cerebro.js';
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { requireOwner, httpError, todayStr } from './alinhamento_routes.js';

const schemaReady = (async () => {
  try {
    await cerebroPool.query(`
      CREATE TABLE IF NOT EXISTS cer_cursos (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        titulo VARCHAR(255) NOT NULL,
        criador VARCHAR(255),
        plataforma VARCHAR(120),
        link TEXT,
        status VARCHAR(20) NOT NULL DEFAULT 'quero_fazer',
        feito BOOLEAN NOT NULL DEFAULT FALSE,
        aulas_assistidas INTEGER NOT NULL DEFAULT 0,
        total_aulas INTEGER,
        valor NUMERIC(12,2),
        skill_ids TEXT[] NOT NULL DEFAULT '{}',
        task_ids TEXT[] NOT NULL DEFAULT '{}',
        topicos TEXT[] NOT NULL DEFAULT '{}',
        notas TEXT,
        data_inicio DATE,
        data_conclusao DATE,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_cer_cursos_owner ON cer_cursos(owner_email, updated_at DESC);
      ALTER TABLE cer_cursos ADD COLUMN IF NOT EXISTS email_id UUID;
      ALTER TABLE cer_cursos ADD COLUMN IF NOT EXISTS email_endereco VARCHAR(255);
      ALTER TABLE cer_cursos ADD COLUMN IF NOT EXISTS comunidade_id UUID;
      CREATE INDEX IF NOT EXISTS idx_cer_cursos_comunidade ON cer_cursos(comunidade_id);
    `);
  } catch (err) {
    console.error('[Cerebro] Erro ao criar cer_cursos:', err.message);
  }
})();

export const COLS_CURSO_SQL = () => COLS;
export const STATUS_CURSO = ['quero_fazer', 'fazendo', 'pausado', 'concluido', 'abandonado'];
const COLS = `id, titulo, criador, plataforma, link, status, feito, aulas_assistidas, total_aulas, valor::float8 AS valor,
  email_id, email_endereco, comunidade_id,
  skill_ids, task_ids, topicos, notas, data_inicio::text AS data_inicio, data_conclusao::text AS data_conclusao,
  created_at, updated_at`;
const UUID = /^[0-9a-f-]{36}$/i;

const texto = (v, max = 255) => {
  if (v === undefined || v === null) return null;
  const s = String(v).trim();
  return s ? s.slice(0, max) : null;
};
const lista = (v, max = 80) => {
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

async function dono(req) {
  await schemaReady;
  return requireOwner(req);
}

// Progresso, feito e status do progresso.
function decorar(row) {
  const total = row.total_aulas || null;
  const assistidas = row.aulas_assistidas || 0;
  const feito = row.feito || row.status === 'concluido';
  const pct = feito ? 100 : total ? Math.min(100, Math.round((assistidas / total) * 100)) : 0;
  let statusProgresso = '⚪ Não iniciado';
  if (feito) statusProgresso = '✅ Concluído';
  else if (pct >= 75) statusProgresso = '🔥 Reta final';
  else if (pct > 0 || row.status === 'fazendo') statusProgresso = '📖 Em andamento';
  if (row.status === 'pausado') statusProgresso = '⏸️ Pausado';
  if (row.status === 'abandonado') statusProgresso = '🚫 Abandonado';
  return {
    ...toConvex(row),
    feito,
    progressoPct: pct,
    aulasRestantes: total ? Math.max(0, total - assistidas) : null,
    statusProgresso,
    ultimaEdicao: row.updated_at,
  };
}

// Resolve as conexões com o Triforce (habilidades e tarefas) e E-mails para uma lista de cursos.
export async function comConexoes(owner, rows) {
  const skillIds = [...new Set(rows.flatMap((r) => r.skill_ids || []).filter((x) => UUID.test(x)))];
  const taskIds = [...new Set(rows.flatMap((r) => r.task_ids || []).filter((x) => UUID.test(x)))];
  const comIds = [...new Set(rows.map((r) => r.comunidade_id).filter((x) => x && UUID.test(x)))];
  const comunidades = comIds.length
    ? await cerebroPool
        .query('SELECT id, nome, email_id FROM cer_comunidades WHERE owner_email = $1 AND id = ANY($2::uuid[])', [owner, comIds])
        .then((r) => r.rows)
        .catch(() => [])
    : [];
  const C = new Map(comunidades.map((c) => [c.id, c]));
  // E-mail efetivo: o do curso ou, na falta, o herdado da comunidade.
  const emailEfetivo = (r) => r.email_id || (r.comunidade_id ? C.get(r.comunidade_id)?.email_id : null) || null;
  const emailIds = [...new Set(rows.map(emailEfetivo).filter((x) => x && UUID.test(x)))];
  const [skills, tasks, emails] = await Promise.all([
    skillIds.length
      ? alinhamentoPool
          .query('SELECT id, nome, tipo, status FROM aln_skills WHERE owner_email = $1 AND id = ANY($2::uuid[])', [owner, skillIds])
          .then((r) => r.rows)
          .catch(() => [])
      : [],
    taskIds.length
      ? alinhamentoPool
          .query(
            `SELECT id, titulo, vital, feita_em::text AS feita_em, status FROM aln_tasks
              WHERE owner_email = $1 AND id = ANY($2::uuid[])`,
            [owner, taskIds]
          )
          .then((r) => r.rows)
          .catch(() => [])
      : [],
    emailIds.length
      ? cerebroPool
          .query(
            `SELECT id, endereco, nome_rotulo, senha, plataformas FROM cer_emails
              WHERE owner_email = $1 AND id = ANY($2::uuid[])`,
            [owner, emailIds]
          )
          .then((r) => r.rows)
          .catch(() => [])
      : [],
  ]);
  const S = new Map(skills.map((s) => [s.id, s]));
  const T = new Map(tasks.map((t) => [t.id, t]));
  const E = new Map(emails.map((e) => [e.id, e]));
  return rows.map((r) => {
    const tarefas = (r.task_ids || []).map((id) => T.get(id)).filter(Boolean);
    const em = emailEfetivo(r) ? E.get(emailEfetivo(r)) : null;
    const com = r.comunidade_id ? C.get(r.comunidade_id) : null;
    return {
      ...decorar(r),
      comunidade: com ? { _id: com.id, nome: com.nome } : null,
      emailHerdado: !r.email_id && !!em,
      emailConta: em
        ? {
            _id: em.id,
            endereco: em.endereco,
            nomeRotulo: em.nome_rotulo,
            senha: em.senha,
            plataformas: em.plataformas,
          }
        : null,
      habilidades: (r.skill_ids || []).map((id) => S.get(id)).filter(Boolean).map((s) => ({ _id: s.id, nome: s.nome, tipo: s.tipo, status: s.status })),
      tarefas: tarefas.map((t) => ({ _id: t.id, titulo: t.titulo, vital: t.vital, feita: !!t.feita_em, status: t.status })),
      tarefasAbertas: tarefas.filter((t) => !t.feita_em && t.status !== 'cancelado').length,
    };
  });
}

async function carregar(owner, id) {
  const r = (await cerebroPool.query(`SELECT ${COLS} FROM cer_cursos WHERE id = $1 AND owner_email = $2`, [id, owner])).rows[0];
  if (!r) throw httpError('Curso não encontrado.', 404);
  return r;
}

// Habilidades, tarefas e e-mails do dono para escolher nas conexões.
async function opcoes(owner) {
  const [skills, tasks, emails, comunidades] = await Promise.all([
    alinhamentoPool
      .query(`SELECT id, nome, tipo, status FROM aln_skills WHERE owner_email = $1 ORDER BY (status = 'ativa') DESC, nome`, [owner])
      .then((r) => r.rows)
      .catch(() => []),
    alinhamentoPool
      .query(
        `SELECT id, titulo, vital FROM aln_tasks WHERE owner_email = $1 AND NOT diaria AND feita_em IS NULL
            AND COALESCE(status, '') <> 'cancelado' ORDER BY vital DESC, created_at DESC LIMIT 80`,
        [owner]
      )
      .then((r) => r.rows)
      .catch(() => []),
    cerebroPool
      .query(
        `SELECT id, endereco, nome_rotulo, senha, plataformas FROM cer_emails
          WHERE owner_email = $1 ORDER BY principal DESC, updated_at DESC`,
        [owner]
      )
      .then((r) => r.rows)
      .catch(() => []),
    cerebroPool
      .query('SELECT id, nome, email_id FROM cer_comunidades WHERE owner_email = $1 ORDER BY nome', [owner])
      .then((r) => r.rows)
      .catch(() => []),
  ]);
  return {
    comunidades: comunidades.map((c) => ({ _id: c.id, nome: c.nome, emailId: c.email_id })),
    habilidades: skills.map((s) => ({ _id: s.id, nome: s.nome, tipo: s.tipo, status: s.status })),
    tarefas: tasks.map((t) => ({ _id: t.id, titulo: t.titulo, vital: t.vital })),
    emails: emails.map((e) => ({
      _id: e.id,
      endereco: e.endereco,
      nomeRotulo: e.nome_rotulo,
      senha: e.senha,
      plataformas: e.plataformas,
    })),
  };
}

export const cerebroCursosQueries = {
  'cerebro:listCursos': async (req) => {
    const owner = await dono(req);
    const rows = (await cerebroPool.query(`SELECT ${COLS} FROM cer_cursos WHERE owner_email = $1 ORDER BY updated_at DESC`, [owner])).rows;
    const cursos = await comConexoes(owner, rows);
    const ativos = cursos.filter((c) => c.status !== 'abandonado');
    return {
      cursos,
      resumo: {
        total: cursos.length,
        fazendo: cursos.filter((c) => c.status === 'fazendo').length,
        concluidos: cursos.filter((c) => c.feito).length,
        aulasAssistidas: cursos.reduce((a, c) => a + (c.aulasAssistidas || 0), 0),
        investido: Math.round(cursos.reduce((a, c) => a + (Number(c.valor) || 0), 0) * 100) / 100,
        progressoMedio: ativos.length ? Math.round(ativos.reduce((a, c) => a + c.progressoPct, 0) / ativos.length) : null,
      },
      topicos: [...new Set(cursos.flatMap((c) => c.topicos || []))].sort((a, b) => a.localeCompare(b, 'pt-BR')),
      criadores: [...new Set(cursos.map((c) => c.criador).filter(Boolean))].sort((a, b) => a.localeCompare(b, 'pt-BR')),
      opcoes: await opcoes(owner),
    };
  },

  'cerebro:getCurso': async (req, args) => {
    const owner = await dono(req);
    const [curso] = await comConexoes(owner, [await carregar(owner, args?.id)]);
    return { curso, opcoes: await opcoes(owner) };
  },
};

export const cerebroCursosMutations = {
  // { id?, titulo, criador?, plataforma?, link?, status?, feito?, aulasAssistidas?, totalAulas?, valor?,
  //   habilidades?: [skillId], tarefas?: [taskId], topicos?: [..], notas?, dataInicio? } — campos ausentes mantêm o valor.
  'cerebro:salvarCurso': async (req, args) => {
    const owner = await dono(req);
    const cur = args?.id ? await carregar(owner, args.id) : null;
    const pick = (k, col) => (args[k] !== undefined ? args[k] : cur?.[col]);
    const titulo = texto(pick('titulo', 'titulo'));
    if (!titulo) throw httpError('Dê um nome ao curso.');
    let status = pick('status', 'status') || 'quero_fazer';
    if (!STATUS_CURSO.includes(status)) throw httpError('Status inválido.');
    const total = pick('totalAulas', 'total_aulas');
    const totalAulas = total == null || total === '' ? null : Math.max(0, Math.min(10000, Math.round(Number(total))));
    let assistidas = Math.max(0, Math.round(Number(pick('aulasAssistidas', 'aulas_assistidas')) || 0));
    if (totalAulas != null) assistidas = Math.min(assistidas, totalAulas);
    let feito = !!pick('feito', 'feito');
    // Feito ↔ concluído: marcar um marca o outro; completar todas as aulas também conclui.
    if (args.feito === true || (totalAulas && assistidas >= totalAulas)) {
      feito = true;
      status = 'concluido';
      if (totalAulas) assistidas = totalAulas;
    } else if (status === 'concluido') {
      feito = true;
    } else if (args.feito === false || args.status !== undefined) {
      feito = false;
    }
    if (args.status === undefined && !feito && status === 'quero_fazer' && assistidas > 0) status = 'fazendo';
    const v = pick('valor', 'valor');
    const valor = v == null || v === '' ? null : Math.max(0, Number(String(v).replace(',', '.')) || 0);
    const link = texto(pick('link', 'link'), 1000);
    if (link && !/^https?:\/\/\S+$/i.test(link)) throw httpError('Link inválido (use http:// ou https://).');
    const emailIdRaw = args.emailId !== undefined ? args.emailId : cur?.email_id;
    const emailId = emailIdRaw && UUID.test(String(emailIdRaw)) ? String(emailIdRaw) : null;
    const emailEndereco = texto(pick('emailEndereco', 'email_endereco'), 255);
    const comRaw = args.comunidadeId !== undefined ? args.comunidadeId : cur?.comunidade_id;
    const comunidadeId = comRaw && UUID.test(String(comRaw)) ? String(comRaw) : null;
    if (comunidadeId) {
      const ok = await cerebroPool
        .query('SELECT 1 FROM cer_comunidades WHERE id = $1 AND owner_email = $2', [comunidadeId, owner])
        .then((r) => r.rowCount > 0)
        .catch(() => false);
      if (!ok) throw httpError('Comunidade não encontrada.', 404);
    }
    const skillIds = args.habilidades !== undefined ? lista(args.habilidades, 64).filter((x) => UUID.test(x)) : cur?.skill_ids || [];
    const taskIds = args.tarefas !== undefined ? lista(args.tarefas, 64).filter((x) => UUID.test(x)) : cur?.task_ids || [];
    const hoje = todayStr();
    const dataInicio = pick('dataInicio', 'data_inicio') || (assistidas > 0 || status === 'fazendo' ? cur?.data_inicio || hoje : null);
    const dataConclusao = feito ? cur?.data_conclusao || hoje : null;
    const vals = [
      titulo,
      texto(pick('criador', 'criador')),
      texto(pick('plataforma', 'plataforma'), 120),
      link,
      status,
      feito,
      assistidas,
      totalAulas,
      valor,
      emailId,
      emailEndereco,
      comunidadeId,
      skillIds,
      taskIds,
      args.topicos !== undefined ? lista(args.topicos) : cur?.topicos || [],
      texto(pick('notas', 'notas'), 20000),
      dataInicio,
      dataConclusao,
    ];
    let row;
    if (cur) {
      row = (
        await cerebroPool.query(
          `UPDATE cer_cursos SET titulo = $1, criador = $2, plataforma = $3, link = $4, status = $5, feito = $6,
             aulas_assistidas = $7, total_aulas = $8, valor = $9, email_id = $10, email_endereco = $11,
             comunidade_id = $12, skill_ids = $13, task_ids = $14, topicos = $15, notas = $16,
             data_inicio = $17, data_conclusao = $18, updated_at = NOW()
           WHERE id = $19 AND owner_email = $20 RETURNING ${COLS}`,
          [...vals, cur.id, owner]
        )
      ).rows[0];
    } else {
      row = (
        await cerebroPool.query(
          `INSERT INTO cer_cursos (titulo, criador, plataforma, link, status, feito, aulas_assistidas, total_aulas, valor,
             email_id, email_endereco, comunidade_id, skill_ids, task_ids, topicos, notas, data_inicio, data_conclusao, owner_email)
           VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19) RETURNING ${COLS}`,
          [...vals, owner]
        )
      ).rows[0];
    }
    const [curso] = await comConexoes(owner, [row]);
    return curso;
  },

  // Atalho: +1 / −1 aula assistida (ou um valor exato em `aulasAssistidas`).
  'cerebro:registrarAula': async (req, args) => {
    const owner = await dono(req);
    const cur = await carregar(owner, args?.id);
    const alvo = args.aulasAssistidas != null ? Number(args.aulasAssistidas) : (cur.aulas_assistidas || 0) + (Number(args.delta) || 1);
    return cerebroCursosMutations['cerebro:salvarCurso'](req, {
      id: cur.id,
      aulasAssistidas: Math.max(0, alvo),
      ...(cur.status === 'quero_fazer' && alvo > 0 ? { status: 'fazendo' } : {}),
    });
  },

  'cerebro:excluirCurso': async (req, args) => {
    const owner = await dono(req);
    await cerebroPool.query('DELETE FROM cer_cursos WHERE id = $1 AND owner_email = $2', [args?.id, owner]);
    return { success: true };
  },

  // Cria uma tarefa no Triforce já conectada ao curso: { id, titulo, vital? }.
  'cerebro:criarTarefaCurso': async (req, args) => {
    const owner = await dono(req);
    const cur = await carregar(owner, args?.id);
    const titulo = texto(args.titulo);
    if (!titulo) throw httpError('Dê um nome à tarefa.');
    const t = (
      await alinhamentoPool.query(
        `INSERT INTO aln_tasks (owner_email, titulo, vital, diaria, status, tipo_tarefa, nota_rapida)
         VALUES ($1, $2, $3, FALSE, 'a_fazer', 'estudo', $4) RETURNING id`,
        [owner, titulo, !!args.vital, `Curso: ${cur.titulo}`]
      )
    ).rows[0];
    await cerebroPool.query(
      `UPDATE cer_cursos SET task_ids = array_append(task_ids, $1), updated_at = NOW() WHERE id = $2 AND owner_email = $3`,
      [t.id, cur.id, owner]
    );
    return { taskId: t.id };
  },
};
