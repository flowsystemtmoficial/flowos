// ============================================================
// alinhamento_dias_routes.js — Triforce: Dias do Ciclo 📅
//   O registro diário dentro do ciclo de 12 semanas: mente, sono, saúde (água, alimentação, treino),
//   rituais (meditação, leitura, pesquisa, visualização), produtividade, conquistas, gratidão e revisão.
//   Status, scores, horas de sono, ciclos do sono, litros, tempos e a vida do avatar são calculados.
//   Sono e treino também alimentam aln_energy_checkins (saúde da Pirâmide).
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { httpError, requireOwner, optionalDate, todayStr } from './alinhamento_routes.js';
import { addDaysStr, sequenciaDias } from './alinhamento_identidade_routes.js';
import { refeicoesDoDia, refeicoesPorDia } from './alinhamento_cardapio_routes.js';
import { corridasPorDia } from './alinhamento_corridas_routes.js';
import { fotosGratidao } from './alinhamento_gratidao_routes.js';

function comCorridas(row, c) {
  if (!row || !c) return row;
  return {
    ...row,
    treinar: row.treinar ?? true,
    treino_min: row.treino_min ?? c.minutos,
    treinos: row.treinos ?? `🏃 ${c.n} corrida(s) · ${c.km} km`,
  };
}

// Campos manuais têm prioridade; sem eles, usa as refeições marcadas no dia.
function comRefeicoes(row, auto) {
  if (!row || !auto) return row;
  return {
    ...row,
    refeicoes: row.refeicoes ?? auto.n,
    refeicoes_saudaveis: row.refeicoes_saudaveis ?? auto.saudaveis,
    total_kcal: row.total_kcal ?? auto.kcal,
  };
}

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const clamp = (n) => Math.max(0, Math.min(100, Math.round(n)));
const DIAS_SEMANA = ['Segunda', 'Terça', 'Quarta', 'Quinta', 'Sexta', 'Sábado', 'Domingo'];
export const TIPOS_REVISAO = ['diaria', 'semanal', 'mensal', 'ciclo'];
const RITUAIS = ['treinar', 'leitura', 'meditar', 'pesquisar', 'visualizacao', 'dieta'];
const METAS_PADRAO = { metaAguaL: 3, garrafaMl: 500, metaKcal: 2200, metaSonoH: 8, metaProdutivoMin: 240 };

// Campos editáveis: chave da API → [coluna, tipo, opções].
const CAMPOS = {
  comoMeSinto: ['como_me_sinto', 'int', { min: 1, max: 5 }],
  mindset: ['mindset', 'text'],
  focoSemana: ['foco_semana', 'text'],
  disciplina: ['disciplina', 'int', { min: 1, max: 5 }],
  produtividade: ['produtividade', 'int', { min: 1, max: 5 }],
  horaDormi: ['hora_dormi', 'hora'],
  horaAcordei: ['hora_acordei', 'hora'],
  minutosSonoManual: ['minutos_sono_manual', 'int', { min: 0, max: 1440 }],
  observacoesSono: ['observacoes_sono', 'text'],
  sonho: ['sonho', 'text'],
  garrafas: ['garrafas', 'int', { min: 0, max: 40 }],
  refeicoes: ['refeicoes', 'int', { min: 0, max: 12 }],
  refeicoesSaudaveis: ['refeicoes_saudaveis', 'int', { min: 0, max: 12 }],
  totalKcal: ['total_kcal', 'int', { min: 0, max: 20000 }],
  dieta: ['dieta', 'bool'],
  treinar: ['treinar', 'bool'],
  treinos: ['treinos', 'text'],
  treinoMin: ['treino_min', 'int', { min: 0, max: 1440 }],
  meditacaoManha: ['meditacao_manha', 'bool'],
  meditacaoNoite: ['meditacao_noite', 'bool'],
  meditacaoMin: ['meditacao_min', 'int', { min: 0, max: 1440 }],
  leitura: ['leitura', 'bool'],
  leituraMin: ['leitura_min', 'int', { min: 0, max: 1440 }],
  pesquisar: ['pesquisar', 'bool'],
  visualizacao: ['visualizacao', 'bool'],
  tempoProdutivoManual: ['tempo_produtivo_manual', 'int', { min: 0, max: 1440 }],
  conquistaDia: ['conquista_dia', 'text'],
  conquistaId: ['conquista_id', 'ref'],
  gratidao: ['gratidao', 'text'],
  tipoRevisao: ['tipo_revisao', 'enum', { values: TIPOS_REVISAO }],
  revisao: ['revisao', 'text'],
  notasMausHabitos: ['notas_maus_habitos', 'text'],
};
const COLS = Object.values(CAMPOS).map(([c]) => c);

