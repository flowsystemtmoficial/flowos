// ============================================================
// alinhamento_semanas_routes.js — Triforce: Semanas 🗓 (banco de revisão semanal)
//   Cada semana (segunda → domingo; "data" = último dia) conecta Dias, Mês, Trimestre e Gratidão e consolida:
//   casa (limpar · mercado · lavar roupa), revisão, foco, análise de performance, redes sociais, tarefas
//   (vencidas · status · tempo produtivo), Vital 1-2-3, scores (produtividade · ação · performance · efetividade),
//   vidas do avatar, sono, energia, meditação, disciplina, hábitos e pilares (bem-estar · aprendizado · carreira).
//   Estrutura interna: 1 Batalhas vencidas ⚔ · 2 Métricas 🧭 · 3 Reflexão 💭 · 4 Ajuste o foco 👁 · 5 Conhecimento 📚
//   · 6 Papelada 📄 → "Planejamento concluído: crie a nova semana".
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { requireOwner, httpError, todayStr, optionalDate } from './alinhamento_routes.js';
import { addDaysStr, sequenciaDias } from './alinhamento_identidade_routes.js';
import { alinhamentoDiasQueries } from './alinhamento_dias_routes.js';
import { segundaDe } from './alinhamento_semana_routes.js';
import { metasDoPeriodo, pilares as pilaresDaVida } from './alinhamento_metas_planner_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const qs = (sql, params) => q(sql, params).catch(() => []);
const texto = (v, max = 10000) => {
  if (v === undefined || v === null) return null;
  const s = String(v).trim();
  return s ? s.slice(0, max) : null;
};
const pct = (a, b) => (b ? Math.round((a / b) * 100) : null);
const media = (xs) => {
  const v = xs.filter((x) => x != null && !Number.isNaN(Number(x))).map(Number);
  return v.length ? Math.round((v.reduce((a, b) => a + b, 0) / v.length) * 10) / 10 : null;
};
const semaforo = (p) => (p == null ? '⚪' : p >= 80 ? '🟢' : p >= 50 ? '🟡' : '🔴');
const UUID = /^[0-9a-f-]{36}$/i;
const MESES = ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];

// Estrutura interna da semana (checklist). link = rota do app.
export const ESTRUTURA_SEMANA = [
  { n: 2, chave: 'metricas', emoji: '🧭', titulo: 'Métricas Semanais', itens: [
    { chave: 'financas', texto: 'Revisar finanças', rota: '/alinhamento/planner-financeiro' },
    { chave: 'treinos', texto: 'Revisar treinos', rota: '/alinhamento/corridas' },
    { chave: 'sono', texto: 'Revisar sono', rota: '/alinhamento/dias' },
  ] },
  { n: 3, chave: 'reflexao', emoji: '💭', titulo: 'Reflexão Semanal', itens: [
    { chave: 'vitorias', texto: 'Atualize as Vitórias 🏆', rota: '/alinhamento/conquistas' },
    { chave: 'valores_id', texto: 'Revise os Valores e ID 👤', rota: '/alinhamento/ids' },
  ] },
  { n: 4, chave: 'foco', emoji: '👁‍🗨', titulo: 'Ajuste o Foco', grupos: [
    { titulo: 'Email ✉', itens: [
      { chave: 'email_inbox', texto: 'Inbox Zero' },
      { chave: 'email_listas', texto: 'Desinscrever-se de listas de e-mail inapropriadas' },
    ] },
    { titulo: 'Telegram & WhatsApp 💬', itens: [
      { chave: 'chat_limpar', texto: 'Limpar conversas e arquivos desnecessários' },
      { chave: 'chat_salvar', texto: 'Salvar arquivos importantes' },
    ] },
    { titulo: 'Calendário & Execução 🗓', itens: [
      { chave: 'cal_projetos', texto: 'Ver as atividades restantes de cada projeto e planejar as da semana', rota: '/alinhamento/planner' },
      { chave: 'cal_ultimas2', texto: 'Revisar as últimas 2 semanas: ficou algo pendente para esta semana?', rota: '/alinhamento/semanas' },
      { chave: 'cal_planejar', texto: 'Planejar a próxima semana', rota: '/alinhamento/semana?semana=proxima' },
      { chave: 'cal_espera', texto: 'Revisar batalhas "Em espera": se estiver demorando muito, resolva', rota: '/alinhamento/tarefas' },
      { chave: 'cal_habitos', texto: 'Revisar os hábitos da semana 💪', rota: '/alinhamento/habitos' },
      { chave: 'cal_zona', texto: 'Trocar o foco da Zona de Ação para a semana atual', rota: '/alinhamento/acao' },
    ] },
  ] },
  { n: 5, chave: 'conhecimento', emoji: '📚', titulo: 'Conhecimento', itens: [
    { chave: 'desktop', texto: 'Limpar desktop e downloads: guarde o importante na pasta certa e apague o lixo eletrônico' },
  ] },
  { n: 6, chave: 'papelada', emoji: '📄', titulo: 'Processamento de Papelada', itens: [
    { chave: 'papeis', texto: 'Organizar os papéis importantes em pastas e jogar fora o que não serve' },
    { chave: 'contas', texto: 'Pagar as contas', rota: '/alinhamento/planner-financeiro' },
  ] },
];
const CHAVES_CHECK = ESTRUTURA_SEMANA.flatMap((s) => (s.itens || s.grupos.flatMap((g) => g.itens)).map((i) => i.chave));

