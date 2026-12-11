// ============================================================
// alinhamento_corridas_routes.js — Triforce: Corridas 🏃
//   Data, tipo, período, tempo, distância, velocidade (0–5), notas, esforço físico/mental e,
//   no intervalado: descanso, distância do tiro, nº de tiros.
//   Calculado: pace (min/km), km/h, RP (recorde pessoal por faixa), run status, status de esforço,
//   total de tiros (km) e status do intervalado. Corridas também preenchem o treino do Dia.
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { todayStr, httpError, requireOwner, optionalDate } from './alinhamento_routes.js';
import { addDaysStr } from './alinhamento_identidade_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const texto = (v) => String(v ?? '').trim() || null;
const r2 = (n) => Math.round(n * 100) / 100;

export const TIPOS_CORRIDA = ['leve', 'rodagem', 'longao', 'tempo_run', 'intervalado', 'fartlek', 'regenerativo', 'subida', 'prova', 'esteira'];
export const PERIODOS = ['madrugada', 'manha', 'tarde', 'noite'];
// Faixas para o recorde pessoal (km).
const FAIXAS = [
  ['5K', 4.5, 7],
  ['10K', 9.5, 15],
  ['21K', 20.5, 30],
  ['42K', 41.5, 999],
];

export function fmtPace(minKm) {
  if (minKm == null || !Number.isFinite(minKm)) return null;
  let m = Math.floor(minKm);
  let s = Math.round((minKm - m) * 60);
  if (s === 60) {
    m += 1;
    s = 0;
  }
  return `${m}:${String(s).padStart(2, '0')}`;
}

// "1:30" ou "90" → segundos.
function segundosDe(raw) {
  if (raw == null || raw === '') return null;
  const s = String(raw).trim();
  if (/^\d+:\d{1,2}$/.test(s)) {
    const [m, ss] = s.split(':').map(Number);
    if (ss >= 60) throw httpError('Descanso inválido (use min:s).');
    return m * 60 + ss;
  }
  const n = Math.round(Number(s.replace(',', '.')));
  if (!Number.isFinite(n) || n < 0) throw httpError('Descanso inválido (use min:s).');
  return n;
}
const fmtMinSeg = (seg) => (seg == null ? null : `${Math.floor(seg / 60)}:${String(seg % 60).padStart(2, '0')}`);

function statusEsforco(fisico, mental, tipo) {
  const v = [fisico, mental].filter((x) => x != null);
  if (!v.length) return '⚪ Sem registro';
  const m = v.reduce((a, b) => a + b, 0) / v.length;
  let s = m >= 8.5 ? '🔴 Máximo' : m >= 7 ? '🟠 Intenso' : m >= 4.5 ? '🟡 Moderado' : '🟢 Leve';
  if ((tipo === 'regenerativo' || tipo === 'leve') && m >= 6) s += ' · ⚠️ intenso demais para um treino leve';
  if ((tipo === 'intervalado' || tipo === 'prova') && m < 4) s += ' · poderia ter puxado mais';
  if (fisico != null && mental != null && mental - fisico >= 3) s += ' · 🧠 desgaste mental acima do físico';
  return s;
}

function statusIntervalado(c, totalTirosKm) {
  if (c.tipo !== 'intervalado' && !c.numero_tiros) return null;
  if (!c.numero_tiros || !c.distancia_tiro_m) return '⚪ Informe nº de tiros e distância';
  const parts = [`${c.numero_tiros}× ${c.distancia_tiro_m} m = ${totalTirosKm} km`];
  const pctVolume = c.distancia_km ? Math.round((totalTirosKm / Number(c.distancia_km)) * 100) : null;
  if (pctVolume != null) parts.push(`${pctVolume}% do volume em tiros`);
  if (c.descanso_seg != null) {
    // Densidade: descanso por 100 m de tiro.
    const porCem = c.descanso_seg / (c.distancia_tiro_m / 100);
    parts.push(porCem <= 15 ? '🔥 denso (pouco descanso)' : porCem <= 30 ? '🟢 equilibrado' : '🧘 descanso longo');
  }
  if (totalTirosKm >= 5) parts.unshift('💪 Volume alto');
  else if (totalTirosKm >= 2.5) parts.unshift('⚡ Volume moderado');
  else parts.unshift('🌱 Volume baixo');
  return parts.join(' · ');
}