function valor(tipo, raw, opt = {}) {
  if (raw === undefined) return undefined;
  if (raw === null || raw === '') return null;
  switch (tipo) {
    case 'text':
      return String(raw).trim() || null;
    case 'int': {
      const n = Math.round(Number(raw));
      if (!Number.isFinite(n)) throw httpError('Número inválido.');
      return Math.max(opt.min ?? 0, Math.min(opt.max ?? n, n));
    }
    case 'bool':
      return !!raw;
    case 'hora':
      if (!/^([01]\d|2[0-3]):[0-5]\d$/.test(String(raw))) throw httpError('Hora inválida (use HH:MM).');
      return String(raw);
    case 'enum':
      if (!opt.values.includes(raw)) throw httpError('Valor inválido.');
      return raw;
    case 'ref':
      return String(raw);
    default:
      return raw;
  }
}

async function metas(owner) {
  const r = (
    await q(
      `SELECT meta_agua_l::float8 AS meta_agua_l, garrafa_ml, meta_kcal, meta_sono_h::float8 AS meta_sono_h, meta_produtivo_min
         FROM aln_user_settings WHERE owner_email = $1`,
      [owner]
    )
  )[0] || {};
  return {
    metaAguaL: r.meta_agua_l ?? METAS_PADRAO.metaAguaL,
    garrafaMl: r.garrafa_ml ?? METAS_PADRAO.garrafaMl,
    metaKcal: r.meta_kcal ?? METAS_PADRAO.metaKcal,
    metaSonoH: r.meta_sono_h ?? METAS_PADRAO.metaSonoH,
    metaProdutivoMin: r.meta_produtivo_min ?? METAS_PADRAO.metaProdutivoMin,
  };
}

const minutosDe = (h) => {
  const [a, b] = h.split(':').map(Number);
  return a * 60 + b;
};
const dowDe = (dia) => {
  const [y, m, d] = dia.split('-').map(Number);
  return (new Date(Date.UTC(y, m - 1, d)).getUTCDay() + 6) % 7;
};
const semaforo = (pct) => (pct == null ? '⚪' : pct >= 90 ? '🟢' : pct >= 60 ? '🟡' : '🔴');

// Execução do dia: hábitos programados × cumpridos e minutos executados (tarefas + hábitos).
async function execucaoDosDias(owner, de, ate) {
  const [habitos, cks, tarefas] = await Promise.all([
    q(`SELECT id, dias_fixos, frequencia_semanal, created_at::date::text AS criado FROM aln_tasks
        WHERE owner_email = $1 AND diaria AND ativo IS NOT FALSE`, [owner]),
    q(`SELECT task_id, dia::text AS dia, minutos FROM aln_task_checkins WHERE owner_email = $1 AND dia BETWEEN $2::date AND $3::date`, [
      owner,
      de,
      ate,
    ]),
    q(
      `SELECT feita_em::text AS dia, COALESCE(SUM(minutos), 0)::int AS minutos, COUNT(*)::int AS n,
              COUNT(*) FILTER (WHERE vital)::int AS vitais
         FROM aln_tasks WHERE owner_email = $1 AND NOT diaria AND feita_em BETWEEN $2::date AND $3::date GROUP BY feita_em`,
      [owner, de, ate]
    ),
  ]);
  const out = new Map();
  for (let d = de; d <= ate; d = addDaysStr(d, 1)) {
    const dow = dowDe(d);
    const programados = habitos.filter((h) => {
      if (h.criado > d) return false;
      const fixos = String(h.dias_fixos || '').split(',').filter(Boolean).map(Number);
      return fixos.length ? fixos.includes(dow) : !h.frequencia_semanal || h.frequencia_semanal >= 7;
    });
    const doDia = cks.filter((c) => c.dia === d);
    const t = tarefas.find((x) => x.dia === d);
    out.set(d, {
      habitosProgramados: programados.length,
      habitosFeitos: doDia.length,
      minutosExecutados: doDia.reduce((a, c) => a + (c.minutos || 0), 0) + (t?.minutos || 0),
      tarefasFeitas: t?.n || 0,
      vitaisFeitas: t?.vitais || 0,
    });
  }
  return out;
}

