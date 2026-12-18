// ============================================================
// alinhamento_sono_estrategico.js — análise pura do sono (sem banco) para a tela "Santuário do Sono".
//   Recebe os dias já calculados por `alinhamento:listDias` e devolve: Sleep Score, dívida acumulada,
//   média móvel, padrão semanal, correlação sono × performance, histograma de ciclos e horário ideal de deitar.
// ============================================================

const clamp = (n, a = 0, b = 100) => Math.max(a, Math.min(b, n));
const r1 = (n) => Math.round(n * 10) / 10;
const media = (l) => (l.length ? l.reduce((a, b) => a + b, 0) / l.length : null);
const desvio = (l) => {
  if (l.length < 2) return null;
  const m = media(l);
  return Math.sqrt(l.reduce((a, x) => a + (x - m) ** 2, 0) / l.length);
};

/** "HH:MM" → minutos; para dormir, madrugada (antes de 12h) conta como +24h (ex.: 01:00 → 25:00). */
export function minutosHora(h, noite = false) {
  if (!h || typeof h !== 'string' || !h.includes(':')) return null;
  const [a, b] = h.split(':').map(Number);
  if (Number.isNaN(a) || Number.isNaN(b)) return null;
  const m = a * 60 + b;
  return noite && a < 12 ? m + 1440 : m;
}

export function hhmm(min) {
  const x = ((Math.round(min) % 1440) + 1440) % 1440;
  return `${String(Math.floor(x / 60)).padStart(2, '0')}:${String(x % 60).padStart(2, '0')}`;
}

/** Sleep Score 0–100: duração (40%) · regularidade (25%) · % de noites na meta (25%) · ciclos (10%). */
export function sleepScore({ media7, meta, regularidadeMin, pctNaMeta, ciclosMedio }) {
  const partes = [];
  if (media7 != null && meta > 0) partes.push([clamp(100 - (Math.abs(media7 - meta) / meta) * 150), 0.4]);
  if (regularidadeMin != null) partes.push([clamp(100 - Math.max(0, regularidadeMin - 15) * (100 / 105)), 0.25]);
  if (pctNaMeta != null) partes.push([clamp(pctNaMeta), 0.25]);
  if (ciclosMedio != null) partes.push([clamp((ciclosMedio / 5) * 100), 0.1]);
  if (!partes.length) return null;
  const peso = partes.reduce((a, [, w]) => a + w, 0);
  return Math.round(partes.reduce((a, [v, w]) => a + v * w, 0) / peso);
}

export function rotuloScore(score) {
  if (score == null) return 'Sem dados';
  if (score >= 85) return 'Sono de elite';
  if (score >= 70) return 'Sono sólido';
  if (score >= 50) return 'Sono instável';
  return 'Sono em risco';
}

const DIAS_SEMANA = ['Domingo', 'Segunda', 'Terça', 'Quarta', 'Quinta', 'Sexta', 'Sábado'];

function bom(d, meta) {
  return d.horasSono >= meta - 0.5 && d.horasSono <= meta + 1.5;
}

function grupo(l) {
  return {
    n: l.length,
    scoreDia: l.length ? Math.round(media(l.map((d) => d.scoreDia ?? 0)) ?? 0) : null,
    produtivoMin: l.length ? Math.round(media(l.map((d) => d.tempoProdutivo ?? 0)) ?? 0) : null,
    pctTreino: l.length ? Math.round((l.filter((d) => (d.treinoMin || 0) > 0).length / l.length) * 100) : null,
    aguaL: l.length ? r1(media(l.map((d) => d.litros ?? 0)) ?? 0) : null,
  };
}

/**
 * @param dias  dias de `listDias` (qualquer ordem; só os com `horasSono` contam como noite)
 * @param meta  meta de horas por noite
 * @param hoje  "YYYY-MM-DD" (para a janela de 7 dias)
 * @param dia7  "YYYY-MM-DD" do primeiro dia da janela de 7 dias
 */