// Enriquecimento: pace, km/h, RP, run status, esforço e intervalado.
function enriquecer(lista) {
  const ordenada = [...lista].sort((a, b) => (a.dia === b.dia ? String(a.created_at).localeCompare(String(b.created_at)) : a.dia.localeCompare(b.dia)));
  const melhorPorFaixa = new Map();
  let maiorDist = 0;
  const historicoPorTipo = new Map();
  const out = new Map();
  for (const c of ordenada) {
    const tempo = Number(c.tempo_min) || null;
    const dist = Number(c.distancia_km) || null;
    const pace = tempo && dist ? tempo / dist : null;
    const kmh = tempo && dist ? r2(dist / (tempo / 60)) : null;
    const recordes = [];
    if (pace != null) {
      for (const [faixa, min, max] of FAIXAS) {
        if (dist >= min && dist < max) {
          const atual = melhorPorFaixa.get(faixa);
          if (atual == null || pace < atual) {
            recordes.push(`RP ${faixa}`);
            melhorPorFaixa.set(faixa, pace);
          }
        }
      }
    }
    if (dist && dist > maiorDist) {
      if (maiorDist > 0) recordes.push('RP distância');
      maiorDist = dist;
    }
    // Run status: pace frente à média das últimas 10 do mesmo tipo.
    const hist = historicoPorTipo.get(c.tipo) || [];
    let runStatus = '⚪ Primeira deste tipo';
    if (pace == null) runStatus = '⚪ Sem tempo/distância';
    else if (hist.length) {
      const media = hist.reduce((a, b) => a + b, 0) / hist.length;
      const dif = (media - pace) / media;
      runStatus =
        dif >= 0.05
          ? `🚀 Mais rápida que a média (${fmtPace(media)}/km)`
          : dif <= -0.05
            ? `🐢 Mais lenta que a média (${fmtPace(media)}/km)`
            : `🟢 Na média (${fmtPace(media)}/km)`;
    }
    if (pace != null) historicoPorTipo.set(c.tipo, [...hist, pace].slice(-10));
    const totalTirosKm = c.numero_tiros && c.distancia_tiro_m ? r2((c.numero_tiros * c.distancia_tiro_m) / 1000) : null;
    out.set(c.id, {
      ...toConvex(c),
      tempoMin: tempo,
      distanciaKm: dist,
      pace: r2(pace ?? NaN) || null,
      paceFmt: fmtPace(pace),
      kmh,
      rp: recordes.length > 0,
      recordes,
      runStatus,
      statusEsforco: statusEsforco(c.esforco_fisico, c.esforco_mental, c.tipo),
      descanso: fmtMinSeg(c.descanso_seg),
      totalTirosKm,
      statusIntervalado: statusIntervalado(c, totalTirosKm),
    });
  }
  return lista.map((c) => out.get(c.id));
}

const COLS = `id, dia::text AS dia, tipo, periodo, tempo_min::float8 AS tempo_min, distancia_km::float8 AS distancia_km,
  velocidade, notas, esforco_fisico, esforco_mental, descanso_seg, distancia_tiro_m, numero_tiros, created_at`;

// Por dia: { n, minutos, km } (para o treino do Dia).
export async function corridasPorDia(owner, de, ate) {
  const rows = await q(
    `SELECT dia::text AS dia, COUNT(*)::int AS n, COALESCE(SUM(tempo_min), 0)::float8 AS minutos, COALESCE(SUM(distancia_km), 0)::float8 AS km
       FROM aln_corridas WHERE owner_email = $1 AND dia BETWEEN $2::date AND $3::date GROUP BY dia`,
    [owner, de, ate]
  );
  return new Map(rows.map((r) => [r.dia, { n: r.n, minutos: Math.round(r.minutos), km: r2(r.km) }]));
}