// Todos os campos calculados do dia.
function calcularDia(dia, row, exec, m, ciclo) {
  const r = row || {};
  // Sono: dormi (noite anterior) → acordei. Minutos manuais têm prioridade.
  let minutosSono = r.minutos_sono_manual ?? null;
  if (minutosSono == null && r.hora_dormi && r.hora_acordei) {
    minutosSono = (minutosDe(r.hora_acordei) - minutosDe(r.hora_dormi) + 1440) % 1440;
  }
  const horasSono = minutosSono == null ? null : Math.round((minutosSono / 60) * 10) / 10;
  const ciclosSono = minutosSono == null ? null : Math.round((minutosSono / 90) * 10) / 10;
  let statusSono = '⚪ Sem registro';
  if (horasSono != null) {
    if (horasSono >= m.metaSonoH - 0.5 && horasSono <= m.metaSonoH + 1.5) statusSono = '🟢 Sono reparador';
    else if (horasSono >= m.metaSonoH - 1.5) statusSono = '🟡 Sono curto';
    else if (horasSono > m.metaSonoH + 1.5) statusSono = '🟡 Sono em excesso';
    else statusSono = '🔴 Privação de sono';
  }
  const pctSono = horasSono == null ? null : clamp(100 - (Math.abs(horasSono - m.metaSonoH) / m.metaSonoH) * 150);

  const litros = r.garrafas == null ? null : Math.round(((r.garrafas * m.garrafaMl) / 1000) * 100) / 100;
  const pctAgua = litros == null ? null : clamp((litros / m.metaAguaL) * 100);
  const statusAgua = litros == null ? '⚪ Sem registro' : `${semaforo(pctAgua)} ${litros} L de ${m.metaAguaL} L`;

  const pctKcal = r.total_kcal == null ? null : clamp(100 - (Math.abs(r.total_kcal - m.metaKcal) / m.metaKcal) * 200);
  let statusKcal = '⚪ Sem registro';
  if (r.total_kcal != null) {
    const dif = r.total_kcal - m.metaKcal;
    statusKcal = Math.abs(dif) <= m.metaKcal * 0.1 ? '🟢 Na meta' : dif > 0 ? `🔴 +${dif} kcal acima` : `🟡 ${-dif} kcal abaixo`;
  }
  const pctRefeicoes = r.refeicoes ? clamp(((r.refeicoes_saudaveis || 0) / r.refeicoes) * 100) : null;

  const meditar = !!(r.meditacao_manha || r.meditacao_noite || (r.meditacao_min || 0) > 0);
  const rituais = {
    treinar: !!(r.treinar || (r.treino_min || 0) > 0),
    leitura: !!(r.leitura || (r.leitura_min || 0) > 0),
    meditar,
    pesquisar: !!r.pesquisar,
    visualizacao: !!r.visualizacao,
    dieta: !!r.dieta,
  };
  const rituaisFeitos = RITUAIS.filter((k) => rituais[k]).length;

  const e = exec || { habitosProgramados: 0, habitosFeitos: 0, minutosExecutados: 0, tarefasFeitas: 0, vitaisFeitas: 0 };
  const pctHabitos = e.habitosProgramados ? clamp((Math.min(e.habitosFeitos, e.habitosProgramados) / e.habitosProgramados) * 100) : null;
  const statusDisciplinaHabitos = e.habitosProgramados
    ? `${semaforo(pctHabitos)} ${Math.min(e.habitosFeitos, e.habitosProgramados)}/${e.habitosProgramados} hábitos`
    : '⚪ Nenhum hábito programado';

  // Score de ação: o que foi feito do que o dia pedia (hábitos programados + 6 rituais do dia).
  const scoreAcao = clamp(((Math.min(e.habitosFeitos, e.habitosProgramados) + rituaisFeitos) / (e.habitosProgramados + RITUAIS.length)) * 100);

  const tempoProdutivo = r.tempo_produtivo_manual ?? e.minutosExecutados;
  const pctProdutivo = clamp((tempoProdutivo / m.metaProdutivoMin) * 100);
  const statusTempoProdutivo = `${semaforo(pctProdutivo)} ${Math.floor(tempoProdutivo / 60)}h${String(tempoProdutivo % 60).padStart(2, '0')} de ${Math.round(m.metaProdutivoMin / 60)}h`;
  const tempoTotal = tempoProdutivo + (r.treino_min || 0) + (r.leitura_min || 0) + (r.meditacao_min || 0);

  const saudeParts = [pctSono, pctAgua, pctKcal ?? pctRefeicoes, rituais.treinar ? 100 : r.treinar === false ? 0 : null].filter((v) => v != null);
  const pctSaude = saudeParts.length ? clamp(saudeParts.reduce((a, b) => a + b, 0) / saudeParts.length) : null;
  const statusSaude = pctSaude == null ? '⚪ Sem registro' : `${semaforo(pctSaude)} ${pctSaude}%`;

  // Score do dia: ação 35% · saúde 25% · produtividade 20% · mente (como me sinto + disciplina) 20%.
  const mente = [r.como_me_sinto, r.disciplina, r.produtividade].filter((v) => v != null);
  const pctMente = mente.length ? clamp(((mente.reduce((a, b) => a + b, 0) / mente.length - 1) / 4) * 100) : null;
  const partes = [
    [scoreAcao, 0.35],
    [pctSaude, 0.25],
    [pctProdutivo, 0.2],
    [pctMente, 0.2],
  ].filter(([v]) => v != null);
  const peso = partes.reduce((a, [, w]) => a + w, 0);
  const scoreDia = row ? clamp(partes.reduce((a, [v, w]) => a + v * w, 0) / (peso || 1)) : null;

  const dow = dowDe(dia);
  const semanaCiclo = ciclo ? Math.floor((Date.parse(dia) - Date.parse(ciclo.inicio)) / (7 * 86400000)) + 1 : null;
  return {
    dia,
    diaSemana: DIAS_SEMANA[dow],
    semana: semanaCiclo != null && semanaCiclo >= 1 && semanaCiclo <= 13 ? semanaCiclo : null,
    cicloId: ciclo?.id || null,
    cicloTitulo: ciclo?.titulo || null,
    registrado: !!row,
    minutosSono,
    horasSono,
    ciclosSono,
    statusSono,
    litros,
    statusAgua,
    statusKcal,
    meditar,
    rituais,
    habitosProgramados: e.habitosProgramados,
    habitosFeitos: Math.min(e.habitosFeitos, e.habitosProgramados || e.habitosFeitos),
    tarefasFeitas: e.tarefasFeitas,
    vitaisFeitas: e.vitaisFeitas,
    statusDisciplinaHabitos,
    scoreAcao,
    tempoProdutivo,
    tempoProdutivoAuto: e.minutosExecutados,
    statusTempoProdutivo,
    tempoTotal,
    statusSaude,
    scoreDia,
  };
}