const schemaReady = (async () => {
  try {
    for (let i = 0; i < 40; i++) {
      const t = await alinhamentoPool.query("SELECT to_regclass('aln_semanas') AS s");
      if (t.rows[0].s) break;
      await new Promise((r) => setTimeout(r, 500));
    }
    await alinhamentoPool.query(`
      ALTER TABLE aln_semanas ADD COLUMN IF NOT EXISTS limpar_casa BOOLEAN NOT NULL DEFAULT FALSE;
      ALTER TABLE aln_semanas ADD COLUMN IF NOT EXISTS mercado BOOLEAN NOT NULL DEFAULT FALSE;
      ALTER TABLE aln_semanas ADD COLUMN IF NOT EXISTS lavar_roupa BOOLEAN NOT NULL DEFAULT FALSE;
      ALTER TABLE aln_semanas ADD COLUMN IF NOT EXISTS foco_semana TEXT;
      ALTER TABLE aln_semanas ADD COLUMN IF NOT EXISTS revisao_semana TEXT;
      ALTER TABLE aln_semanas ADD COLUMN IF NOT EXISTS analise_performance TEXT;
      ALTER TABLE aln_semanas ADD COLUMN IF NOT EXISTS redes_sociais_min INTEGER;
      ALTER TABLE aln_semanas ADD COLUMN IF NOT EXISTS observacoes TEXT;
      ALTER TABLE aln_semanas ADD COLUMN IF NOT EXISTS bem_estar SMALLINT;
      ALTER TABLE aln_semanas ADD COLUMN IF NOT EXISTS pilares_notas JSONB NOT NULL DEFAULT '{}'::jsonb;
      ALTER TABLE aln_semanas ADD COLUMN IF NOT EXISTS aprendizado SMALLINT;
      ALTER TABLE aln_semanas ADD COLUMN IF NOT EXISTS carreira SMALLINT;
      ALTER TABLE aln_semanas ADD COLUMN IF NOT EXISTS vital_ids TEXT[] NOT NULL DEFAULT '{}';
      ALTER TABLE aln_semanas ADD COLUMN IF NOT EXISTS checklist TEXT[] NOT NULL DEFAULT '{}';
      ALTER TABLE aln_semanas ADD COLUMN IF NOT EXISTS metricas_extra JSONB NOT NULL DEFAULT '[]'::jsonb;
      ALTER TABLE aln_semanas ADD COLUMN IF NOT EXISTS checklist_itens JSONB NOT NULL DEFAULT '[]'::jsonb;
      ALTER TABLE aln_semanas ADD COLUMN IF NOT EXISTS review_itens JSONB NOT NULL DEFAULT '[]'::jsonb;
      ALTER TABLE aln_semanas ADD COLUMN IF NOT EXISTS concluida_em TIMESTAMPTZ;
    `);
  } catch (err) {
    console.error('[Alinhamento] Erro ao criar Semanas:', err.message);
  }
})();

async function dono(req) {
  await schemaReady;
  return requireOwner(req);
}

export const SEM_COLS = `inicio::text AS inicio, foco_semana, resultado, limpar_casa, mercado, lavar_roupa, revisao_semana, analise_performance,
  redes_sociais_min, observacoes, bem_estar, aprendizado, carreira, pilares_notas, vital_ids, checklist, metricas_extra, checklist_itens, review_itens, concluida_em, planejado_em, tarefa_central_id`;

async function cicloDe(owner, dia) {
  return (
    (await qs(
      `SELECT id, titulo, inicio::text AS inicio, fim::text AS fim FROM aln_ciclos
        WHERE owner_email = $1 AND inicio <= $2::date AND fim >= $2::date ORDER BY inicio DESC LIMIT 1`,
      [owner, dia]
    ))[0] || null
  );
}

// Consolida uma semana (inicio = segunda).
// Pré-carrega os dias de um intervalo inteiro uma única vez por requisição (evita N+1 em Semanas/Meses).
// listDias usa metas e ciclo ativos do usuário (não dependem do intervalo), então recortar é equivalente.
export async function preCarregarDias(req, de, ate) {
  const hoje = todayStr();
  const fim = ate > hoje ? hoje : ate;
  if (fim < de) return;
  const r = await alinhamentoDiasQueries['alinhamento:listDias'](req, { de, ate: fim }).catch(() => null);
  if (r) req.__alnDias = { de, ate: fim, r };
}

function diasPeriodo(req, de, ate) {
  const c = req.__alnDias;
  if (c && c.de <= de && c.ate >= ate) {
    return Promise.resolve({ dias: (c.r.dias || []).filter((d) => d.dia >= de && d.dia <= ate), metas: c.r.metas || {} });
  }
  return alinhamentoDiasQueries['alinhamento:listDias'](req, { de, ate }).catch(() => ({ dias: [], metas: {} }));
}

