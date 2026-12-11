// ============================================================
// alinhamento_yinyang_routes.js — Triforce: Yin Yang da Vida Significativa ☯️
//   ⚪ Yin · Preserve os Princípios Guia: valores, traços de caráter, motivações, propósito,
//     visão infinita e grandes sonhos.
//   ⚫ Yang · Estimule o Progresso: metas audaciosas, rotina & skills, planos de ação e
//     qualidade dos processos.
//   Sementes: o progresso ligado a valores e os valores realmente vividos (um contém o outro).
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { todayStr, requireOwner } from './alinhamento_routes.js';
import { loadRegistros, tarefaOut, porChave, addDaysStr, painelMetas } from './alinhamento_identidade_routes.js';
import { alinhamentoProjetoQueries } from './alinhamento_projeto_routes.js';
import { alinhamentoValores } from './alinhamento_valores_routes.js';
import { visoesInfinitasResumo } from './alinhamento_vi_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const clamp = (n) => Math.max(0, Math.min(100, Math.round(n)));
const media = (xs) => (xs.length ? xs.reduce((a, b) => a + b, 0) / xs.length : null);
const pct = (a, b) => (b ? a / b : 0);

// Qualidade dos Processos: constância, tempo × esperado, adiamentos, projetos/batalhas parados e placar do ciclo.
async function qualidadeProcessos(req, owner, today, registros, execucao) {
  const desde = addDaysStr(today, -27);
  const ck = porChave(registros.checkin, 'task_id');
  const habitos = registros.tarefa.filter((t) => t.diaria && t.ativo !== false).map((t) => tarefaOut(req, t, ck, today));
  const qualidades = habitos.map((h) => h.habito?.qualidadePct).filter((v) => v != null);
  const feitasComTempo = registros.tarefa.filter(
    (t) => !t.diaria && t.feita_em && t.feita_em >= desde && t.tempo_esperado > 0 && t.minutos > 0
  );
  const noTempo = feitasComTempo.filter((t) => t.minutos <= t.tempo_esperado * 1.3).length;
  const travadas = registros.tarefa.filter(
    (t) => !t.diaria && !t.feita_em && t.status !== 'cancelado' && (t.adiamentos || 0) >= 2
  ).length;
  const ativos = execucao.ativos;
  const parados = ativos.filter((p) => p.parado || !p.proximaAcao).length;
  const ciclo = (
    await q(`SELECT id, inicio::text AS inicio FROM aln_ciclos WHERE owner_email = $1 AND status = 'ativo' LIMIT 1`, [owner])
  )[0];
  // Placar do ciclo (mesma regra do ciclo de 12 semanas): tarefas com prazo feitas + hábitos cumpridos.
  let placar = null;
  if (ciclo) {
    const ini = ciclo.inicio > addDaysStr(today, -27) ? ciclo.inicio : addDaysStr(today, -27);
    const planejadas = registros.tarefa.filter((t) => {
      const p = t.data_prevista || t.data_inicio;
      return !t.diaria && t.status !== 'cancelado' && p && p >= ini && p <= today;
    });
    const feitas = planejadas.filter((t) => t.feita_em).length;
    placar = planejadas.length ? Math.round((feitas / planejadas.length) * 100) : null;
  }

  const componentes = [
    {
      chave: 'constancia', titulo: 'Constância da rotina', emoji: '🔁', max: 30,
      pontos: qualidades.length ? (media(qualidades) / 100) * 30 : 0,
      detalhe: qualidades.length ? `Hábitos cumpridos: ${Math.round(media(qualidades))}% do esperado (7 dias)` : 'Sem hábitos ativos',
      dica: 'Use a versão mini nos dias difíceis: constância vale mais que intensidade.',
    },
    {
      chave: 'tempo', titulo: 'Tempo × esperado', emoji: '⏱️', max: 20,
      pontos: feitasComTempo.length ? pct(noTempo, feitasComTempo.length) * 20 : 10,
      detalhe: feitasComTempo.length
        ? `${noTempo}/${feitasComTempo.length} tarefas dentro do tempo esperado (28 dias)`
        : 'Registre tempo esperado e gasto para medir',
      dica: 'Estime melhor ou quebre tarefas grandes: tarefas que estouram o tempo roubam o resto do dia.',
    },
    {
      chave: 'adiamentos', titulo: 'Sem tarefas travadas', emoji: '🧱', max: 20,
      pontos: Math.max(0, 20 - travadas * 5),
      detalhe: travadas ? `${travadas} tarefa(s) adiada(s) 2× ou mais` : 'Nenhuma tarefa travada',
      dica: 'Responda "o que está travando?" e defina o primeiro passo de 5 minutos.',
    },
    {
      chave: 'fluxo', titulo: 'Planos em movimento', emoji: '📁', max: 15,
      pontos: ativos.length ? (1 - pct(parados, ativos.length)) * 15 : 7,
      detalhe: ativos.length ? `${ativos.length - parados}/${ativos.length} projetos com próxima ação e sem parada` : 'Sem projetos ativos',
      dica: 'Todo projeto ativo precisa de uma próxima ação. Os parados: retome ou pause de propósito.',
    },
    {
      chave: 'placar', titulo: 'Placar de execução', emoji: '📊', max: 15,
      pontos: placar == null ? 7 : (Math.min(placar, 100) / 100) * 15,
      detalhe: placar == null ? (ciclo ? 'Sem tarefas com prazo no período' : 'Sem ciclo ativo') : `${placar}% do planejado executado (alvo 85%)`,
      dica: 'Planeje menos e cumpra mais: o alvo do ciclo de 12 semanas é 85%.',
    },
  ].map((c) => ({ ...c, pontos: Math.round(c.pontos), pct: Math.round((c.pontos / c.max) * 100) }));
  const fraco = [...componentes].sort((a, b) => a.pct - b.pct)[0];
  return {
    score: clamp(componentes.reduce((a, c) => a + c.pontos, 0)),
    componentes,
    pontoFraco: { chave: fraco.chave, titulo: fraco.titulo, emoji: fraco.emoji, dica: fraco.dica },
    habitosQualidade: qualidades.length ? Math.round(media(qualidades)) : null,
  };
}