function rowOut(row) {
  if (!row) return {};
  const o = toConvex(row);
  delete o._id;
  return o;
}

async function cicloDoDia(owner, dia) {
  return (
    await q(
      `SELECT id, titulo, inicio::text AS inicio, fim::text AS fim FROM aln_ciclos
        WHERE owner_email = $1 AND inicio <= $2::date AND fim >= $2::date ORDER BY inicio DESC LIMIT 1`,
      [owner, dia]
    )
  )[0] || null;
}

const SELECT_DIA = `SELECT dia::text AS dia, ${COLS.join(', ')} FROM aln_dias`;

// Vida do avatar: média do score dos últimos 7 dias registrados (até o dia).
async function vidaAvatar(owner, dia, m) {
  const de = addDaysStr(dia, -6);
  const [rows, exec] = await Promise.all([
    q(`${SELECT_DIA} WHERE owner_email = $1 AND dia BETWEEN $2::date AND $3::date`, [owner, de, dia]),
    execucaoDosDias(owner, de, dia),
  ]);
  const scores = rows.map((r) => calcularDia(r.dia, r, exec.get(r.dia), m, null).scoreDia).filter((v) => v != null);
  if (!scores.length) return null;
  return clamp(scores.reduce((a, b) => a + b, 0) / scores.length);
}