export async function consolidar(req, owner, inicio, row, { detalhe = false } = {}) {
  const today = todayStr();
  const fim = addDaysStr(inicio, 6);
  const ate = fim < today ? fim : today;
  const futura = inicio > today;
  const [diasResp, tarefas, vencidasAbertas, vitaisSemana, gratidoes, energia, ciclo, review, batalhas, mausHabitos, habitosPositivos] = await Promise.all([
    futura ? Promise.resolve({ dias: [], metas: {} }) : diasPeriodo(req, inicio, ate),
    qs(
      `SELECT id, titulo, feita_em::text AS feita_em, COALESCE(data_fim, data_prevista, data_inicio)::text AS prazo, tempo_esperado FROM aln_tasks
        WHERE owner_email = $1 AND COALESCE(diaria, FALSE) = FALSE AND COALESCE(status, '') <> 'cancelado'
          AND COALESCE(data_prevista, data_inicio) BETWEEN $2::date AND $3::date`,
      [owner, inicio, fim]
    ),
    qs(
      `SELECT COUNT(*)::int AS n FROM aln_tasks WHERE owner_email = $1 AND COALESCE(diaria, FALSE) = FALSE AND COALESCE(status, '') <> 'cancelado'
          AND COALESCE(data_fim, data_prevista, data_inicio) BETWEEN $2::date AND $3::date
          AND (feita_em IS NULL OR feita_em > COALESCE(data_fim, data_prevista, data_inicio)) AND COALESCE(data_fim, data_prevista, data_inicio) < $4::date`,
      [owner, inicio, fim, today]
    ),
    qs(
      `SELECT id, titulo, feita_em::text AS feita_em FROM aln_tasks WHERE owner_email = $1 AND semana_inicio = $2::date AND camada_semana IN ('central','vital')
        AND COALESCE(status, '') <> 'cancelado' ORDER BY (camada_semana = 'central') DESC, data_prevista NULLS LAST LIMIT 3`,
      [owner, inicio]
    ),
    qs(
      `SELECT g.id, g.titulo, g.icone, gd.dia::text AS dia FROM aln_gratidao_dias gd JOIN aln_gratidao g ON g.id = gd.gratidao_id
        WHERE gd.owner_email = $1 AND gd.dia BETWEEN $2::date AND $3::date ORDER BY gd.dia`,
      [owner, inicio, fim]
    ),
    qs(`SELECT AVG(nivel)::float8 AS m FROM aln_energy_checkins WHERE owner_email = $1 AND dia BETWEEN $2::date AND $3::date`, [owner, inicio, fim]),
    cicloDe(owner, inicio),
    qs('SELECT nota FROM aln_reviews WHERE owner_email = $1 AND semana = $2 AND identity_id IS NULL', [owner, inicio]),
    detalhe
      ? qs(
          `SELECT id, titulo, feita_em::text AS feita_em, top3, camada_semana FROM aln_tasks
            WHERE owner_email = $1 AND COALESCE(diaria, FALSE) = FALSE AND (vital OR top3) AND feita_em BETWEEN $2::date AND $3::date ORDER BY feita_em`,
          [owner, inicio, fim]
        )
      : Promise.resolve([]),
    qs(
      `SELECT id, titulo, como_evitar, gatilho_recaida FROM aln_tasks
        WHERE owner_email = $1 AND diaria AND mau_habito AND ativo IS NOT FALSE ORDER BY titulo`,
      [owner]
    ),
    qs(
      `SELECT id, titulo, horario, minutos, meta_desc, nao_negociavel FROM aln_tasks
        WHERE owner_email = $1 AND diaria AND COALESCE(mau_habito, FALSE) = FALSE AND ativo IS NOT FALSE
        ORDER BY nao_negociavel DESC, horario NULLS LAST, titulo`,
      [owner]
    ),
  ]);
  const dias = (diasResp.dias || []).filter((d) => d.dia >= inicio && d.dia <= fim);
  const reg = dias.filter((d) => d.registrado);
  const m = diasResp.metas || {};

  // Vital 1-2-3 da semana: escolhidas na semana ou as do Planejamento Semanal (central + vitais).
  let vitais = [];
  const ids = (row?.vital_ids || []).filter((x) => UUID.test(String(x)));
  if (ids.length) {
    const r = await qs(`SELECT id, titulo, feita_em::text AS feita_em FROM aln_tasks WHERE owner_email = $1 AND id = ANY($2::uuid[])`, [owner, ids]);
    vitais = ids.map((id) => r.find((x) => x.id === id)).filter(Boolean);
  } else vitais = vitaisSemana;
  const vitaisFeitas = vitais.filter((v) => v.feita_em).length;

  const feitas = tarefas.filter((t) => t.feita_em).length;
  const tempoProdutivo = dias.reduce((a, d) => a + (d.tempoProdutivo || 0), 0);
  const horasSono = media(reg.map((d) => d.horasSono));
  const metaSono = m.metaSonoH || 8;
  const pctSono = horasSono == null ? null : Math.max(0, Math.min(100, Math.round(100 - (Math.abs(horasSono - metaSono) / metaSono) * 150)));
  const habProg = dias.reduce((a, d) => a + (d.habitosProgramados || 0), 0);
  const habFeitos = dias.reduce((a, d) => a + (d.habitosFeitos || 0), 0);
  const scoreDia = media(reg.map((d) => d.scoreDia));
  const scoreAcao = media(reg.map((d) => d.scoreAcao));
  const produtividade = media(reg.map((d) => (d.produtividade != null ? d.produtividade * 20 : null)));
  const pctTarefas = pct(feitas, tarefas.length);
  const pctVital = pct(vitaisFeitas, vitais.length);
  const efetividade = pctVital == null && pctTarefas == null ? null : Math.round((pctVital ?? pctTarefas) * 0.6 + (pctTarefas ?? pctVital) * 0.4);
  const vidas = scoreDia == null ? null : Math.max(0, Math.min(5, Math.round(scoreDia / 20)));
  // Pilares da Vida (os mesmos das metas): nota 1-10 por pilar; semanas antigas usam os 3 campos fixos.
  const listaPilares = await pilaresDaVida(owner).catch(() => []);
  const notas = row?.pilares_notas && typeof row.pilares_notas === 'object' ? row.pilares_notas : {};
  const legado = { 'bem-estar': row?.bem_estar, 'desenvolvimento pessoal': row?.aprendizado, carreira: row?.carreira };
  const pilaresLista = listaPilares.map((p) => ({
    _id: p.id,
    nome: p.nome,
    emoji: p.emoji,
    nota: notas[p.id] ?? legado[String(p.nome).toLowerCase()] ?? null,
  }));
  const pilaresMedia = media(pilaresLista.map((p) => p.nota));
  const meses = [...new Set([inicio, fim].map((d) => d.slice(0, 7)))].map((k) => ({ mes: `${k}-01`, titulo: `${MESES[Number(k.slice(5, 7)) - 1]} ${k.slice(0, 4)}` }));
  const semanaCiclo = ciclo ? Math.floor((Date.parse(inicio) - Date.parse(ciclo.inicio)) / 86400000 / 7) + 1 : null;
  const checklist = row?.checklist || [];
  const extras = Array.isArray(row?.metricas_extra) ? row.metricas_extra : [];
  const checkTotal = CHAVES_CHECK.length + extras.length;
  const checkFeitos = checklist.filter((c) => CHAVES_CHECK.includes(c)).length + extras.filter((e) => e.feito).length;

  // Processamento do Grid Semanal de Hábitos & Anti-Hábitos (Estilo Bullet/Notion)
  const allHabIds = [...habitosPositivos.map((h) => h.id), ...mausHabitos.map((h) => h.id)];
  const cksGerais = allHabIds.length
    ? await qs(
        `SELECT task_id, dia::text AS dia FROM aln_task_checkins
          WHERE owner_email = $1 AND task_id = ANY($2::uuid[]) AND dia BETWEEN $3::date AND $4::date`,
        [owner, allHabIds, inicio, fim]
      )
    : [];

  const diasSemanaNomes = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];
  const diasSemanaLetras = ['D', 'S', 'T', 'Q', 'Q', 'S', 'S'];
  const diasDaSemanaLista = Array.from({ length: 7 }, (_, i) => addDaysStr(inicio, i));
  const diasCabecalho = diasDaSemanaLista.map((d) => {
    const dt = new Date(`${d}T12:00:00Z`);
    const w = dt.getUTCDay();
    return {
      data: d,
      letra: diasSemanaLetras[w],
      nome: diasSemanaNomes[w],
    };
  });

  const mesAbbr = ['Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun', 'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez'][Number(inicio.slice(5, 7)) - 1];
  const periodoTitulo = `${mesAbbr} ${inicio.slice(8, 10)} ⇒ ${fim.slice(8, 10)} <<`;

  function parseEmojiETitulo(str, fallbackEmoji) {
    if (!str) return { emoji: fallbackEmoji, titulo: '', obs: null };
    const s = String(str).trim();
    const match = s.match(/^(\p{Extended_Pictographic}(?:\uFE0F|\u200D\p{Extended_Pictographic})*)\s*:?\s*(.*)$/u);
    if (match) {
      const emoji = match[1];
      let resto = match[2].trim();
      let obs = null;
      const obsMatch = resto.match(/^(.*?)\s*\|\s*(.*)$/);
      if (obsMatch) {
        resto = obsMatch[1].trim();
        obs = obsMatch[2].trim();
      }
      return { emoji, titulo: resto, obs };
    }
    let obs = null;
    let titulo = s;
    const obsMatch = s.match(/^(.*?)\s*\|\s*(.*)$/);
    if (obsMatch) {
      titulo = obsMatch[1].trim();
      obs = obsMatch[2].trim();
    }
    return { emoji: fallbackEmoji, titulo, obs };
  }

  const listaHabitosPos = habitosPositivos.length ? habitosPositivos : [
    { id: 'hab_sono', titulo: '💤 Sono | (<22h30)' },
    { id: 'hab_brilho', titulo: '✨ Hábitos matinais' },
    { id: 'hab_foco', titulo: '👁 Foco' },
    { id: 'hab_vitoria', titulo: '🏆 Vitória' },
    { id: 'hab_livro', titulo: '📚 Leitura' },
    { id: 'hab_escrever', titulo: '📝 Escrita' },
    { id: 'hab_treino', titulo: '🏃 Treino' },
    { id: 'hab_estudo', titulo: '🎓 Estudo' },
    { id: 'hab_foto', titulo: '📷 Conteúdo' },
    { id: 'hab_musica', titulo: '🎵 Música' },
    { id: 'hab_video', titulo: '🎬 Vídeo' },
    { id: 'hab_aula', titulo: '📺 Aulas' },
  ];

  const listaMausHabitos = mausHabitos.length ? mausHabitos : [
    { id: 'mau_comida', titulo: '🍕 | Alimentação ruim' },
    { id: 'mau_impaciencia', titulo: '😡 | Impaciência' },
    { id: 'mau_estresse', titulo: '🤬 | Estresse' },
    { id: 'mau_criticar', titulo: '👥 | Criticar' },
    { id: 'mau_discutir', titulo: '🗣️ | Discutir' },
    { id: 'mau_julgar', titulo: '💬 | Julgar' },
  ];

  const gridHabitosPositivos = listaHabitosPos.map((h) => {
    const cks = cksGerais.filter((c) => c.task_id === h.id).map((c) => c.dia);
    const parsed = parseEmojiETitulo(h.titulo, '✨');
    let obs = parsed.obs;
    if (!obs) {
      if (h.horario) obs = `(<${h.horario}>)`;
      else if (h.minutos) obs = `${h.minutos} min`;
      else if (h.meta_desc) obs = h.meta_desc;
    }
    const diasInfo = diasDaSemanaLista.map((d, i) => ({
      data: d,
      diaSemana: diasCabecalho[i].nome,
      diaLetra: diasCabecalho[i].letra,
      feito: cks.includes(d),
      futuro: d > today,
    }));
    return {
      _id: h.id,
      id: h.id,
      emoji: parsed.emoji,
      titulo: parsed.titulo,
      obs,
      dias: diasInfo,
    };
  });

  const gridMausHabitos = listaMausHabitos.map((h) => {
    const cks = cksGerais.filter((c) => c.task_id === h.id).map((c) => c.dia);
    const parsed = parseEmojiETitulo(h.titulo, '🍕');
    const diasInfo = diasDaSemanaLista.map((d, i) => {
      const recaiu = cks.includes(d);
      const futuro = d > today;
      return {
        data: d,
        diaSemana: diasCabecalho[i].nome,
        diaLetra: diasCabecalho[i].letra,
        resistido: !recaiu,
        falhou: recaiu,
        futuro,
      };
    });
    return {
      _id: h.id,
      id: h.id,
      emoji: parsed.emoji,
      titulo: parsed.titulo || h.titulo,
      gatilhoRecaida: h.gatilho_recaida || null,
      comoEvitar: h.como_evitar || null,
      dias: diasInfo,
    };
  });

  // Checklist e Review Cards
  const rawChecklist = Array.isArray(row?.checklist_itens) && row.checklist_itens.length ? row.checklist_itens : null;
  const checklistItens = rawChecklist || [
    { id: 'chk_1', texto: 'Limpar', diaSemana: 'Dom', emoji: '🏡', feito: !!row?.limpar_casa },
    { id: 'chk_2', texto: 'Lavar', diaSemana: 'Sex', emoji: '🧺', feito: !!row?.lavar_roupa },
    { id: 'chk_3', texto: 'Mercado', diaSemana: 'Sex', emoji: '🛒', feito: !!row?.mercado },
    { id: 'chk_4', texto: 'Limpar', diaSemana: 'Sáb', emoji: '🏡', feito: false },
    { id: 'chk_5', texto: 'Revisão', diaSemana: 'Sáb', emoji: '📅', feito: !!(review[0] || row?.concluida_em) },
  ];

  const rawReview = Array.isArray(row?.review_itens) && row.review_itens.length ? row.review_itens : null;
  const reviewItens = rawReview || [
    { id: 'rev_1', texto: '7 Aulas RF (Seg - Quin)', emoji: '💎' },
    { id: 'rev_2', texto: '5 ADS (Seg-Sex)', emoji: '📢' },
    { id: 'rev_3', texto: '1-4-1', emoji: '📦' },
  ];

  return {
    inicio,
    fim,
    data: fim,
    titulo: `Semana ${inicio.slice(8, 10)}/${inicio.slice(5, 7)} → ${fim.slice(8, 10)}/${fim.slice(5, 7)}`,
    periodoTitulo,
    atual: inicio <= today && fim >= today,
    futura,
    // Conexões
    dias: dias.map((d) => ({ dia: d.dia, diaSemana: d.diaSemana, registrado: d.registrado, scoreDia: d.scoreDia ?? null, statusSono: d.statusSono })),
    meses,
    trimestre: ciclo ? { _id: ciclo.id, titulo: ciclo.titulo, semana: semanaCiclo } : null,
    gratidao: { total: gratidoes.length, dias: new Set(gratidoes.map((g) => g.dia)).size, itens: detalhe ? gratidoes.map(toConvex) : [] },
    // Casa
    limparCasa: !!row?.limpar_casa,
    mercado: !!row?.mercado,
    lavarRoupa: !!row?.lavar_roupa,
    // Revisão
    revisaoSemanal: !!(review[0] || row?.concluida_em),
    notaRevisao: review[0]?.nota ?? null,
    focoSemana: row?.foco_semana || row?.resultado || null,
    revisaoSemana: row?.revisao_semana || null,
    analisePerformance: row?.analise_performance || null,
    redesSociaisMin: row?.redes_sociais_min ?? null,
    observacoes: row?.observacoes || null,
    // Tarefas
    tarefasVencidas: vencidasAbertas[0]?.n || 0,
    tempoProdutivo,
    tarefas: { total: tarefas.length, feitas, pct: pctTarefas },
    statusTarefas: tarefas.length ? `${semaforo(pctTarefas)} ${feitas}/${tarefas.length} tarefas` : '⚪ Nenhuma tarefa planejada',
    vitais: [0, 1, 2].map((i) => (vitais[i] ? { _id: vitais[i].id, titulo: vitais[i].titulo, feita: !!vitais[i].feita_em } : null)),
    statusVital: vitais.length ? `${semaforo(pctVital)} ${vitaisFeitas}/${vitais.length} ⚔` : '⚪ Sem Vital 3',
    // Scores
    produtividadeDia: produtividade,
    scoreAcao,
    performanceDiaria: scoreDia,
    efetividade,
    vidas,
    statusVidas: vidas == null ? '⚪ Sem registro' : `${'❤️'.repeat(vidas)}${'🤍'.repeat(5 - vidas)}`,
    // Saúde & mente
    horasSono,
    statusSono: horasSono == null ? '⚪ Sem registro' : `${semaforo(pctSono)} ${horasSono}h de ${metaSono}h`,
    energia: energia[0]?.m != null ? Math.round(energia[0].m * 10) / 10 : media(reg.map((d) => d.comoMeSinto)),
    meditacao: media(reg.map((d) => d.meditacaoMin ?? (d.meditar ? null : 0))),
    disciplina: media(reg.map((d) => d.disciplina)),
    habitos: { programados: habProg, feitos: habFeitos, pct: pct(Math.min(habFeitos, habProg), habProg) },
    statusHabitos: habProg ? `${semaforo(pct(Math.min(habFeitos, habProg), habProg))} ${Math.min(habFeitos, habProg)}/${habProg} hábitos` : '⚪ Nenhum hábito programado',
    // Pilares
    bemEstar: row?.bem_estar ?? null,
    aprendizado: row?.aprendizado ?? null,
    carreira: row?.carreira ?? null,
    pilares: pilaresLista,
    mediaPilares: pilaresMedia,
    statusPilares: pilaresMedia == null ? '⚪ Avalie os pilares' : `${semaforo(pilaresMedia * 10)} ${pilaresMedia}/10`,
    // Estrutura
    checklist,
    metricasExtra: extras,
    progressoChecklist: { feitos: checkFeitos, total: checkTotal, pct: pct(checkFeitos, checkTotal) },
    concluida: !!row?.concluida_em,
    batalhasVencidas: batalhas.map(toConvex),
    // Grid Semanal Completo (Fiel à Imagem)
    gridSemana: {
      periodoTitulo,
      diasCabecalho,
      habitosPositivos: gridHabitosPositivos,
      mausHabitos: gridMausHabitos,
    },
    checklistItens,
    reviewItens,
    correnteMausHabitos: gridMausHabitos.map((h) => {
      const diasPassados = h.dias.filter((d) => !d.futuro);
      const diasLimpos = diasPassados.filter((d) => d.resistido).length;
      return {
        _id: h.id,
        id: h.id,
        titulo: h.titulo,
        comoEvitar: h.comoEvitar,
        gatilhoRecaida: h.gatilhoRecaida,
        dias: h.dias,
        diasLimpos,
        diasPassados: diasPassados.length,
        totalDias: 7,
        correnteIntacta: diasPassados.length > 0 && diasLimpos === diasPassados.length,
        streakAtual: diasLimpos,
      };
    }),
  };
}

