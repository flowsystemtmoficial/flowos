// ============================================================
// alinhamento_tarefa_routes.js — Alinhamento APP: Tarefas Vitais
// Lista completa das tarefas únicas (não hábitos) com as conexões resolvidas
// (projeto, hábito, avatar/ID, livro/curso, reunião/sprint, canal, cliente, tema,
// consultoria) e os cadastros de apoio com métricas agregadas (KPIs por canal).
// O CRUD da tarefa em si é o genérico de registros (tipo 'tarefa').
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { todayStr, httpError, requireOwner } from './alinhamento_routes.js';
import { loadRegistros, tarefaOut, porChave, KPI_CHAVES, performanceKpis } from './alinhamento_identidade_routes.js';

const TIPOS_CADASTRO = ['canal', 'cliente', 'tema', 'consultoria'];
const PLATAFORMAS = ['youtube', 'instagram', 'tiktok', 'linkedin', 'outro'];
const CADASTRO_COLS = 'id, tipo, nome, icone, plataforma, descricao, link, ativo, created_at';

const addDias = (str, n) => {
  const d = new Date(`${str}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() + n);
  return d.toISOString().slice(0, 10);
};

function somaKpis(tarefas) {
  const soma = {};
  let conteudos = 0;
  for (const t of tarefas) {
    if (!t.kpis) continue;
    conteudos += 1;
    for (const k of KPI_CHAVES) if (t.kpis[k] != null) soma[k] = (soma[k] || 0) + Number(t.kpis[k]);
  }
  // CTR e retenção são taxas: média, não soma.
  for (const k of ['ctr', 'retencao']) if (soma[k] != null && conteudos) soma[k] = Math.round((soma[k] / conteudos) * 10) / 10;
  return { soma, conteudos };
}

async function opcoesTarefa(owner) {
  const q = (sql) => alinhamentoPool.query(sql, [owner]).then((r) => r.rows);
  const [projetos, cadastros, materiais, reunioes, identidades, visoes, pilares] = await Promise.all([
    q('SELECT id, titulo, icone, tipo, status FROM aln_projects WHERE owner_email = $1 ORDER BY created_at DESC'),
    q(`SELECT ${CADASTRO_COLS} FROM aln_cadastros WHERE owner_email = $1 ORDER BY nome ASC`),
    q(`SELECT i.id, i.titulo, i.tipo, i.status, s.nome AS habilidade
         FROM aln_skill_items i JOIN aln_skills s ON s.id = i.skill_id
        WHERE i.owner_email = $1 AND i.tipo IN ('livro', 'curso') ORDER BY i.titulo ASC`),
    q(`SELECT i.id, i.titulo, i.tipo, i.data::text AS data, p.id AS project_id, p.titulo AS projeto
         FROM aln_project_items i JOIN aln_projects p ON p.id = i.project_id
        WHERE i.owner_email = $1 AND i.tipo IN ('reuniao', 'sprint', 'batalha') ORDER BY i.data DESC NULLS LAST`),
    q('SELECT id, titulo, icone FROM aln_identities WHERE owner_email = $1 ORDER BY created_at ASC'),
    q('SELECT id, titulo, icone, tipo FROM aln_visions WHERE owner_email = $1 ORDER BY created_at ASC'),
    q('SELECT id, titulo, icone FROM aln_pillars WHERE owner_email = $1 ORDER BY ordem ASC, created_at ASC'),
  ]);
  return {
    projetos,
    cadastros,
    materiais,
    reunioes: reunioes.filter((r) => r.tipo !== 'batalha'),
    batalhas: reunioes.filter((r) => r.tipo === 'batalha'),
    identidades,
    visoes,
    pilares,
  };
}

export const alinhamentoTarefaQueries = {
  // Todas as tarefas únicas + hábitos (para conectar) + opções dos seletores + resumo.
  'alinhamento:listTarefas': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const [registros, op] = await Promise.all([loadRegistros(owner), opcoesTarefa(owner)]);
    const ck = porChave(registros.checkin, 'task_id');
    const mapa = (rows) => new Map(rows.map((r) => [r.id, r]));
    const projetos = mapa(op.projetos);
    const cadastros = mapa(op.cadastros);
    const materiais = mapa(op.materiais);
    const reunioes = mapa(op.reunioes);
    const batalhas = mapa(op.batalhas);
    const identidades = mapa(op.identidades);
    const visoes = mapa(op.visoes);
    const habitosRows = registros.tarefa.filter((t) => t.diaria);
    const habitos = mapa(habitosRows);
    const nome = (m, id, campo = 'titulo') => (id && m.get(id) ? m.get(id)[campo] : null);

    const tarefas = registros.tarefa
      .filter((t) => !t.diaria)
      .map((t) => {
        const p = projetos.get(t.project_id);
        const canal = cadastros.get(t.canal_id);
        return {
          ...tarefaOut(req, t, ck, today),
          projetoTitulo: p?.titulo || null,
          projetoIcone: p?.icone || null,
          projetoTipo: p?.tipo || null,
          habitoTitulo: nome(habitos, t.habit_id),
          identidadeTitulo: nome(identidades, t.identity_id),
          identidadeIcone: nome(identidades, t.identity_id, 'icone'),
          visaoTitulo: nome(visoes, t.vision_id),
          materialTitulo: nome(materiais, t.material_id),
          materialTipo: nome(materiais, t.material_id, 'tipo'),
          reuniaoTitulo: nome(reunioes, t.reuniao_id),
          reuniaoTipo: nome(reunioes, t.reuniao_id, 'tipo'),
          batalhaTitulo: nome(batalhas, t.batalha_id),
          canalNome: canal?.nome || null,
          canalPlataforma: canal?.plataforma || null,
          clienteNome: nome(cadastros, t.cliente_id, 'nome'),
          temaNome: nome(cadastros, t.tema_id, 'nome'),
          consultoriaNome: nome(cadastros, t.consultoria_id, 'nome'),
        };
      });

    const abertas = tarefas.filter((t) => !t.feitaEm && t.statusEfetivo !== 'cancelado');
    const desde = addDias(today, -6);
    const feitasSemana = tarefas.filter((t) => t.feitaEm && t.feitaEm >= desde && t.feitaEm <= today);
    const vitaisFeitas = tarefas.filter((t) => t.vital && t.feitaEm);
    return {
      hoje: today,
      tarefas,
      habitos: habitosRows.map((h) => ({ _id: h.id, titulo: h.titulo })),
      opcoes: {
        projetos: op.projetos.map(toConvex),
        cadastros: op.cadastros.map(toConvex),
        materiais: op.materiais.map(toConvex),
        reunioes: op.reunioes.map(toConvex),
        batalhas: op.batalhas.map(toConvex),
        identidades: op.identidades.map(toConvex),
        visoes: op.visoes.map(toConvex),
        pilares: op.pilares.map(toConvex),
      },
      resumo: {
        abertas: abertas.length,
        atrasadas: abertas.filter((t) => t.atrasada).length,
        paraHoje: abertas.filter((t) => t.prazo && t.prazo <= today).length,
        vital3: abertas.filter((t) => t.top3).length,
        feitasSemana: feitasSemana.length,
        minutosSemana: feitasSemana.reduce((a, t) => a + (t.tempoGastoMin || 0), 0),
        xpTarefasVitais: vitaisFeitas.reduce((a, t) => a + t.xpGanho, 0),
        xpSemana: feitasSemana.reduce((a, t) => a + t.xpGanho, 0),
      },
    };
  },

  // Canais, clientes, temas e consultorias com indicadores das tarefas ligadas.
  'alinhamento:listCadastros': async (req, args) => {
    const owner = await requireOwner(req);
    const [cadRes, registros] = await Promise.all([
      alinhamentoPool.query(`SELECT ${CADASTRO_COLS} FROM aln_cadastros WHERE owner_email = $1 ORDER BY nome ASC`, [owner]),
      loadRegistros(owner),
    ]);
    const unicas = registros.tarefa.filter((t) => !t.diaria);
    const col = { canal: 'canal_id', cliente: 'cliente_id', tema: 'tema_id', consultoria: 'consultoria_id' };
    return {
      cadastros: cadRes.rows.map((c) => {
        const ligadas = unicas.filter((t) => t[col[c.tipo]] === c.id);
        const { soma, conteudos } = somaKpis(ligadas);
        return {
          ...toConvex(c),
          stats: {
            tarefas: ligadas.length,
            feitas: ligadas.filter((t) => t.feita_em).length,
            abertas: ligadas.filter((t) => !t.feita_em && t.status !== 'cancelado').length,
            minutos: ligadas.reduce((a, t) => a + (t.minutos || 0), 0),
            conteudos: ligadas.filter((t) => t.tipo_conteudo).length,
            publicados: ligadas.filter((t) => t.status_conteudo === 'publicado').length,
            comKpis: conteudos,
            kpis: soma,
            performance: performanceKpis(soma),
          },
        };
      }),
    };
  },
};

function normalizeCadastro(args, current = null) {
  const pick = (k) => (args[k] !== undefined ? args[k] : current?.[k]);
  const tipo = current?.tipo || args.tipo;
  if (!TIPOS_CADASTRO.includes(tipo)) throw httpError('Tipo de cadastro inválido.');
  const nome = String(pick('nome') || '').trim();
  if (!nome) throw httpError('Dê um nome.');
  const plataforma = tipo === 'canal' ? pick('plataforma') || 'outro' : null;
  if (plataforma && !PLATAFORMAS.includes(plataforma)) throw httpError('Plataforma inválida.');
  const link = String(pick('link') ?? '').trim() || null;
  if (link && !/^https?:\/\/\S+$/i.test(link)) throw httpError('Link inválido (use http:// ou https://).');
  return {
    tipo,
    nome: nome.slice(0, 255),
    icone: String(pick('icone') || '').trim().slice(0, 16) || null,
    plataforma,
    descricao: String(pick('descricao') ?? '').trim() || null,
    link,
    ativo: pick('ativo') !== false,
  };
}

export const alinhamentoTarefaMutations = {
  'alinhamento:createCadastro': async (req, args) => {
    const owner = await requireOwner(req);
    const v = normalizeCadastro(args);
    const res = await alinhamentoPool.query(
      `INSERT INTO aln_cadastros (owner_email, tipo, nome, icone, plataforma, descricao, link, ativo)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING id`,
      [owner, v.tipo, v.nome, v.icone, v.plataforma, v.descricao, v.link, v.ativo]
    );
    return { _id: res.rows[0].id };
  },

  'alinhamento:updateCadastro': async (req, args) => {
    const owner = await requireOwner(req);
    const cur = await alinhamentoPool.query(`SELECT ${CADASTRO_COLS} FROM aln_cadastros WHERE id = $1 AND owner_email = $2`, [
      args.id,
      owner,
    ]);
    if (!cur.rows[0]) throw httpError('Cadastro não encontrado.', 404);
    const v = normalizeCadastro(args, cur.rows[0]);
    await alinhamentoPool.query(
      `UPDATE aln_cadastros SET nome = $1, icone = $2, plataforma = $3, descricao = $4, link = $5, ativo = $6 WHERE id = $7`,
      [v.nome, v.icone, v.plataforma, v.descricao, v.link, v.ativo, args.id]
    );
    return { _id: args.id };
  },

  'alinhamento:removeCadastro': async (req, args) => {
    const owner = await requireOwner(req);
    const res = await alinhamentoPool.query('DELETE FROM aln_cadastros WHERE id = $1 AND owner_email = $2 RETURNING id', [
      args.id,
      owner,
    ]);
    if (!res.rows[0]) throw httpError('Cadastro não encontrado.', 404);
    return { success: true };
  },
};