export const alinhamentoDiasQueries = {
  // Um dia (registrado ou não): campos, calculados, vida do avatar, foco da semana sugerido e conquistas.
  'alinhamento:getDia': async (req, args) => {
    const owner = await requireOwner(req);
    const dia = optionalDate(args?.dia, 'Dia') || todayStr();
    const m = await metas(owner);
    const [rows, exec, ciclo, conquistas, focoSemana, vida] = await Promise.all([
      q(`${SELECT_DIA} WHERE owner_email = $1 AND dia = $2::date`, [owner, dia]),
      execucaoDosDias(owner, dia, dia),
      cicloDoDia(owner, dia),
      q(
        `SELECT id, titulo, tipo, data::text AS data FROM aln_achievements WHERE owner_email = $1
          ORDER BY (data = $2::date) DESC, data DESC NULLS LAST, created_at DESC LIMIT 12`,
        [owner, dia]
      ),
      q(
        `SELECT COALESCE(foco_semana, resultado) AS foco_semana FROM aln_semanas WHERE owner_email = $1
            AND inicio = ($2::date - ((EXTRACT(ISODOW FROM $2::date)::int) - 1))`,
        [owner, dia]
      ),
      vidaAvatar(owner, dia, m),
    ]);
    const refDia = await refeicoesDoDia(owner, dia).catch(() => ({ refeicoes: [], auto: null }));
    const corr = (await corridasPorDia(owner, dia, dia).catch(() => new Map())).get(dia) || null;
    // Diário de Gratidão: as gratidões e quais foram marcadas neste dia.
    const gratidoes = await q(
      `SELECT g.id, g.titulo, g.icone, (gd.dia IS NOT NULL) AS marcado FROM aln_gratidao g
         LEFT JOIN aln_gratidao_dias gd ON gd.gratidao_id = g.id AND gd.dia = $2::date
        WHERE g.owner_email = $1 ORDER BY marcado DESC, g.created_at`,
      [owner, dia]
    );
    const fotosGrat = await fotosGratidao(req, owner).catch(() => ({}));

    // Maus Hábitos / Anti-Hábitos (resistido no dia e streak de dias limpos)
    const mausHabitosRows = await q(
      `SELECT id, titulo, como_evitar, gatilho_recaida, created_at::date::text AS criado
         FROM aln_tasks
        WHERE owner_email = $1 AND diaria AND mau_habito AND ativo IS NOT FALSE
        ORDER BY created_at`,
      [owner]
    );
    const habIds = mausHabitosRows.map((h) => h.id);
    const cksMaus = habIds.length
      ? await q(
          `SELECT task_id, dia::text AS dia FROM aln_task_checkins
            WHERE owner_email = $1 AND task_id = ANY($2::uuid[]) AND dia <= $3::date`,
          [owner, habIds, dia]
        )
      : [];
    const mausHabitosDia = mausHabitosRows.map((h) => {
      const diasHab = cksMaus.filter((c) => c.task_id === h.id).map((c) => c.dia);
      return {
        _id: h.id,
        id: h.id,
        titulo: h.titulo,
        comoEvitar: h.como_evitar || null,
        gatilhoRecaida: h.gatilho_recaida || null,
        resistido: diasHab.includes(dia),
        streakLimpo: sequenciaDias(diasHab, dia),
        totalDiasLimpos: diasHab.length,
      };
    });

    const row = rows[0] || null;
    return {
      ...rowOut(row),
      ...calcularDia(dia, comCorridas(comRefeicoes(row, refDia.auto), corr), exec.get(dia), m, ciclo),
      corridasDia: corr,
      refeicoesDia: refDia.refeicoes,
      refeicoesAuto: refDia.auto,
      vidaAvatar: vida,
      focoSemana: focoSemana[0]?.foco_semana || null,
      focoSemanaSugerido: focoSemana[0]?.foco_semana || null,
      conquistas: conquistas.map(toConvex),
      gratidoes: gratidoes.map((g) => ({ ...toConvex(g), fotos: (fotosGrat[g.id] || []).map((f) => f.url) })),
      mausHabitosDia,
      metas: m,
      hoje: todayStr(),
    };
  },

  // Dias de um ciclo (ou intervalo): registros + calculados + resumo por semana.
  'alinhamento:listDias': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    let ciclo = null;
    if (args?.cicloId) {
      ciclo = (
        await q('SELECT id, titulo, inicio::text AS inicio, fim::text AS fim FROM aln_ciclos WHERE id = $1 AND owner_email = $2', [
          args.cicloId,
          owner,
        ])
      )[0];
      if (!ciclo) throw httpError('Ciclo não encontrado.', 404);
    } else {
      ciclo = await cicloDoDia(owner, today);
    }
    const de = optionalDate(args?.de, 'Início') || ciclo?.inicio || addDaysStr(today, -27);
    let ate = optionalDate(args?.ate, 'Fim') || ciclo?.fim || today;
    if (ate > today) ate = today;
    const m = await metas(owner);
    if (de > ate) return { ciclo, metas: m, dias: [], semanas: [] };
    const [rows, exec, refs, corrs] = await Promise.all([
      q(`${SELECT_DIA} WHERE owner_email = $1 AND dia BETWEEN $2::date AND $3::date ORDER BY dia DESC`, [owner, de, ate]),
      execucaoDosDias(owner, de, ate),
      refeicoesPorDia(owner, de, ate).catch(() => new Map()),
      corridasPorDia(owner, de, ate).catch(() => new Map()),
    ]);
    const porDia = new Map(rows.map((r) => [r.dia, r]));
    const dias = [];
    for (let d = ate; d >= de; d = addDaysStr(d, -1)) {
      const row = porDia.get(d) || null;
      dias.push({ ...rowOut(row), ...calcularDia(d, comCorridas(comRefeicoes(row, refs.get(d)), corrs.get(d)), exec.get(d), m, ciclo) });
    }
    const semanas = new Map();
    for (const d of dias.filter((x) => x.registrado)) {
      const k = d.semana ?? 0;
      if (!semanas.has(k)) semanas.set(k, []);
      semanas.get(k).push(d);
    }
    const media = (l, f) => {
      const v = l.map(f).filter((x) => x != null);
      return v.length ? Math.round((v.reduce((a, b) => a + b, 0) / v.length) * 10) / 10 : null;
    };
    return {
      ciclo,
      metas: m,
      dias,
      semanas: [...semanas.entries()]
        .sort((a, b) => b[0] - a[0])
        .map(([semana, l]) => ({
          semana: semana || null,
          registrados: l.length,
          scoreDia: media(l, (x) => x.scoreDia),
          scoreAcao: media(l, (x) => x.scoreAcao),
          horasSono: media(l, (x) => x.horasSono),
          litros: media(l, (x) => x.litros),
          tempoProdutivo: media(l, (x) => x.tempoProdutivo),
          foco: l.find((x) => x.focoSemana)?.focoSemana || null,
        })),
    };
  },
};