export const alinhamentoSemanasQueries = {
  // { cicloId? } — 12 semanas do ciclo; sem ciclo: últimas 8 + a próxima. { mes: 'YYYY-MM' } — semanas do mês.
  'alinhamento:listSemanas': async (req, args) => {
    const owner = await dono(req);
    const today = todayStr();
    let inicios = [];
    let ciclo = null;
    if (args?.cicloId && UUID.test(String(args.cicloId))) {
      ciclo = (await qs('SELECT id, titulo, inicio::text AS inicio FROM aln_ciclos WHERE id = $1 AND owner_email = $2', [args.cicloId, owner]))[0] || null;
    } else ciclo = await cicloDe(owner, today);
    if (/^\d{4}-(0[1-9]|1[0-2])$/.test(String(args?.mes || ''))) {
      // { mes: 'YYYY-MM' } — semanas (segunda a domingo) que tocam o mês.
      const [ano, m] = String(args.mes).split('-').map(Number);
      const primeiro = `${args.mes}-01`;
      const ultimo = new Date(Date.UTC(ano, m, 0)).toISOString().slice(0, 10);
      ciclo = await cicloDe(owner, primeiro > today ? today : primeiro);
      for (let ini = segundaDe(primeiro); ini <= ultimo; ini = addDaysStr(ini, 7)) inicios.push(ini);
    } else if (ciclo) {
      const s0 = segundaDe(ciclo.inicio);
      inicios = Array.from({ length: 13 }, (_, i) => addDaysStr(s0, i * 7));
    } else {
      const s = segundaDe(today);
      inicios = Array.from({ length: 9 }, (_, i) => addDaysStr(s, (i - 7) * 7));
    }
    const [rows] = await Promise.all([
      qs(`SELECT ${SEM_COLS} FROM aln_semanas WHERE owner_email = $1 AND inicio = ANY($2::date[])`, [owner, inicios]),
      preCarregarDias(req, inicios[0], addDaysStr(inicios[inicios.length - 1], 6)),
    ]);
    const lista = inicios
      .slice()
      .reverse()
      .map((ini) => ({ ini, row: rows.find((r) => r.inicio === ini) || null }))
      .filter(({ ini, row }) => !(ini > addDaysStr(segundaDe(today), 7) && !row));
    const semanas = await Promise.all(lista.map(({ ini, row }) => consolidar(req, owner, ini, row)));
    return { ciclo: ciclo ? toConvex(ciclo) : null, semanas, atual: segundaDe(today) };
  },

  'alinhamento:getSemanaRegistro': async (req, args) => {
    const owner = await dono(req);
    const inicio = segundaDe(optionalDate(args?.inicio, 'Semana') || todayStr());
    const row = (await qs(`SELECT ${SEM_COLS} FROM aln_semanas WHERE owner_email = $1 AND inicio = $2`, [owner, inicio]))[0] || null;
    const metas = await metasDoPeriodo(owner, 'semanal', inicio, addDaysStr(inicio, 6)).catch(() => []);
    return { ...(await consolidar(req, owner, inicio, row, { detalhe: true })), metas, estrutura: ESTRUTURA_SEMANA, anterior: addDaysStr(inicio, -7), proxima: addDaysStr(inicio, 7) };
  },
};

