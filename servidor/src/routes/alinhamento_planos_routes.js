// ============================================================
// alinhamento_planos_routes.js — Triforce: Horizonte 2 · Planos de Ação ✅
//   "Qual(is) pilar(es) da sua vida você vai focar AGORA?"
//   Um plano de ação PRECISA ter: backlog organizado 🗓, deadline (noção de tempo/esforço/dinheiro 🚨),
//   meta ligada a um grande sonho e a um pilar 🎯 e avaliação semanal quantitativa + qualitativa 📈.
//   Diário de Performance (palavras, não só números — avalie o processo, nunca durante a performance)
//   e Gráfico de Mensuração de Performance (controle interno · controle externo · não controlo).
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { todayStr, httpError, requireOwner, optionalDate } from './alinhamento_routes.js';
import { addDaysStr } from './alinhamento_identidade_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const texto = (v) => String(v ?? '').trim() || null;
const ATIVO = `p.status NOT IN ('concluido', 'cancelado', 'pausado')`;
export const QUADRANTES = ['interno', 'externo', 'nao_controlo'];
const ESTADOS = ['trabalhar', 'domino'];
const diasEntre = (a, b) => Math.round((Date.parse(b) - Date.parse(a)) / 86400000);

// Exemplos do Gráfico de Mensuração de Performance (o usuário edita à vontade).
const FATORES_PADRAO = [
  ['interno', 'Mindset e atitude correta'],
  ['interno', 'Energia mental e física'],
  ['interno', 'Qualidade da execução'],
  ['interno', 'Gerenciamento de tempo'],
  ['interno', 'Traços de caráter e padrões inquestionáveis'],
  ['interno', 'Ciclo de amizades'],
  ['interno', 'Compromisso'],
  ['interno', 'Confiança'],
  ['interno', 'Jogar no presente'],
  ['externo', 'Nível de contribuição com a humanidade'],
  ['externo', 'Educação'],
  ['externo', 'Nível de empatia'],
  ['externo', 'Ambiente de trabalho e estudo'],
  ['externo', 'Notificações do celular'],
  ['nao_controlo', 'Resultados'],
  ['nao_controlo', 'Imprevistos'],
  ['nao_controlo', 'Ruídos ou barulho de vizinhos'],
  ['nao_controlo', 'Educação e respeito dos outros perante mim e ao meu trabalho'],
];

async function listarFatores(owner) {
  const st = (await q('SELECT fatores_seed FROM aln_user_settings WHERE owner_email = $1', [owner]))[0];
  if (!st?.fatores_seed) {
    const existe = await q('SELECT 1 FROM aln_fatores_performance WHERE owner_email = $1 LIMIT 1', [owner]);
    if (!existe.length) {
      for (const [i, [quad, nome]] of FATORES_PADRAO.entries()) {
        await q('INSERT INTO aln_fatores_performance (owner_email, nome, quadrante, estado, ordem) VALUES ($1,$2,$3,$4,$5)', [
          owner,
          nome,
          quad,
          quad === 'nao_controlo' ? null : 'trabalhar',
          i,
        ]);
      }
    }
    await q(
      `INSERT INTO aln_user_settings (owner_email, fatores_seed) VALUES ($1, TRUE)
       ON CONFLICT (owner_email) DO UPDATE SET fatores_seed = TRUE`,
      [owner]
    );
  }
  return q(
    `SELECT id, nome, quadrante, estado, ordem FROM aln_fatores_performance WHERE owner_email = $1
      ORDER BY array_position(ARRAY['interno','externo','nao_controlo']::varchar[], quadrante), ordem, created_at`,
    [owner]
  );
}