export const alinhamentoCorridasQueries = {
  'alinhamento:listCorridas': async (req) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const rows = await q(`SELECT ${COLS} FROM aln_corridas WHERE owner_email = $1 ORDER BY dia DESC, created_at DESC`, [owner]);
    const corridas = enriquecer(rows);
    const seg = (() => {
      const dow = (new Date(Date.parse(today)).getUTCDay() + 6) % 7;
      return addDaysStr(today, -dow);
    })();
    const soma = (l) => r2(l.reduce((a, c) => a + (c.distanciaKm || 0), 0));
    const ult30 = corridas.filter((c) => c.dia >= addDaysStr(today, -29) && c.pace);
    const paceMedio = ult30.length
      ? ult30.reduce((a, c) => a + (c.tempoMin || 0), 0) / Math.max(0.01, ult30.reduce((a, c) => a + (c.distanciaKm || 0), 0))
      : null;
    const recordes = [];
    for (const [faixa, min, max] of FAIXAS) {
      const daFaixa = corridas.filter((c) => c.pace && c.distanciaKm >= min && c.distanciaKm < max).sort((a, b) => a.pace - b.pace)[0];
      if (daFaixa) recordes.push({ faixa, pace: daFaixa.paceFmt, tempoMin: daFaixa.tempoMin, distanciaKm: daFaixa.distanciaKm, dia: daFaixa.dia, _id: daFaixa._id });
    }
    const maisLonga = [...corridas].sort((a, b) => (b.distanciaKm || 0) - (a.distanciaKm || 0))[0];
    return {
      corridas,
      resumo: {
        total: corridas.length,
        kmTotal: soma(corridas),
        kmSemana: soma(corridas.filter((c) => c.dia >= seg)),
        kmMes: soma(corridas.filter((c) => c.dia.slice(0, 7) === today.slice(0, 7))),
        corridasSemana: corridas.filter((c) => c.dia >= seg).length,
        paceMedio30: fmtPace(paceMedio),
        maisLonga: maisLonga?.distanciaKm ? { distanciaKm: maisLonga.distanciaKm, dia: maisLonga.dia, _id: maisLonga._id } : null,
        recordes,
      },
    };
  },
};

export const alinhamentoCorridasMutations = {
  // { id?, dia, tipo, periodo?, tempoMin, distanciaKm, velocidade?, notas?, esforcoFisico?, esforcoMental?,
  //   descanso? ("min:s"), distanciaTiroM?, numeroTiros? }
  'alinhamento:salvarCorrida': async (req, args) => {
    const owner = await requireOwner(req);
    const dia = optionalDate(args.dia, 'Data') || todayStr();
    if (dia > todayStr()) throw httpError('Essa data ainda não chegou.');
    const tipo = TIPOS_CORRIDA.includes(args.tipo) ? args.tipo : 'rodagem';
    const periodo = PERIODOS.includes(args.periodo) ? args.periodo : null;
    const num = (v, min, max, int = false) => {
      if (v == null || v === '') return null;
      const n = Number(String(v).replace(',', '.'));
      if (!Number.isFinite(n) || n < min || n > max) throw httpError('Número fora do intervalo.');
      return int ? Math.round(n) : r2(n);
    };
    const vals = [
      dia,
      tipo,
      periodo,
      num(args.tempoMin, 0, 1440),
      num(args.distanciaKm, 0, 500),
      num(args.velocidade, 0, 5, true),
      texto(args.notas),
      num(args.esforcoFisico, 1, 10, true),
      num(args.esforcoMental, 1, 10, true),
      segundosDe(args.descanso),
      num(args.distanciaTiroM, 0, 100000, true),
      num(args.numeroTiros, 0, 500, true),
    ];
    if (args.id) {
      const r = await q(
        `UPDATE aln_corridas SET dia = $1, tipo = $2, periodo = $3, tempo_min = $4, distancia_km = $5, velocidade = $6, notas = $7,
           esforco_fisico = $8, esforco_mental = $9, descanso_seg = $10, distancia_tiro_m = $11, numero_tiros = $12
         WHERE id = $13 AND owner_email = $14 RETURNING id`,
        [...vals, args.id, owner]
      );
      if (!r[0]) throw httpError('Corrida não encontrada.', 404);
      return { id: r[0].id };
    }
    const r = await q(
      `INSERT INTO aln_corridas (owner_email, dia, tipo, periodo, tempo_min, distancia_km, velocidade, notas, esforco_fisico,
         esforco_mental, descanso_seg, distancia_tiro_m, numero_tiros)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13) RETURNING id`,
      [owner, ...vals]
    );
    return { id: r[0].id };
  },

  'alinhamento:excluirCorrida': async (req, args) => {
    const owner = await requireOwner(req);
    await q('DELETE FROM aln_corridas WHERE id = $1 AND owner_email = $2', [args.id, owner]);
    return { success: true };
  },
};