export function analisarSono(dias, meta, dia7) {
  const asc = [...dias].sort((a, b) => (a.dia < b.dia ? -1 : 1));
  const noites = asc.filter((d) => d.registrado && d.horasSono != null);
  const ult7 = noites.filter((d) => d.dia >= dia7);

  const dormir = noites.map((d) => minutosHora(d.horaDormi, true)).filter((v) => v != null);
  const acordar = noites.map((d) => minutosHora(d.horaAcordei)).filter((v) => v != null);
  const dp = desvio(dormir);

  const media7 = media(ult7.map((d) => d.horasSono));
  const mediaPeriodo = media(noites.map((d) => d.horasSono));
  const ciclosMedio = noites.length ? media(noites.map((d) => d.ciclosSono || 0)) : null;
  const pctNaMeta = noites.length ? Math.round((noites.filter((d) => bom(d, meta)).length / noites.length) * 100) : null;
  const regularidadeMin = dp == null ? null : Math.round(dp);
  const score = sleepScore({ media7, meta, regularidadeMin, pctNaMeta, ciclosMedio });

  // Série: horas, média móvel de 7 noites e dívida acumulada (meta − dormido; negativa = crédito).
  let acumulada = 0;
  const serie = noites.map((d, i) => {
    acumulada += meta - d.horasSono;
    const janela = noites.slice(Math.max(0, i - 6), i + 1).map((x) => x.horasSono);
    return {
      dia: d.dia,
      diaSemana: d.diaSemana,
      horas: d.horasSono,
      ciclos: d.ciclosSono,
      status: d.statusSono,
      dormi: d.horaDormi || null,
      acordei: d.horaAcordei || null,
      observacoes: d.observacoesSono || null,
      mediaMovel: r1(media(janela)),
      divida: r1(acumulada),
      scoreDia: d.scoreDia ?? null,
    };
  });
  const dividaSemana = r1(ult7.reduce((a, d) => a + (meta - d.horasSono), 0));

  // Heatmap: todos os dias do período (inclusive sem registro) com horas ou null.
  const heatmap = asc.map((d) => ({ dia: d.dia, diaSemana: d.diaSemana, horas: d.horasSono ?? null }));

  // Padrão semanal.
  const semanal = DIAS_SEMANA.map((nome) => {
    const l = noites.filter((d) => d.diaSemana === nome);
    return { diaSemana: nome, media: l.length ? r1(media(l.map((d) => d.horasSono))) : null, noites: l.length };
  });
  const comMedia = semanal.filter((s) => s.media != null);
  const pior = comMedia.length >= 3 ? comMedia.reduce((a, b) => (b.media < a.media ? b : a)) : null;

  // Histograma de ciclos de 90 min (0–3, 4, 5, 6, 7+).
  const faixas = [
    { rotulo: '≤3', min: 0, max: 3.5 },
    { rotulo: '4', min: 3.5, max: 4.5 },
    { rotulo: '5', min: 4.5, max: 5.5 },
    { rotulo: '6', min: 5.5, max: 6.5 },
    { rotulo: '7+', min: 6.5, max: Infinity },
  ];
  const ciclosHist = faixas.map((f) => ({
    rotulo: f.rotulo,
    noites: noites.filter((d) => (d.ciclosSono ?? 0) >= f.min && (d.ciclosSono ?? 0) < f.max).length,
  }));

  // Sono × performance.
  const bons = noites.filter((d) => bom(d, meta));
  const ruins = noites.filter((d) => !bom(d, meta));
  const gBom = grupo(bons);
  const gRuim = grupo(ruins);
  const insights = [];
  if (gBom.n >= 2 && gRuim.n >= 2) {
    const dScore = gBom.scoreDia - gRuim.scoreDia;
    if (dScore >= 3) insights.push(`🏆 Dormindo na meta, seu score do dia é ${dScore} pontos maior.`);
    const dProd = gBom.produtivoMin - gRuim.produtivoMin;
    if (dProd >= 15) insights.push(`⏱️ Noites boas rendem +${Math.round(dProd)} min de tempo produtivo.`);
    const dTreino = gBom.pctTreino - gRuim.pctTreino;
    if (dTreino >= 10) insights.push(`💪 Você treina mais depois de dormir bem (+${dTreino} p.p.).`);
  }

  // Horário ideal: acordar médio − N ciclos de 90 min − 15 min para pegar no sono.
  const ciclosAlvo = Math.max(1, Math.round((meta * 60) / 90));
  const acordarMedio = acordar.length ? media(acordar) : null;
  const deitarIdeal = acordarMedio == null ? null : hhmm(acordarMedio - ciclosAlvo * 90 - 15);

  const alertas = [];
  if (media7 != null && media7 < meta - 1) alertas.push(`😴 Média de ${r1(media7)}h nos últimos 7 dias — ${r1(meta - media7)}h abaixo da meta.`);
  if (dp != null && dp > 60) alertas.push(`⏰ Horário de dormir varia ±${Math.round(dp)} min: regularidade é tão importante quanto a duração.`);
  const curtas = ult7.filter((d) => d.horasSono < meta - 1.5).length;
  if (curtas >= 2) alertas.push(`🔴 ${curtas} noite(s) de privação de sono nesta semana.`);
  if (pior) alertas.push(`📉 ${pior.diaSemana} é sua pior noite (média de ${pior.media}h).`);

  return {
    metaHoras: meta,
    score,
    scoreRotulo: rotuloScore(score),
    media7: media7 == null ? null : r1(media7),
    mediaPeriodo: mediaPeriodo == null ? null : r1(mediaPeriodo),
    ciclosMedio: ciclosMedio == null ? null : r1(ciclosMedio),
    pctNaMeta,
    horaDormirMedia: dormir.length ? hhmm(media(dormir)) : null,
    horaAcordarMedia: acordarMedio == null ? null : hhmm(acordarMedio),
    regularidadeMin,
    noitesRegistradas: noites.length,
    dividaSemana,
    dividaTotal: serie.length ? serie[serie.length - 1].divida : 0,
    deitarIdeal,
    ciclosAlvo,
    serie,
    heatmap,
    semanal,
    ciclosHist,
    correlacao: { bom: gBom, ruim: gRuim, insights },
    alertas,
  };
}