// Minutos de execução registrados num dia (tarefas concluídas + check-ins de hábitos), por projeto/tarefa.
async function minutosDoDia(owner, dia, { projectId = null, taskId = null } = {}) {
  const filtro = taskId ? 't.id = $3' : projectId ? 't.project_id = $3' : 'TRUE';
  const params = taskId || projectId ? [owner, dia, taskId || projectId] : [owner, dia];
  const r = await q(
    `SELECT COALESCE((SELECT SUM(t.minutos) FROM aln_tasks t WHERE t.owner_email = $1 AND NOT t.diaria AND t.feita_em = $2::date AND ${filtro}), 0)
          + COALESCE((SELECT SUM(c.minutos) FROM aln_task_checkins c JOIN aln_tasks t ON t.id = c.task_id
                       WHERE c.owner_email = $1 AND c.dia = $2::date AND ${filtro}), 0) AS minutos`,
    params
  );
  return Number(r[0]?.minutos) || 0;
}

const DIARIO_COLS = `d.id, d.dia::text AS dia, d.project_id, d.task_id, d.titulo, d.horas::float8 AS horas, d.olhos,
  d.visao_entusiasmo, d.real_motivo, d.obstaculos, d.palavras, d.nota, d.created_at,
  p.titulo AS projeto, p.icone AS projeto_icone, t.titulo AS tarefa`;

async function listarDiario(owner, { projectId = null, desde = null, limite = 60 } = {}) {
  const conds = ['d.owner_email = $1'];
  const params = [owner];
  if (projectId) {
    params.push(projectId);
    conds.push(`d.project_id = $${params.length}`);
  }
  if (desde) {
    params.push(desde);
    conds.push(`d.dia >= $${params.length}::date`);
  }
  const rows = await q(
    `SELECT ${DIARIO_COLS} FROM aln_diario_performance d
       LEFT JOIN aln_projects p ON p.id = d.project_id LEFT JOIN aln_tasks t ON t.id = d.task_id
      WHERE ${conds.join(' AND ')} ORDER BY d.dia DESC, d.created_at DESC LIMIT ${Math.min(200, limite)}`,
    params
  );
  return rows.map((r) => ({ ...toConvex(r), palavras: r.palavras || {} }));
}