export const alinhamentoDiasMutations = {
  // { dia, ...campos } — salva só os campos enviados.
  'alinhamento:salvarDia': async (req, args) => {
    const owner = await requireOwner(req);
    const dia = optionalDate(args.dia, 'Dia') || todayStr();
    if (dia > todayStr()) throw httpError('Não dá para registrar um dia que ainda não chegou.');
    const vals = {};
    for (const [k, [col, tipo, opt]] of Object.entries(CAMPOS)) {
      const v = valor(tipo, args[k], opt);
      if (v !== undefined) vals[col] = v;
    }
    if (vals.conquista_id) {
      const c = await q('SELECT id FROM aln_achievements WHERE id = $1 AND owner_email = $2', [vals.conquista_id, owner]);
      if (!c[0]) throw httpError('Conquista não encontrada.', 404);
    }
    const cols = Object.keys(vals);
    if (!cols.length) throw httpError('Nada para salvar.');
    await q(
      `INSERT INTO aln_dias (owner_email, dia, ${cols.join(', ')}) VALUES ($1, $2, ${cols.map((_, i) => `$${i + 3}`).join(', ')})
       ON CONFLICT (owner_email, dia) DO UPDATE SET ${cols.map((c) => `${c} = EXCLUDED.${c}`).join(', ')}, updated_at = NOW()`,
      [owner, dia, ...cols.map((c) => vals[c])]
    );
    // Sono, treino e "como me sinto" alimentam o check-in de energia (saúde da Pirâmide).
    const row = (await q(`${SELECT_DIA} WHERE owner_email = $1 AND dia = $2::date`, [owner, dia]))[0];
    const calc = calcularDia(dia, row, null, await metas(owner), null);
    if (row.como_me_sinto != null || calc.horasSono != null || row.treino_min != null) {
      await q(
        `INSERT INTO aln_energy_checkins (owner_email, dia, nivel, sono_horas, exercicio_min)
         VALUES ($1, $2, $3, $4, $5)
         ON CONFLICT (owner_email, dia) DO UPDATE SET
           nivel = COALESCE($6, aln_energy_checkins.nivel),
           sono_horas = COALESCE(EXCLUDED.sono_horas, aln_energy_checkins.sono_horas),
           exercicio_min = COALESCE(EXCLUDED.exercicio_min, aln_energy_checkins.exercicio_min)`,
        [owner, dia, row.como_me_sinto ?? 3, calc.horasSono, row.treino_min ?? null, row.como_me_sinto ?? null]
      );
    }
    return { success: true };
  },

  // Metas do dia: { metaAguaL, garrafaMl, metaKcal, metaSonoH, metaProdutivoMin }.
  'alinhamento:salvarMetasDia': async (req, args) => {
    const owner = await requireOwner(req);
    const n = (v, min, max) => (v == null || v === '' ? null : Math.max(min, Math.min(max, Number(v))));
    await q(
      `INSERT INTO aln_user_settings (owner_email, meta_agua_l, garrafa_ml, meta_kcal, meta_sono_h, meta_produtivo_min)
       VALUES ($1, $2, $3, $4, $5, $6)
       ON CONFLICT (owner_email) DO UPDATE SET meta_agua_l = EXCLUDED.meta_agua_l, garrafa_ml = EXCLUDED.garrafa_ml,
         meta_kcal = EXCLUDED.meta_kcal, meta_sono_h = EXCLUDED.meta_sono_h, meta_produtivo_min = EXCLUDED.meta_produtivo_min`,
      [
        owner,
        n(args.metaAguaL, 0.5, 10),
        n(args.garrafaMl, 100, 3000) == null ? null : Math.round(n(args.garrafaMl, 100, 3000)),
        n(args.metaKcal, 800, 8000) == null ? null : Math.round(n(args.metaKcal, 800, 8000)),
        n(args.metaSonoH, 4, 12),
        n(args.metaProdutivoMin, 30, 960) == null ? null : Math.round(n(args.metaProdutivoMin, 30, 960)),
      ]
    );
    return { success: true };
  },

  // Marca/desmarca vitória diária contra mau hábito (resistido = dia limpo).
  'alinhamento:toggleMauHabitoDia': async (req, args) => {
    const owner = await requireOwner(req);
    const dia = optionalDate(args?.dia, 'Dia') || todayStr();
    if (!args?.habitoId) throw httpError('ID do hábito obrigatório.');
    const resistido = args.resistido !== false;
    if (resistido) {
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
    return { success: true, resistido };
  },
};