async function upsert(owner, inicio, campos) {
  const cols = Object.keys(campos);
  if (!cols.length) return;
  await q(
    `INSERT INTO aln_semanas (owner_email, inicio, ${cols.join(', ')}) VALUES ($1, $2, ${cols.map((c, i) => (c === 'metricas_extra' || c === 'pilares_notas' || c === 'checklist_itens' || c === 'review_itens' ? `$${i + 3}::jsonb` : `$${i + 3}`)).join(', ')})
     ON CONFLICT (owner_email, inicio) DO UPDATE SET ${cols.map((c) => `${c} = EXCLUDED.${c}`).join(', ')}, updated_at = NOW()`,
    [owner, inicio, ...cols.map((c) => campos[c])]
  );
}

export const alinhamentoSemanasMutations = {
  // { inicio, ...campos } — salva só os enviados.
  'alinhamento:salvarSemanaRegistro': async (req, args) => {
    const owner = await dono(req);
    const inicio = segundaDe(optionalDate(args?.inicio, 'Semana') || todayStr());
    const campos = {};
    const bool = { limparCasa: 'limpar_casa', mercado: 'mercado', lavarRoupa: 'lavar_roupa' };
    for (const [k, c] of Object.entries(bool)) if (args[k] !== undefined) campos[c] = !!args[k];
    const txt = { focoSemana: 'foco_semana', revisaoSemana: 'revisao_semana', analisePerformance: 'analise_performance', observacoes: 'observacoes' };
    for (const [k, c] of Object.entries(txt)) if (args[k] !== undefined) campos[c] = texto(args[k]);
    if (args.redesSociaisMin !== undefined) campos.redes_sociais_min = args.redesSociaisMin == null || args.redesSociaisMin === '' ? null : Math.max(0, Math.round(Number(args.redesSociaisMin) || 0));
    for (const [k, c] of Object.entries({ bemEstar: 'bem_estar', aprendizado: 'aprendizado', carreira: 'carreira' })) {
      if (args[k] !== undefined) campos[c] = args[k] == null ? null : Math.max(1, Math.min(10, Math.round(Number(args[k]))));
    }
    if (args.pilaresNotas && typeof args.pilaresNotas === 'object') {
      const atual = (await qs('SELECT pilares_notas FROM aln_semanas WHERE owner_email = $1 AND inicio = $2', [owner, inicio]))[0]?.pilares_notas || {};
      for (const [id, v] of Object.entries(args.pilaresNotas)) {
        if (!UUID.test(id)) continue;
        if (v == null) delete atual[id];
        else atual[id] = Math.max(1, Math.min(10, Math.round(Number(v))));
      }
      campos.pilares_notas = JSON.stringify(atual);
    }
    if (Array.isArray(args.vitalIds)) campos.vital_ids = args.vitalIds.filter((x) => UUID.test(String(x))).slice(0, 3);
    if (Array.isArray(args.metricasExtra)) {
      campos.metricas_extra = JSON.stringify(
        args.metricasExtra.filter((e) => e && texto(e.texto)).slice(0, 20).map((e) => ({ texto: texto(e.texto, 200), feito: !!e.feito }))
      );
    }
    if (Array.isArray(args.checklistItens)) {
      campos.checklist_itens = JSON.stringify(args.checklistItens);
    }
    if (Array.isArray(args.reviewItens)) {
      campos.review_itens = JSON.stringify(args.reviewItens);
    }
    await upsert(owner, inicio, campos);
    return { success: true };
  },

  'alinhamento:marcarChecklistSemana': async (req, args) => {
    const owner = await dono(req);
    const inicio = segundaDe(optionalDate(args?.inicio, 'Semana') || todayStr());
    if (!CHAVES_CHECK.includes(args?.chave)) throw httpError('Item inválido.');
    await q(
      `INSERT INTO aln_semanas (owner_email, inicio, checklist) VALUES ($1, $2, CASE WHEN $4 THEN ARRAY[$3]::text[] ELSE '{}'::text[] END)
       ON CONFLICT (owner_email, inicio) DO UPDATE SET checklist = CASE WHEN $4
         THEN (SELECT ARRAY(SELECT DISTINCT unnest(aln_semanas.checklist || ARRAY[$3]::text[]))) ELSE array_remove(aln_semanas.checklist, $3) END,
         updated_at = NOW()`,
      [owner, inicio, args.chave, args.feito !== false]
    );
    return { success: true };
  },

  // Toggle interativo de dia em hábito ou anti-hábito na semana
  'alinhamento:toggleCheckinHabitoDia': async (req, args) => {
    const owner = await dono(req);
    const dia = optionalDate(args?.dia, 'Dia') || todayStr();
    if (!args?.habitoId) throw httpError('ID do hábito obrigatório.');
    const feito = args.feito !== false;
    if (feito) {
      await q(
        `INSERT INTO aln_task_checkins (task_id, owner_email, dia, minutos, mini)
         VALUES ($1, $2, $3, 0, FALSE)
         ON CONFLICT (task_id, dia) DO NOTHING`,
        [args.habitoId, owner, dia]
      );
    } else {
      await q(
        `DELETE FROM aln_task_checkins WHERE task_id = $1 AND owner_email = $2 AND dia = $3::date`,
        [args.habitoId, owner, dia]
      );
    }
    return { success: true, feito };
  },

  // Toggle interativo de item no Checklist da semana
  'alinhamento:toggleChecklistItem': async (req, args) => {
    const owner = await dono(req);
    const inicio = segundaDe(optionalDate(args?.inicio, 'Semana') || todayStr());
    const row = (await qs('SELECT checklist_itens, limpar_casa, mercado, lavar_roupa, revisao_semana, concluida_em FROM aln_semanas WHERE owner_email = $1 AND inicio = $2', [owner, inicio]))[0];
    let itens = Array.isArray(row?.checklist_itens) && row.checklist_itens.length
      ? row.checklist_itens
      : [
          { id: 'chk_1', texto: 'Limpar', diaSemana: 'Dom', emoji: '🏡', feito: !!row?.limpar_casa },
          { id: 'chk_2', texto: 'Lavar', diaSemana: 'Sex', emoji: '🧺', feito: !!row?.lavar_roupa },
          { id: 'chk_3', texto: 'Mercado', diaSemana: 'Sex', emoji: '🛒', feito: !!row?.mercado },
          { id: 'chk_4', texto: 'Limpar', diaSemana: 'Sáb', emoji: '🏡', feito: false },
          { id: 'chk_5', texto: 'Revisão', diaSemana: 'Sáb', emoji: '📅', feito: !!(row?.revisao_semana || row?.concluida_em) },
        ];
    itens = itens.map((it) => (it.id === args.itemId ? { ...it, feito: args.feito !== false } : it));
    await upsert(owner, inicio, { checklist_itens: JSON.stringify(itens) });
    return { success: true, itens };
  },

  // Adicionar item ao Checklist ou Review da Semana (+ New)
  'alinhamento:adicionarItemSemana': async (req, args) => {
    const owner = await dono(req);
    const inicio = segundaDe(optionalDate(args?.inicio, 'Semana') || todayStr());
    const tipo = args?.tipo === 'review' ? 'review_itens' : 'checklist_itens';
    const row = (await qs(`SELECT ${tipo} FROM aln_semanas WHERE owner_email = $1 AND inicio = $2`, [owner, inicio]))[0];
    let lista = Array.isArray(row?.[tipo]) ? [...row[tipo]] : [];
    const novo = {
      id: `it_${Date.now()}`,
      texto: texto(args?.item?.texto || 'Novo item'),
      emoji: args?.item?.emoji || (tipo === 'review' ? '💎' : '📝'),
      diaSemana: args?.item?.diaSemana || null,
      feito: false,
    };
    lista.push(novo);
    await upsert(owner, inicio, { [tipo]: JSON.stringify(lista) });
    return { success: true, novo, lista };
  },

  // Planejamento concluído: fecha a semana e cria a próxima com o foco (data = último dia da próxima semana).
  'alinhamento:concluirSemanaRegistro': async (req, args) => {
    const owner = await dono(req);
    const inicio = segundaDe(optionalDate(args?.inicio, 'Semana') || todayStr());
    await upsert(owner, inicio, { concluida_em: new Date().toISOString() });
    const proxima = addDaysStr(inicio, 7);
    await q(
      `INSERT INTO aln_semanas (owner_email, inicio, foco_semana) VALUES ($1, $2, $3)
       ON CONFLICT (owner_email, inicio) DO UPDATE SET foco_semana = COALESCE(EXCLUDED.foco_semana, aln_semanas.foco_semana), updated_at = NOW()`,
      [owner, proxima, texto(args.focoProxima)]
    );
    return { proxima, data: addDaysStr(proxima, 6) };
  },
};