export const alinhamentoPlanosQueries = {
  // Foco AGORA: pilares com planos de ação em andamento.
  'alinhamento:focoAgora': async (req) => {
    const owner = await requireOwner(req);
    const rows = await q(
      `SELECT p.id, p.titulo, p.icone, p.status, p.foco, p.por_que_agora, COALESCE(p.pillar_id, v.pillar_id) AS pillar_id,
              pl.titulo AS pilar, pl.icone AS pilar_icone
         FROM aln_projects p
         LEFT JOIN aln_visions v ON v.id = p.vision_id
         LEFT JOIN aln_pillars pl ON pl.id = COALESCE(p.pillar_id, v.pillar_id)
        WHERE p.owner_email = $1 AND ${ATIVO}
        ORDER BY p.foco DESC, p.created_at`,
      [owner]
    );
    const porPilar = new Map();
    for (const r of rows.filter((x) => x.pillar_id)) {
      if (!porPilar.has(r.pillar_id)) porPilar.set(r.pillar_id, { _id: r.pillar_id, titulo: r.pilar, icone: r.pilar_icone, planos: [] });
      porPilar.get(r.pillar_id).planos.push({ _id: r.id, titulo: r.titulo, icone: r.icone, foco: r.foco, porQueAgora: r.por_que_agora });
    }
    const semPilar = rows.filter((r) => !r.pillar_id).map((r) => ({ _id: r.id, titulo: r.titulo, icone: r.icone }));
    const alertas = [];
    if (semPilar.length) alertas.push(`🏛️ ${semPilar.length} plano(s) sem pilar: por que você vai executá-lo AGORA?`);
    if (porPilar.size > 3) alertas.push(`🎯 ${porPilar.size} pilares em execução ao mesmo tempo — foco é escolha. Qual(is) pilar(es) AGORA?`);
    const semPorque = rows.filter((r) => !r.por_que_agora).length;
    if (semPorque) alertas.push(`❓ ${semPorque} plano(s) sem "por que agora?".`);
    return { pilares: [...porPilar.values()], semPilar, alertas };
  },

  // Checklist do plano de ação (4 requisitos) + noção de esforço do deadline.
  'alinhamento:checklistPlano': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const p = (
      await q(
        `SELECT p.id, p.prazo::text AS prazo, p.inicio::text AS inicio, p.conclusao::text AS conclusao, p.vision_id, p.pillar_id,
                p.por_que_agora, p.horas_estimadas::float8 AS horas_estimadas, p.orcamento::float8 AS orcamento,
                p.investido::float8 AS investido, v.pillar_id AS pilar_sonho
           FROM aln_projects p LEFT JOIN aln_visions v ON v.id = p.vision_id WHERE p.id = $1 AND p.owner_email = $2`,
        [args.projectId, owner]
      )
    )[0];
    if (!p) throw httpError('Projeto não encontrado.', 404);
    const desde7 = addDaysStr(today, -6);
    const [tarefas, metas, diario, reunioes, minutos] = await Promise.all([
      q(`SELECT COUNT(*) FILTER (WHERE feita_em IS NULL AND COALESCE(status,'') <> 'cancelado')::int AS abertas,
                COUNT(*)::int AS total FROM aln_tasks WHERE owner_email = $1 AND project_id = $2 AND NOT diaria`, [owner, p.id]),
      q('SELECT id, vision_id, pillar_id FROM aln_goals WHERE owner_email = $1 AND project_id = $2', [owner, p.id]),
      q('SELECT COUNT(*)::int AS n FROM aln_diario_performance WHERE owner_email = $1 AND project_id = $2 AND dia >= $3::date', [
        owner,
        p.id,
        desde7,
      ]),
      q(
        `SELECT COUNT(*)::int AS n FROM aln_project_items WHERE project_id = $1 AND tipo IN ('reuniao','sprint') AND data >= $2::date`,
        [p.id, desde7]
      ),
      q(
        `SELECT COALESCE((SELECT SUM(minutos) FROM aln_tasks WHERE owner_email = $1 AND project_id = $2 AND NOT diaria AND feita_em IS NOT NULL), 0)
              + COALESCE((SELECT SUM(c.minutos) FROM aln_task_checkins c JOIN aln_tasks t ON t.id = c.task_id
                           WHERE t.owner_email = $1 AND t.project_id = $2), 0) AS m`,
        [owner, p.id]
      ),
    ]);
    const temSonho = !!p.vision_id || metas.some((m) => m.vision_id);
    const temPilar = !!(p.pillar_id || p.pilar_sonho || metas.some((m) => m.pillar_id));
    const itens = [
      { chave: 'backlog', label: '🗓 Registro de tarefas organizado (backlog)', ok: tarefas[0].total > 0, dica: 'Adicione as tarefas/batalhas vitais do plano.' },
      { chave: 'deadline', label: '🚨 Deadline (noção de tempo, esforço e dinheiro)', ok: !!p.prazo, dica: 'Defina um prazo aproximado — não é cobrança.' },
      { chave: 'meta', label: '🎯 Meta específica', ok: metas.length > 0, dica: 'Crie a meta que este plano vai atingir.' },
      { chave: 'sonho', label: '🚀 Ligada a um grande sonho', ok: temSonho, dica: 'Conecte o plano (ou a meta) a um grande sonho.' },
      { chave: 'pilar', label: '🏛️ Ligada a um pilar da vida significativa', ok: temPilar, dica: 'Escolha o pilar que este plano move.' },
      { chave: 'porque', label: '❓ Por que executar AGORA?', ok: !!p.por_que_agora, dica: 'Escreva por que este plano é a prioridade agora.' },
      {
        chave: 'avaliacao',
        label: '📈 Avaliação semanal (quantitativa + qualitativa)',
        ok: diario[0].n + reunioes[0].n > 0,
        dica: 'Registre no Diário de Performance ou faça uma reunião/sprint nesta semana.',
      },
    ];
    const diasRestantes = p.prazo && !p.conclusao ? diasEntre(today, p.prazo) : null;
    const semanas = diasRestantes != null && diasRestantes > 0 ? Math.max(1, Math.ceil(diasRestantes / 7)) : null;
    const abertas = tarefas[0].abertas;
    const horasFeitas = Math.round((Number(minutos[0].m) / 60) * 10) / 10;
    let mensagem = 'Sem deadline: defina uma estimativa para ter noção do esforço.';
    if (p.conclusao) mensagem = 'Plano concluído.';
    else if (diasRestantes != null && diasRestantes < 0) {
      mensagem = `A estimativa passou há ${-diasRestantes} dia(s). Sem culpa: recalibre o prazo com o que você aprendeu.`;
    } else if (semanas) {
      mensagem = `~${semanas} semana(s) de estimativa · ritmo de ~${Math.ceil(abertas / semanas)} tarefa(s)/semana.`;
    }
    return {
      itens,
      completude: Math.round((itens.filter((i) => i.ok).length / itens.length) * 100),
      esforco: {
        diasRestantes,
        semanas,
        tarefasAbertas: abertas,
        ritmoSemana: semanas ? Math.ceil(abertas / semanas) : null,
        horasEstimadas: p.horas_estimadas,
        horasFeitas,
        orcamento: p.orcamento,
        investido: p.investido,
        mensagem,
      },
    };
  },

  // Gráfico de Mensuração de Performance.
  'alinhamento:listFatores': async (req) => {
    const owner = await requireOwner(req);
    return { fatores: (await listarFatores(owner)).map(toConvex) };
  },

  // { projectId?, dias? } — registros do Diário de Performance.
  'alinhamento:listDiario': async (req, args) => {
    const owner = await requireOwner(req);
    const desde = args?.dias ? addDaysStr(todayStr(), -Math.max(1, Math.min(730, Number(args.dias))) + 1) : null;
    return { registros: await listarDiario(owner, { projectId: args?.projectId || null, desde }) };
  },

  // Contexto para um novo registro: horas sugeridas do dia e fatores do gráfico.
  'alinhamento:diarioContexto': async (req, args) => {
    const owner = await requireOwner(req);
    const dia = optionalDate(args?.dia, 'Dia') || todayStr();
    const [min, fatores] = await Promise.all([
      minutosDoDia(owner, dia, { projectId: args?.projectId || null, taskId: args?.taskId || null }),
      listarFatores(owner),
    ]);
    return { dia, horasSugeridas: Math.round((min / 60) * 10) / 10, fatores: fatores.map(toConvex) };
  },

  // Revisão semanal: diários dos últimos 7 dias + o que não controlo (para soltar).
  'alinhamento:diarioSemana': async (req) => {
    const owner = await requireOwner(req);
    const [registros, fatores] = await Promise.all([
      listarDiario(owner, { desde: addDaysStr(todayStr(), -6), limite: 30 }),
      listarFatores(owner),
    ]);
    return {
      registros,
      horas: Math.round(registros.reduce((a, r) => a + (Number(r.horas) || 0), 0) * 10) / 10,
      naoControlo: fatores.filter((f) => f.quadrante === 'nao_controlo').map((f) => f.nome),
      alerta: registros.length ? null : '📓 Nenhum registro qualitativo nesta semana: descreva em palavras como você performou.',
    };
  },
};

