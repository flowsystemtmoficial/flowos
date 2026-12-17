// Regras puras do Fechamento do Dia (sem banco, fácil de testar).
// O fechamento do dia de hoje só abre a partir das 20h (America/Sao_Paulo, o mesmo fuso de todayStr()).

export const FECHAMENTO_HORA_LIBERACAO = 20;

/** Hora cheia (0–23) em America/Sao_Paulo. */
export function horaLocal(agora = new Date()) {
  const h = new Intl.DateTimeFormat('en-GB', { timeZone: 'America/Sao_Paulo', hour: '2-digit', hour12: false }).format(agora);
  return Number(h) % 24;
}

/** O fechamento de hoje já pode ser feito? */
export function fechamentoLiberado(agora = new Date()) {
  return horaLocal(agora) >= FECHAMENTO_HORA_LIBERACAO;
}

/** Dias passados sempre podem ser fechados; hoje só depois das 20h. */
export function podeFecharDia(dia, hoje, agora = new Date()) {
  if (dia < hoje) return true;
  if (dia > hoje) return false;
  return fechamentoLiberado(agora);
}

/** Sequência de dias fechados (termina hoje ou ontem) e a melhor da história. `dias` = 'YYYY-MM-DD'. */
export function sequenciaFechamentos(dias, hoje) {
  const set = new Set(dias);
  const ms = (s) => Date.UTC(...s.split('-').map((v, i) => (i === 1 ? Number(v) - 1 : Number(v))));
  const volta = (s, n) => new Date(ms(s) - n * 86400000).toISOString().slice(0, 10);
  let atual = 0;
  let cursor = set.has(hoje) ? hoje : volta(hoje, 1);
  while (set.has(cursor)) {
    atual += 1;
    cursor = volta(cursor, 1);
  }
  const ordenados = [...set].sort();
  let melhor = 0;
  let corrida = 0;
  let anterior = null;
  for (const d of ordenados) {
    corrida = anterior && ms(d) - ms(anterior) === 86400000 ? corrida + 1 : 1;
    if (corrida > melhor) melhor = corrida;
    anterior = d;
  }
  return { atual, melhor };
}