export async function montarYinYang(req, owner, today = todayStr()) {
  const [valores, registros, metasPainel, execucao, tracos, motivacoes, sonhos, idTracos, linksPlano] = await Promise.all([
    alinhamentoValores(req, owner, today),
    loadRegistros(owner),
    painelMetas(req, owner, today),
    alinhamentoProjetoQueries['alinhamento:painelExecucao'](req, {}),
    q('SELECT COUNT(*)::int AS n FROM aln_tracos WHERE owner_email = $1', [owner]),
    q('SELECT COUNT(*)::int AS n FROM aln_motivacoes WHERE owner_email = $1', [owner]),
    q(
      `SELECT id, objetivo_essencial, contribuicao_infinita FROM aln_visions
        WHERE owner_email = $1 AND tipo = 'grande_sonho' AND ativa AND data_conquista IS NULL`,
      [owner]
    ),
    q(`SELECT COUNT(*)::int AS n FROM aln_identity_items WHERE owner_email = $1 AND secao = 'traco'`, [owner]),
    q(`SELECT DISTINCT ref_tipo, ref_id FROM aln_valor_links WHERE owner_email = $1 AND ref_tipo IN ('meta', 'projeto')`, [owner]),
  ]);
  const processos = await qualidadeProcessos(req, owner, today, registros, execucao);
  const vi = await visoesInfinitasResumo(owner);
  const g = valores.governantes;
  const vs = valores.valores;

  // ⚪ Yin: princípios definidos (70) + preservados/vividos (30).
  const nTracos = tracos[0].n + Math.min(idTracos[0].n, 3);
  const yinItens = [
    { titulo: 'Valores com "porquê"', emoji: '💗', max: 20, pontos: Math.min(1, vs.filter((v) => v.porque).length / 3) * 20, rota: '/alinhamento/governantes' },
    { titulo: 'Traços de caráter', emoji: '🧬', max: 10, pontos: Math.min(1, nTracos / 3) * 10, rota: '/alinhamento/governantes' },
    { titulo: 'Motivações centrais', emoji: '⚔️', max: 10, pontos: Math.min(1, motivacoes[0].n / 3) * 10, rota: '/alinhamento/governantes' },
    { titulo: 'Propósito', emoji: '🎯', max: 10, pontos: g.proposito ? 10 : 0, rota: '/alinhamento/governantes' },
    { titulo: 'As 3 Visões Infinitas', emoji: '👁️', max: 10, pontos: (vi.score / 100) * 10, rota: '/alinhamento/visoes-infinitas' },
    {
      titulo: 'Grandes sonhos claros', emoji: '🚀', max: 10,
      pontos: sonhos.length ? pct(sonhos.filter((s) => s.objetivo_essencial).length, sonhos.length) * 10 : 0,
      rota: '/alinhamento/visoes',
    },
    { titulo: 'Valores do topo vividos', emoji: '👉', max: 30, pontos: ((valores.componentes.vividos || 0) / 40) * 30, rota: '/alinhamento/governantes' },
  ].map((i) => ({ ...i, pontos: Math.round(i.pontos) }));
  const yin = clamp(yinItens.reduce((a, i) => a + i.pontos, 0));

  // ⚫ Yang: metas audaciosas, metas, rotina, skills, planos de ação e qualidade dos processos.
  const metasAbertas = metasPainel.metas.filter((m) => !m.calc.atingida);
  const audaciosas = metasAbertas.filter((m) => m.audaciosa);
  const habAtivas = registros.habilidade.filter((h) => h.status === 'ativa').length;
  const ativos = execucao.ativos;
  const yangItens = [
    {
      titulo: 'Metas audaciosas avançando', emoji: '🚀', max: 20,
      pontos: audaciosas.length ? (media(audaciosas.map((m) => m.calc.progresso)) / 100) * 15 + 5 : 0,
      rota: '/alinhamento/metas',
    },
    { titulo: 'Progresso das metas', emoji: '🎯', max: 15, pontos: metasAbertas.length ? (media(metasAbertas.map((m) => m.calc.progresso)) / 100) * 15 : 0, rota: '/alinhamento/metas' },
    { titulo: 'Rotina (hábitos)', emoji: '🔁', max: 15, pontos: processos.habitosQualidade != null ? (processos.habitosQualidade / 100) * 15 : 0, rota: '/alinhamento/habitos' },
    { titulo: 'Skills em desenvolvimento', emoji: '🧠', max: 10, pontos: Math.min(1, habAtivas / 2) * 10, rota: '/alinhamento/habilidades' },
    {
      titulo: 'Planos de ação em movimento', emoji: '📁', max: 15,
      pontos: ativos.length ? (ativos.filter((p) => !p.parado && p.proximaAcao).length / ativos.length) * 15 : 0,
      rota: '/alinhamento/projetos',
    },
    { titulo: 'Qualidade dos processos', emoji: '⚙️', max: 25, pontos: (processos.score / 100) * 25, rota: '/alinhamento/executar' },
  ].map((i) => ({ ...i, pontos: Math.round(i.pontos) }));
  const yang = clamp(yangItens.reduce((a, i) => a + i.pontos, 0));

  // Sementes: o progresso tem raiz nos valores? os valores viram progresso?
  const ligados = new Set(linksPlano.map((l) => `${l.ref_tipo}:${l.ref_id}`));
  const progressoItens = [
    ...metasAbertas.map((m) => `meta:${m._id}`),
    ...ativos.map((p) => `projeto:${p._id}`),
  ];
  const progressoComRaiz = progressoItens.length ? Math.round(pct(progressoItens.filter((k) => ligados.has(k)).length, progressoItens.length) * 100) : null;
  const valoresVividos = vs.length ? Math.round(pct(vs.filter((v) => v.execucoes28d > 0).length, vs.length) * 100) : null;

  let equilibrio;
  if (yin < 40 && yang < 40) equilibrio = { chave: 'comecando', titulo: '🌱 Começando', texto: 'Defina seus princípios e dê os primeiros passos: os dois lados crescem juntos.' };
  else if (Math.abs(yin - yang) <= 15) equilibrio = { chave: 'equilibrio', titulo: '☯️ Equilibrado', texto: 'Princípios preservados e progresso estimulado na mesma medida.' };
  else if (yin > yang) {
    equilibrio = { chave: 'yin', titulo: '⚪ Muito Yin', texto: 'Princípios claros, pouco progresso. Transforme a visão em metas audaciosas e planos de ação — o sonhador precisa agir.' };
  } else {
    equilibrio = { chave: 'yang', titulo: '⚫ Muito Yang', texto: 'Progresso sem raiz nos seus princípios. Cuidado com a produtividade vazia: ligue metas e projetos aos seus valores.' };
  }

  const alertas = [];
  if (!audaciosas.length) alertas.push('🚀 Nenhuma meta audaciosa em andamento. Qual meta faria você crescer 10x?');
  const audSemValor = audaciosas.filter((m) => !ligados.has(`meta:${m._id}`));
  if (audSemValor.length) alertas.push(`🚀 ${audSemValor.length} meta(s) audaciosa(s) sem nenhum valor ligado: ambição sem raiz.`);
  const ciclo = (await q(`SELECT id FROM aln_ciclos WHERE owner_email = $1 AND status = 'ativo' LIMIT 1`, [owner]))[0];
  if (ciclo && !metasAbertas.some((m) => m.audaciosa && m.cicloId === ciclo.id)) {
    alertas.push('🗓️ O ciclo de 12 semanas ativo não tem nenhuma meta audaciosa.');
  }
  if (vi.definidas < 3) alertas.push(`👁️ ${3 - vi.definidas} das 3 Visões Infinitas ainda sem declaração.`);
  if (vi.sonhosSemVisao) alertas.push(`🚀 ${vi.sonhosSemVisao} grande(s) sonho(s) não servem a nenhuma Visão Infinita.`);
  for (const a of vi.visoes.flatMap((v) => v.alertas).slice(0, 2)) alertas.push(a);
  if (progressoComRaiz != null && progressoComRaiz < 50) {
    alertas.push(`🌱 Só ${progressoComRaiz}% das metas e projetos estão ligados a algum valor.`);
  }

  return {
    yin,
    yang,
    yinItens,
    yangItens,
    sementes: { progressoComRaiz, valoresVividos },
    equilibrio,
    alertas,
    processos,
    metasAudaciosas: audaciosas.map((m) => ({ _id: m._id, titulo: m.titulo, progresso: m.calc.progresso, comValor: ligados.has(`meta:${m._id}`) })),
  };
}

export const alinhamentoYinYangQueries = {
  'alinhamento:yinYang': async (req) => {
    const owner = await requireOwner(req);
    return montarYinYang(req, owner, todayStr());
  },
};