export const alinhamentoPlanosMutations = {
  // { id?, nome, quadrante, estado? }
  'alinhamento:salvarFator': async (req, args) => {
    const owner = await requireOwner(req);
    const nome = texto(args.nome);
    if (!nome) throw httpError('Dê um nome ao fator.');
    if (!QUADRANTES.includes(args.quadrante)) throw httpError('Quadrante inválido.');
    const estado = args.quadrante === 'nao_controlo' ? null : ESTADOS.includes(args.estado) ? args.estado : 'trabalhar';
    if (args.id) {
      const r = await q(
        'UPDATE aln_fatores_performance SET nome = $1, quadrante = $2, estado = $3 WHERE id = $4 AND owner_email = $5 RETURNING id',
        [nome.slice(0, 160), args.quadrante, estado, args.id, owner]
      );
      if (!r[0]) throw httpError('Fator não encontrado.', 404);
      return { id: r[0].id };
    }
    const r = await q(
      `INSERT INTO aln_fatores_performance (owner_email, nome, quadrante, estado, ordem)
       VALUES ($1::varchar, $2, $3, $4, (SELECT COALESCE(MAX(ordem), 0) + 1 FROM aln_fatores_performance WHERE owner_email = $1::varchar)) RETURNING id`,
      [owner, nome.slice(0, 160), args.quadrante, estado]
    );
    return { id: r[0].id };
  },

  'alinhamento:excluirFator': async (req, args) => {
    const owner = await requireOwner(req);
    await q('DELETE FROM aln_fatores_performance WHERE id = $1 AND owner_email = $2', [args.id, owner]);
    return { success: true };
  },

  // { id?, dia, projectId?, taskId?, titulo?, horas?, olhos?, visaoEntusiasmo?, realMotivo?, obstaculos?, palavras: {fatorId: texto}, nota? }
  'alinhamento:salvarDiario': async (req, args) => {
    const owner = await requireOwner(req);
    const dia = optionalDate(args.dia, 'Dia') || todayStr();
    const dono = async (tabela, id) =>
      id ? (await q(`SELECT id FROM ${tabela} WHERE id = $1 AND owner_email = $2`, [id, owner]))[0]?.id || null : null;
    const projectId = await dono('aln_projects', args.projectId);
    const taskId = await dono('aln_tasks', args.taskId);
    const horas = args.horas == null || args.horas === '' ? null : Math.max(0, Math.min(24, Number(args.horas) || 0));
    // Só fatores controláveis do próprio dono entram na avaliação (os "não controlo" não são avaliados).
    const controlaveis = new Set(
      (await q(`SELECT id FROM aln_fatores_performance WHERE owner_email = $1 AND quadrante <> 'nao_controlo'`, [owner])).map((f) => f.id)
    );
    const palavras = {};
    for (const [k, v] of Object.entries(args.palavras || {})) {
      const t = texto(v);
      if (t && controlaveis.has(k)) palavras[k] = t.slice(0, 280);
    }
    const vals = [
      dia,
      projectId,
      taskId,
      texto(args.titulo),
      horas,
      texto(args.olhos),
      texto(args.visaoEntusiasmo),
      texto(args.realMotivo),
      texto(args.obstaculos),
      JSON.stringify(palavras),
      texto(args.nota),
    ];
    const tem = vals.slice(5).some((v) => v && v !== '{}') || horas;
    if (!tem) throw httpError('Descreva sua performance em pelo menos um campo.');
    if (args.id) {
      const r = await q(
        `UPDATE aln_diario_performance SET dia = $1, project_id = $2, task_id = $3, titulo = $4, horas = $5, olhos = $6,
           visao_entusiasmo = $7, real_motivo = $8, obstaculos = $9, palavras = $10::jsonb, nota = $11
         WHERE id = $12 AND owner_email = $13 RETURNING id`,
        [...vals, args.id, owner]
      );
      if (!r[0]) throw httpError('Registro não encontrado.', 404);
      return { id: r[0].id };
    }
    const r = await q(
      `INSERT INTO aln_diario_performance (owner_email, dia, project_id, task_id, titulo, horas, olhos, visao_entusiasmo,
         real_motivo, obstaculos, palavras, nota) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11::jsonb,$12) RETURNING id`,
      [owner, ...vals]
    );
    return { id: r[0].id };
  },

  'alinhamento:excluirDiario': async (req, args) => {
    const owner = await requireOwner(req);
    await q('DELETE FROM aln_diario_performance WHERE id = $1 AND owner_email = $2', [args.id, owner]);
    return { success: true };
  },
};
