// ============================================================
// alinhamento_vida_routes.js — Triforce: Os 5 Pilares da Vida Produtiva
//   1 Sobrevivência · 2 Segurança · 3 Tempo de Qualidade · 4 Resultados · 5 Alta Performance
// + 8 Horizontes, Planejamento de 12 semanas (ciclos), Pessoas (tempo de qualidade),
//   check-in do dia (energia, sono, exercício, descanso), Segurança financeira (integra o app
//   Financeiro), Segundo Cérebro (integra o app Cérebro) e o Octógono da motivação humana.
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { todayStr, httpError, requireOwner, optionalDate } from './alinhamento_routes.js';
import {
  loadRegistros,
  tarefaOut,
  porChave,
  addDaysStr,
  esperadosNaJanela,
  painelMetas,
  vitalEfetiva,
  surpresa,
} from './alinhamento_identidade_routes.js';
import { alinhamentoPilarQueries } from './alinhamento_pilar_routes.js';
import { alinhamentoProjetoQueries } from './alinhamento_projeto_routes.js';
import { alinhamentoTriforceQueries } from './alinhamento_triforce_routes.js';
import { financeiroQueries } from './financeiro_routes.js';
import { cerebroQueries } from './cerebro_routes.js';
import { alinhamentoValores } from './alinhamento_valores_routes.js';
import { visoesInfinitasResumo } from './alinhamento_vi_routes.js';

const clamp = (n, a = 0, b = 100) => Math.max(a, Math.min(b, Math.round(n)));
const dias = (a, b) => Math.round((Date.parse(b) - Date.parse(a)) / 86400000);
const media = (xs) => (xs.length ? xs.reduce((a, b) => a + b, 0) / xs.length : null);
const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);

// Integrações: falha em outro app nunca derruba o Triforce.
async function seguro(fn, fallback = null) {
  try {
    return await fn();
  } catch (err) {
    console.warn('[Triforce] Integração indisponível:', err.message);
    return fallback;
  }
}

// ── Pirâmide ──────────────────────────────────────────────────────────────────

export const NIVEIS = [
  { nivel: 1, chave: 'sobrevivencia', titulo: 'Sobrevivência', emoji: '🥙', foco: 'Organização da vida e aprendizado de novas habilidades' },
  { nivel: 2, chave: 'seguranca', titulo: 'Segurança', emoji: '🏠', foco: 'Estabilidade financeira, saúde mental e física' },
  { nivel: 3, chave: 'tempo_qualidade', titulo: 'Tempo de Qualidade', emoji: '⏰', foco: 'Relacionamentos, autocuidado e descanso' },
  { nivel: 4, chave: 'resultados', titulo: 'Resultados', emoji: '🎯', foco: 'Metas e conquistas pessoais' },
  { nivel: 5, chave: 'alta_performance', titulo: 'Alta Performance', emoji: '💪', foco: 'Sua melhor versão em todas as áreas da vida' },
];

// Nível padrão de um pilar sem nível definido (pelo nome).
export function nivelPadrao(titulo = '') {
  const t = titulo.toLowerCase();
  if (/sa[uú]de|bem-estar|bem estar|finan|dinheiro|corpo|mente/.test(t)) return 2;
  if (/relac|fam[ií]lia|amig|lazer|descanso|amor|autocuidado/.test(t)) return 3;
  if (/carreira|profiss|neg[oó]cio|trabalho|empresa/.test(t)) return 4;
  if (/crescimento|aprendiz|estudo|organiza|conhecimento/.test(t)) return 1;
  if (/espirit|prop[oó]sito|legado|contribui/.test(t)) return 5;
  return null;
}

async function checkinsDesde(owner, desde) {
  return q(
    `SELECT dia::text AS dia, nivel, sono_horas::float8 AS sono_horas, exercicio_min, descanso, autocuidado
       FROM aln_energy_checkins WHERE owner_email = $1 AND dia >= $2 ORDER BY dia DESC`,
    [owner, desde]
  );
}

async function settings(owner) {
  const r = await q(
    `SELECT renda_mensal::float8 AS renda_mensal, reserva_atual::float8 AS reserva_atual, reserva_meta_meses
       FROM aln_user_settings WHERE owner_email = $1`,
    [owner]
  );
  return r[0] || {};
}

// Segurança financeira: reserva (meses de custo coberto), comprometimento da renda e contas em dia.
export async function calcFinancas(req, owner, mes = null) {
  const [fin, st, ent] = await Promise.all([
    seguro(() => financeiroQueries['financeiro:listSaidas'](req, mes ? { mes } : {})),
    settings(owner),
    seguro(() => financeiroQueries['financeiro:listEntradas'](req, mes ? { mes } : {})),
  ]);
  const r = fin?.resumo || null;
  const compromisso = r?.compromissoMensal ?? null;
  const renda = (ent?.totalMes && ent.totalMes > 0) ? ent.totalMes : (st.renda_mensal ?? null);
  const reserva = st.reserva_atual ?? null;
  const metaMeses = st.reserva_meta_meses || 6;
  const mesesReserva = reserva != null && compromisso ? Math.round((reserva / compromisso) * 10) / 10 : null;
  const comprometimentoPct = renda && compromisso != null ? Math.round((compromisso / renda) * 100) : null;
  const semDados = renda == null && reserva == null && !r;
  let score = null;
  if (!semDados) {
    const pReserva = mesesReserva == null ? 0 : Math.min(1, mesesReserva / metaMeses) * 50;
    let pComp = 0;
    if (comprometimentoPct != null) pComp = comprometimentoPct <= 50 ? 25 : comprometimentoPct <= 70 ? 15 : 5;
    const pDia = r ? Math.max(0, 25 - (r.atrasadas || 0) * 8) : 0;
    score = clamp(pReserva + pComp + pDia);
  }
  const alertas = [];
  if (r?.atrasadas) alertas.push(`⚠️ ${r.atrasadas} conta(s) atrasada(s) no Financeiro`);
  if (comprometimentoPct != null && comprometimentoPct > 70) alertas.push(`💸 ${comprometimentoPct}% da renda comprometida`);
  if (mesesReserva != null && mesesReserva < metaMeses) alertas.push(`🛟 Reserva cobre ${mesesReserva} de ${metaMeses} meses`);
  if (renda == null) alertas.push('Informe sua renda mensal ou adicione entradas para medir o comprometimento.');
  return {
    integrado: !!fin,
    rendaMensal: renda,
    reservaAtual: reserva,
    reservaMetaMeses: metaMeses,
    compromissoMensal: compromisso,
    atrasadas: r?.atrasadas ?? 0,
    atrasadoTotal: r?.atrasadoTotal ?? 0,
    aPagarNoMes: r?.aPagarNoMes ?? null,
    dividaParcelada: r?.dividaParcelada ?? null,
    mesesReserva,
    comprometimentoPct,
    score,
    alertas,
  };
}

// Saúde: sono, exercício e saúde mental (ansiedade/estresse da revisão).
function calcSaude(checkins, revisao) {
  const sonos = checkins.map((c) => c.sono_horas).filter((v) => v != null);
  const sonoMedio = sonos.length ? Math.round(media(sonos) * 10) / 10 : null;
  const diasExercicio = checkins.filter((c) => (c.exercicio_min || 0) >= 20).length;
  const mental = revisao && (revisao.ansiedade != null || revisao.estresse != null)
    ? media([revisao.ansiedade, revisao.estresse].filter((v) => v != null))
    : null;
  const partes = [];
  if (sonoMedio != null) partes.push([Math.min(1, sonoMedio / 7.5) * 100, 40]);
  partes.push([Math.min(1, diasExercicio / 3) * 100, 30]);
  if (mental != null) partes.push([((5 - mental) / 4) * 100, 30]);
  const peso = partes.reduce((a, [, p]) => a + p, 0);
  const score = checkins.length || mental != null ? clamp(partes.reduce((a, [v, p]) => a + v * p, 0) / peso) : null;
  return { sonoMedio, diasExercicio, saudeMental: mental == null ? null : Math.round(mental * 10) / 10, score };
}

async function pessoasComStatus(owner, today) {
  const [pessoas, momentos] = await Promise.all([
    q(
      'SELECT id, nome, relacao, icone, frequencia_dias, notas, true_fan, created_at FROM aln_pessoas WHERE owner_email = $1 ORDER BY true_fan DESC, nome',
      [owner]
    ),
    q(
      `SELECT id, pessoa_id, dia::text AS dia, minutos, tipo, descricao FROM aln_momentos
        WHERE owner_email = $1 ORDER BY dia DESC, created_at DESC LIMIT 1000`,
      [owner]
    ),
  ]);
  const porPessoa = porChave(momentos.filter((m) => m.pessoa_id), 'pessoa_id');
  const desde30 = addDaysStr(today, -29);
  const desde7 = addDaysStr(today, -6);
  return {
    pessoas: pessoas.map((p) => {
      const ms = porPessoa.get(p.id) || [];
      const ultimo = ms[0]?.dia || null;
      const diasDesde = ultimo ? dias(ultimo, today) : null;
      const freq = p.frequencia_dias || null;
      const emDia = freq == null ? null : diasDesde != null && diasDesde <= freq;
      return {
        ...toConvex(p),
        ultimoMomento: ultimo,
        diasDesde,
        emDia,
        proximoContato: freq ? addDaysStr(ultimo || today, ultimo ? freq : 0) : null,
        minutos30d: ms.filter((m) => m.dia >= desde30).reduce((a, m) => a + (m.minutos || 0), 0),
        momentos30d: ms.filter((m) => m.dia >= desde30).length,
        recentes: ms.slice(0, 5).map(toConvex),
      };
    }),
    minutosSemana: momentos.filter((m) => m.dia >= desde7).reduce((a, m) => a + (m.minutos || 0), 0),
    momentosSemana: momentos.filter((m) => m.dia >= desde7).length,
  };
}

function nivelLabel(score) {
  if (score == null) return '⚪ Sem dados';
  if (score >= 80) return '🟢 Sólido';
  if (score >= 60) return '🟡 Estável';
  if (score >= 40) return '🟠 Frágil';
  return '🔴 Crítico';
}

async function montarPiramide(req, owner, today) {
  const desde7 = addDaysStr(today, -6);
  const [pilares, registros, checkins, revRes, financas, pessoas, livros, conqRes, vitRes, triforce, metasPainel] =
    await Promise.all([
      alinhamentoPilarQueries['alinhamento:listPilares'](req, {}),
      loadRegistros(owner),
      checkinsDesde(owner, desde7),
      q(
        `SELECT semana::text AS semana, AVG(ansiedade)::float8 AS ansiedade, AVG(estresse)::float8 AS estresse
           FROM aln_reviews WHERE owner_email = $1 GROUP BY semana ORDER BY semana DESC LIMIT 1`,
        [owner]
      ),
      calcFinancas(req, owner),
      pessoasComStatus(owner, today),
      seguro(() => cerebroQueries['cerebro:listLivros'](req, {})),
      q('SELECT COUNT(*)::int AS n FROM aln_achievements WHERE owner_email = $1 AND data >= $2', [owner, addDaysStr(today, -29)]),
      q(`SELECT COUNT(*)::int AS n FROM aln_project_items WHERE owner_email = $1 AND tipo = 'vitoria' AND data >= $2`, [
        owner,
        addDaysStr(today, -29),
      ]),
      seguro(() => alinhamentoTriforceQueries['alinhamento:painelTriforce'](req, {})),
      painelMetas(req, owner, today),
    ]);

  const ck = porChave(registros.checkin, 'task_id');
  const habitos = registros.tarefa.filter((t) => t.diaria && t.ativo !== false).map((t) => tarefaOut(req, t, ck, today));
  const qualidades = habitos.map((h) => h.habito?.qualidadePct).filter((v) => v != null);
  const atrasadas = registros.tarefa.filter(
    (t) => !t.diaria && !t.feita_em && t.status !== 'cancelado' && t.data_prevista && t.data_prevista < today
  ).length;

  // 1 · Sobrevivência: organização (atrasos + constância dos hábitos) + aprendizado (habilidades + leitura).
  const organizacao = (Math.max(0, 100 - atrasadas * 10) + (qualidades.length ? media(qualidades) : 50)) / 2;
  const habAtivas = registros.habilidade.filter((h) => h.status === 'ativa').length;
  const lendo = livros?.resumo?.lendo || 0;
  const lidosAno = livros?.resumo?.lidosNoAno || 0;
  const aprendizado = (habAtivas ? 40 : 0) + (lendo ? 30 : 0) + Math.min(1, lidosAno / 3) * 30;
  const sobrevivencia = clamp(organizacao * 0.5 + aprendizado * 0.5);

  // 2 · Segurança: finanças + saúde.
  const saude = calcSaude(checkins, revRes[0]);
  const partesSeg = [financas.score, saude.score].filter((v) => v != null);
  const seguranca = partesSeg.length ? clamp(media(partesSeg)) : null;

  // 3 · Tempo de Qualidade: pessoas em dia + descanso + autocuidado.
  const comFreq = pessoas.pessoas.filter((p) => p.emDia != null);
  const pctEmDia = comFreq.length ? comFreq.filter((p) => p.emDia).length / comFreq.length : null;
  const diasDescanso = checkins.filter((c) => c.descanso).length;
  const diasAutocuidado = checkins.filter((c) => c.autocuidado).length;
  const temDadosTQ = pessoas.pessoas.length || checkins.length;
  const tempoQualidade = temDadosTQ
    ? clamp((pctEmDia ?? 0.5) * 50 + Math.min(1, diasDescanso / 2) * 25 + Math.min(1, diasAutocuidado / 4) * 25)
    : null;

  // 4 · Resultados: progresso médio das metas em andamento + conquistas/vitórias do mês.
  const metasAtivas = metasPainel.metas.filter((m) => !m.calc.atingida);
  const progressoMetas = metasAtivas.length ? media(metasAtivas.map((m) => m.calc.progresso)) : null;
  const ganhos = conqRes[0].n + vitRes[0].n;
  const resultados =
    progressoMetas == null && !ganhos ? null : clamp((progressoMetas ?? 0) * 0.6 + Math.min(1, ganhos / 4) * 40);

  // 5 · Alta Performance: equilíbrio da vida + Triforce.
  const vidaIndice = pilares.vida?.indice ?? null;
  const partesAP = [vidaIndice, triforce?.triforce].filter((v) => v != null);
  const altaPerformance = partesAP.length ? clamp(media(partesAP)) : null;

  const metricas = { 1: sobrevivencia, 2: seguranca, 3: tempoQualidade, 4: resultados, 5: altaPerformance };
  const detalhes = {
    1: [
      `Organização: ${atrasadas} tarefa(s) atrasada(s) · hábitos ${qualidades.length ? Math.round(media(qualidades)) + '%' : 'sem dados'}`,
      `Aprendizado: ${habAtivas} habilidade(s) ativa(s) · ${lendo} livro(s) lendo · ${lidosAno} lido(s) no ano`,
    ],
    2: [
      financas.score == null
        ? '💰 Finanças: informe renda e reserva (e use o app Financeiro)'
        : `💰 Finanças ${financas.score}%${financas.mesesReserva != null ? ` · reserva de ${financas.mesesReserva} meses` : ''}`,
      saude.score == null
        ? '❤️ Saúde: faça o check-in do dia (sono, exercício)'
        : `❤️ Saúde ${saude.score}% · sono ${saude.sonoMedio ?? '—'}h · ${saude.diasExercicio} dia(s) de exercício`,
      ...financas.alertas.slice(0, 2),
    ],
    3: [
      pessoas.pessoas.length
        ? `👥 ${comFreq.filter((p) => p.emDia).length}/${comFreq.length} pessoas importantes em dia · ${pessoas.minutosSemana} min juntos na semana`
        : '👥 Cadastre as pessoas importantes da sua vida',
      `🛌 ${diasDescanso} dia(s) de descanso · 🧘 ${diasAutocuidado} de autocuidado nos últimos 7 dias`,
    ],
    4: [
      progressoMetas == null ? '🎯 Sem metas em andamento' : `🎯 Metas em andamento: ${Math.round(progressoMetas)}% em média`,
      `🏅 ${ganhos} conquista(s)/vitória(s) nos últimos 30 dias`,
    ],
    5: [
      vidaIndice == null ? '⚖️ Equilíbrio da vida sem dados' : `⚖️ Equilíbrio da vida: ${vidaIndice}%`,
      triforce ? `🔺 Triforce: ${triforce.triforce}%` : '🔺 Triforce sem dados',
    ],
  };

  // Pilares da Vida em cada nível (nível definido ou padrão pelo nome).
  const pilaresPorNivel = new Map();
  for (const p of pilares.pilares) {
    const n = p.nivelPiramide || nivelPadrao(p.titulo);
    if (!n) continue;
    if (!pilaresPorNivel.has(n)) pilaresPorNivel.set(n, []);
    pilaresPorNivel.get(n).push({
      _id: p._id,
      titulo: p.titulo,
      icone: p.icone,
      equilibrio: p.stats.equilibrioIndice,
      definido: !!p.nivelPiramide,
    });
  }

  const niveis = NIVEIS.map((n) => {
    const ps = pilaresPorNivel.get(n.nivel) || [];
    const partes = [metricas[n.nivel], ps.length ? media(ps.map((p) => p.equilibrio)) : null].filter((v) => v != null);
    const score = partes.length ? clamp(media(partes)) : null;
    return { ...n, score, status: nivelLabel(score), detalhes: detalhes[n.nivel], pilares: ps };
  });

  // Base primeiro: o nível atual é o primeiro abaixo de 60 (sem dados conta como não firmado).
  const atual = niveis.find((n) => n.score == null || n.score < 60) || niveis[4];
  const alertas = [];
  const focoAlto = metasPainel.metas.filter((m) => m.foco && !m.calc.atingida).filter((m) => {
    const pil = pilares.pilares.find((p) => p._id === m.pillarId);
    return pil && (pil.nivelPiramide || nivelPadrao(pil.titulo) || 0) >= atual.nivel + 2;
  });
  if (atual.nivel <= 2 && focoAlto.length) {
    alertas.push(
      `🧱 Base primeiro: ${focoAlto.length} meta(s) em foco estão em níveis altos enquanto "${atual.titulo}" ainda não está firme.`
    );
  }
  const semNivel = pilares.pilares.filter((p) => !p.nivelPiramide && !nivelPadrao(p.titulo));
  if (semNivel.length) alertas.push(`Defina o nível da pirâmide de ${semNivel.length} pilar(es): ${semNivel.map((p) => p.titulo).join(', ')}.`);

  return {
    niveis,
    nivelAtual: atual.nivel,
    mensagem:
      atual.score != null && atual.score >= 60 && atual.nivel === 5
        ? '💪 Pirâmide firme: siga elevando sua melhor versão em todas as áreas.'
        : `Seu foco agora: firmar o nível ${atual.nivel} — ${atual.titulo} (${atual.foco.toLowerCase()}).`,
    alertas,
    financas,
    saude,
    pessoas: { total: pessoas.pessoas.length, emDia: comFreq.filter((p) => p.emDia).length, minutosSemana: pessoas.minutosSemana },
    checkinHoje: checkins.find((c) => c.dia === today) || null,
  };
}

// ── Ciclos de 12 semanas ──────────────────────────────────────────────────────

const CICLO_COLS = `id, titulo, inicio::text AS inicio, fim::text AS fim, visao, status, revisao, aprendizados, nota,
  created_at, updated_at`;

// Placar semanal: (tarefas feitas + hábitos cumpridos) / (tarefas planejadas + hábitos esperados). Alvo: 85%.
function placarCiclo(ciclo, registros, today) {
  const unicas = registros.tarefa.filter((t) => !t.diaria && t.status !== 'cancelado');
  const habitos = registros.tarefa.filter((t) => t.diaria && t.ativo !== false);
  const ck = registros.checkin;
  const semanas = [];
  for (let i = 0; i < 12; i++) {
    const ini = addDaysStr(ciclo.inicio, i * 7);
    const fim = addDaysStr(ini, 6);
    if (ini > today) {
      semanas.push({ semana: i + 1, inicio: ini, fim, futura: true, score: null });
      continue;
    }
    const ate = fim < today ? fim : today;
    const planejadas = unicas.filter((t) => {
      const p = t.data_prevista || t.data_inicio;
      return p && p >= ini && p <= fim;
    });
    const feitas = planejadas.filter((t) => t.feita_em).length;
    const esperados = habitos.reduce((a, h) => a + esperadosNaJanela(h, ini, ate), 0);
    const cumpridos = ck.filter((c) => c.dia >= ini && c.dia <= ate).length;
    const total = planejadas.length + esperados;
    semanas.push({
      semana: i + 1,
      inicio: ini,
      fim,
      atual: today >= ini && today <= fim,
      tarefasPlanejadas: planejadas.length,
      tarefasFeitas: feitas,
      habitosEsperados: esperados,
      habitosCumpridos: Math.min(cumpridos, esperados || cumpridos),
      score: total ? clamp(((feitas + Math.min(cumpridos, esperados || cumpridos)) / total) * 100) : null,
    });
  }
  const passadas = semanas.filter((s) => !s.futura && s.score != null);
  const scoreMedio = passadas.length ? clamp(media(passadas.map((s) => s.score))) : null;
  return { semanas, scoreMedio, semanasNoAlvo: passadas.filter((s) => s.score >= 85).length };
}

function cicloOut(c, today, placar = null) {
  const semanaAtual = today < c.inicio ? 0 : Math.min(13, Math.floor(dias(c.inicio, today) / 7) + 1);
  let fase = 'planejamento';
  if (c.status === 'encerrado') fase = 'encerrado';
  else if (semanaAtual >= 1 && semanaAtual <= 12) fase = 'execucao';
  else if (semanaAtual >= 13) fase = 'revisao';
  return {
    ...toConvex(c),
    semanaAtual,
    fase,
    diasRestantes: Math.max(0, dias(today, c.fim)),
    ...(placar ? { scoreMedio: placar.scoreMedio, semanasNoAlvo: placar.semanasNoAlvo } : {}),
  };
}

async function loadCiclo(owner, id) {
  const r = await q(`SELECT ${CICLO_COLS} FROM aln_ciclos WHERE id = $1 AND owner_email = $2`, [id, owner]);
  if (!r[0]) throw httpError('Ciclo não encontrado.', 404);
  return r[0];
}

// ── Octógono da motivação humana (8 core drives) ─────────────────────────────

async function montarOctogono(req, owner, today) {
  const d30 = addDaysStr(today, -29);
  const d14 = addDaysStr(today, -13);
  const [registros, ids, sonhos, insights, vitorias, parceiros, momentos, focoProj, notas, livros] = await Promise.all([
    loadRegistros(owner),
    q(
      `SELECT i.id, COUNT(it.*) FILTER (WHERE it.secao IN ('principio','motivacao','filosofia_vida'))::int AS n
         FROM aln_identities i LEFT JOIN aln_identity_items it ON it.identity_id = i.id
        WHERE i.owner_email = $1 GROUP BY i.id`,
      [owner]
    ),
    q(
      `SELECT objetivo_essencial, para_quem FROM aln_visions
        WHERE owner_email = $1 AND tipo = 'grande_sonho' AND ativa AND data_conquista IS NULL`,
      [owner]
    ),
    q(`SELECT COUNT(*)::int AS n FROM aln_project_items WHERE owner_email = $1 AND tipo = 'insight' AND created_at >= $2`, [owner, d30]),
    q(
      `SELECT (SELECT COUNT(*) FROM aln_project_items WHERE owner_email = $1 AND tipo = 'vitoria' AND data >= $2)::int +
              (SELECT COUNT(*) FROM aln_achievements WHERE owner_email = $1 AND data >= $2)::int AS n`,
      [owner, d30]
    ),
    q('SELECT COUNT(*)::int AS n, MAX(ultimo_envio)::text AS ultimo FROM aln_parceiros WHERE owner_email = $1 AND ativo', [owner]),
    q('SELECT COUNT(*)::int AS n FROM aln_momentos WHERE owner_email = $1 AND dia >= $2', [owner, addDaysStr(today, -6)]),
    q(`SELECT COUNT(*)::int AS n FROM aln_projects WHERE owner_email = $1 AND foco AND status IN ('planejado','em_andamento')`, [owner]),
    seguro(() => cerebroQueries['cerebro:listNotas'](req, {})),
    seguro(() => cerebroQueries['cerebro:listLivros'](req, {})),
  ]);
  const ck = porChave(registros.checkin, 'task_id');
  const unicas = registros.tarefa.filter((t) => !t.diaria);
  const conquistasTotal = registros.conquista.length;
  const dominadas = registros.habilidade.filter((h) => h.status === 'dominada').length;
  const lidos = livros?.resumo?.lidos || 0;
  const notas30 = (notas?.notas || []).filter((n) => new Date(n.createdAt).toISOString().slice(0, 10) >= d30).length;
  const surpresas = unicas.filter((t) => t.feita_em && t.feita_em >= d30 && surpresa(t.id)).length +
    registros.checkin.filter((c) => c.dia >= d30 && surpresa(`${c.task_id}:${c.dia}`)).length;
  const sequencias = registros.tarefa
    .filter((t) => t.diaria && t.ativo !== false)
    .map((t) => tarefaOut(req, t, ck, today).sequencia)
    .filter((s) => s >= 3).length;
  const atrasadas = unicas.filter((t) => !t.feita_em && t.status !== 'cancelado' && t.data_prevista && t.data_prevista < today).length;
  const vital3 = unicas.filter((t) => t.top3 && !t.feita_em && t.status !== 'cancelado').length;
  const metasFoco = registros.meta.filter((m) => m.foco && !m.atingida_em).length;
  const idsComPrincipios = ids.filter((i) => i.n > 0).length;
  const sonhosClaros = sonhos.filter((s) => s.objetivo_essencial && s.para_quem).length;

  const drives = [
    {
      chave: 'significado', n: 1, titulo: 'Significado Épico', emoji: '🌌', chapeu: 'branco',
      score: clamp((ids.length ? (idsComPrincipios / ids.length) * 50 : 0) + (sonhos.length ? (sonhosClaros / sonhos.length) * 50 : 0)),
      dica: 'Escreva princípios no ID e o "para quem" + objetivo essencial dos seus grandes sonhos.',
    },
    {
      chave: 'conquista', n: 2, titulo: 'Desenvolvimento & Conquista', emoji: '🏆', chapeu: 'branco',
      score: clamp(Math.min(1, vitorias[0].n / 6) * 100),
      dica: 'Registre vitórias ao concluir batalhas — progresso visível alimenta a competência.',
    },
    {
      chave: 'criatividade', n: 3, titulo: 'Criatividade & Feedback', emoji: '🎨', chapeu: 'branco',
      score: clamp(Math.min(1, (insights[0].n + notas30) / 5) * 100),
      dica: 'Capture insights e notas no Segundo Cérebro: criar e testar suas próprias soluções.',
    },
    {
      chave: 'posse', n: 4, titulo: 'Propriedade & Posse', emoji: '💎', chapeu: 'cinza',
      score: clamp(Math.min(1, (conquistasTotal + dominadas * 3 + lidos) / 20) * 100),
      dica: 'Sua coleção cresce: conquistas, habilidades dominadas e livros lidos.',
    },
    {
      chave: 'social', n: 5, titulo: 'Influência Social & Pertencimento', emoji: '🤝', chapeu: 'cinza',
      score: clamp((parceiros[0].n ? 40 : 0) + (parceiros[0].ultimo && parceiros[0].ultimo >= d14 ? 30 : 0) + Math.min(1, momentos[0].n / 3) * 30),
      dica: 'Tenha um parceiro de compromisso, envie o resumo da semana e registre tempo com quem importa.',
    },
    {
      chave: 'escassez', n: 6, titulo: 'Escassez & Impaciência', emoji: '⏳', chapeu: 'preto',
      score: clamp((vital3 ? 40 : 0) + (focoProj[0].n ? 30 : 0) + (metasFoco ? 30 : 0)),
      dica: 'Limites criam valor: Vital 3, até 3 projetos e até 3 metas em foco.',
    },
    {
      chave: 'imprevisibilidade', n: 7, titulo: 'Imprevisibilidade & Curiosidade', emoji: '🎁', chapeu: 'preto',
      score: clamp(Math.min(1, surpresas / 3) * 70 + ((livros?.resumo?.lendo || 0) ? 30 : 0)),
      dica: 'Algumas batalhas vencidas escondem um 🎁 bônus surpresa de XP. Curiosidade: tenha sempre um livro em andamento.',
    },
    {
      chave: 'perda', n: 8, titulo: 'Perda & Evitação', emoji: '🔥', chapeu: 'preto',
      score: clamp(Math.min(1, sequencias / 3) * 60 + Math.max(0, 40 - atrasadas * 10)),
      dica: 'Proteja suas sequências 🔥 e não deixe tarefas atrasarem.',
    },
  ];
  const branco = media(drives.filter((d) => d.chave === 'significado' || d.chave === 'conquista' || d.chave === 'criatividade').map((d) => d.score));
  const preto = media(drives.filter((d) => d.chapeu === 'preto').map((d) => d.score));
  let leitura = 'Motivação equilibrada entre propósito e urgência.';
  if (preto > branco + 15) {
    leitura = '⚠️ Você está se movendo mais por pressão (escassez, perda) do que por propósito. Isso gera estresse — reforce significado, conquista e criatividade.';
  } else if (branco > preto + 25) {
    leitura = 'Motivação guiada por propósito 👏. Use um pouco de urgência (Vital 3, prazos) para não procrastinar.';
  }
  return { drives, chapeuBranco: Math.round(branco), chapeuPreto: Math.round(preto), leitura, surpresas30d: surpresas };
}

// ── 8 Horizontes ──────────────────────────────────────────────────────────────

// Do topo (H8) para a base (H1).
const ORDEM_HORIZONTES = {
  valores: 8,
  visoes_infinitas: 7,
  areas: 6,
  habitos: 5,
  sonhos: 4,
  habilidades: 3,
  projetos: 2,
  acoes: 1,
};

async function montarHorizontes(req, owner, today) {
  const [ids, principios, visoes, metasPainel, ciclos, pilares, execucao, registros, valores] = await Promise.all([
    q('SELECT id, titulo, icone FROM aln_identities WHERE owner_email = $1', [owner]),
    q(`SELECT texto FROM aln_identity_items WHERE owner_email = $1 AND secao = 'principio' AND texto IS NOT NULL LIMIT 5`, [owner]),
    q(
      `SELECT id, titulo, icone, tipo, ativa, identity_id, data_alvo::text AS data_alvo, objetivo_essencial
         FROM aln_visions WHERE owner_email = $1 AND data_conquista IS NULL AND ativa`,
      [owner]
    ),
    painelMetas(req, owner, today),
    q(`SELECT ${CICLO_COLS} FROM aln_ciclos WHERE owner_email = $1 AND status = 'ativo' ORDER BY inicio DESC LIMIT 1`, [owner]),
    alinhamentoPilarQueries['alinhamento:listPilares'](req, {}),
    alinhamentoProjetoQueries['alinhamento:painelExecucao'](req, {}),
    loadRegistros(owner),
    alinhamentoValores(req, owner, today),
  ]);
  const vi = await visoesInfinitasResumo(owner);
  const pct = (a, b) => (b ? Math.round((a / b) * 100) : 0);
  const sonhos = visoes.filter((v) => v.tipo === 'grande_sonho');
  const visoes35 = visoes.filter((v) => v.tipo !== 'grande_sonho');
  const metasAbertas = metasPainel.metas.filter((m) => !m.calc.atingida);
  const metasAnuais = metasAbertas.filter((m) => !m.ciclo || m.ciclo === 'anual' || m.ciclo === 'semestral');
  const ciclo = ciclos[0] || null;
  const placar = ciclo ? placarCiclo(ciclo, registros, today) : null;
  const metasCiclo = ciclo ? metasAbertas.filter((m) => m.cicloId === ciclo.id) : [];
  const ativos = execucao.ativos;
  const abertas = registros.tarefa.filter((t) => !t.diaria && !t.feita_em && t.status !== 'cancelado');
  const vitaisAbertas = abertas.filter((t) => t.vital);
  const habitos = registros.tarefa.filter((t) => t.diaria && t.ativo !== false);
  const habilidades = registros.habilidade || [];
  const atrasadas = abertas.filter((t) => t.data_prevista && t.data_prevista < today).length;

  const h = [
    {
      n: 1, chave: 'valores', titulo: 'Valores & ID', prazo: 'Para a vida toda', emoji: '👤',
      pergunta: 'Princípios guia que regem minhas decisões; traços de caráter e padrões inquestionáveis.',
      rota: '/alinhamento/governantes', total: valores.valores.length + ids.length,
      saude: valores.score ?? (ids.length ? (principios.length ? 60 : 30) : 0),
      itens: [
        ...valores.valores.filter((v) => v.topo).map((v) => `${v.emoji || '💗'} ${v.nome}`),
        ...ids.map((i) => `${i.icone || '🧬'} ${i.titulo}`),
      ].slice(0, 5),
      conexao: valores.valores.length
        ? `${valores.valores.length} valor(es) · ${valores.valores.filter((v) => v.links.length).length} ligados ao plano · ${ids.length} ID(s)`
        : 'Defina suas Ideias Governantes e sua hierarquia de valores',
    },
    {
      n: 2, chave: 'visoes_infinitas', titulo: 'As 3 Visões Infinitas', prazo: 'Infinito', emoji: '👁️',
      pergunta: 'Legado, experiências de vida e transformação pessoal — o jogo que nunca termina.',
      rota: '/alinhamento/visoes-infinitas', total: vi.definidas,
      saude: vi.score,
      itens: vi.visoes.map((v) => `${v.emoji} ${v.titulo}${v.declaracao ? `: ${v.declaracao}` : ' — a definir'}`),
      conexao: `${vi.definidas}/3 definidas · ${vi.sonhosSemVisao} sonho(s) sem visão infinita`,
    },
    {
      n: 3, chave: 'sonhos', titulo: 'Grandes Sonhos & Metas do ano', prazo: '1–10 anos', emoji: '🚀',
      pergunta: 'Os passos finitos das visões infinitas: o que eu quero conquistar e o que precisa ser verdade no fim do ano?',
      rota: '/alinhamento/visoes', total: sonhos.length + visoes35.length + metasAnuais.length,
      saude: sonhos.length + visoes35.length + metasAnuais.length
        ? clamp(
            ((sonhos.length + visoes35.length
              ? (pct(sonhos.filter((s) => s.objetivo_essencial).length, sonhos.length || 1) +
                  pct(visoes35.filter((v) => v.identity_id).length, visoes35.length || 1)) / 2
              : 0) +
              (metasAnuais.length ? pct(metasAnuais.filter((m) => m.visionId).length, metasAnuais.length) : 0)) / 2 -
              Math.max(0, sonhos.length - 5) * 10
          )
        : 0,
      itens: [
        ...sonhos.map((s) => `${s.icone || '🚀'} ${s.titulo}`),
        ...metasAnuais.map((m) => `🎯 ${m.titulo} · ${m.calc.progresso}%`),
        ...visoes35.map((v) => `${v.icone || '✨'} ${v.titulo}`),
      ].slice(0, 5),
      conexao: `${sonhos.length} sonho(s) · ${visoes35.length} visão(ões) de 3–5 anos · ${metasAnuais.filter((m) => m.visionId).length}/${metasAnuais.length} meta(s) do ano ligadas a um sonho`,
    },
    {
      n: 4, chave: 'habitos', titulo: 'Hábitos & Rotina', prazo: 'Diário', emoji: '🧘',
      pergunta: 'Práticas diárias alinhadas às 3 motivações intrínsecas — quem eu quero ser e como provo isso hoje?',
      rota: '/alinhamento/habitos', total: habitos.length,
      saude: habitos.length
        ? (pct(habitos.filter((t) => t.identity_id).length, habitos.length) * 0.35 +
            pct(habitos.filter((t) => t.gatilho).length, habitos.length) * 0.25 +
            pct(habitos.filter((t) => t.versao_mini).length, habitos.length) * 0.2 +
            pct(habitos.filter((t) => t.recompensa).length, habitos.length) * 0.2)
        : 0,
      itens: habitos.slice(0, 5).map((t) => (t.gatilho ? `🔁 ${t.gatilho} → ${t.titulo}` : `🔁 ${t.titulo}`)),
      conexao: `${habitos.filter((t) => t.identity_id).length}/${habitos.length} provam um ID · ${habitos.filter((t) => t.gatilho).length} com gatilho · ${habitos.filter((t) => t.ritual_id).length} com ritual`,
    },
    {
      n: 5, chave: 'habilidades', titulo: 'Habilidades Valiosas', prazo: 'Contínuo', emoji: '🧠',
      pergunta: 'Quais habilidades você precisa adquirir para alcançar seus objetivos mais profundos?',
      rota: '/alinhamento/habilidades', total: habilidades.length,
      saude: habilidades.length
        ? pct(habilidades.filter((s) => s.tipo).length, habilidades.length) * 0.3 +
          (habilidades.some((s) => s.tipo === 'hard') && habilidades.some((s) => s.tipo === 'soft') ? 20 : 0) +
          pct(habilidades.filter((s) => s.goal_id || s.vision_id || s.project_id).length, habilidades.length) * 0.3 +
          (habilidades.some((s) => s.status === 'ativa') ? 20 : 0)
        : 0,
      itens: habilidades
        .filter((s) => s.status === 'ativa')
        .map((s) => `${s.tipo === 'soft' ? '💛' : s.tipo === 'hard' ? '🛠️' : '🧠'} ${s.nome}`)
        .slice(0, 5),
      conexao: `${habilidades.filter((s) => s.tipo === 'hard').length} hard · ${habilidades.filter((s) => s.tipo === 'soft').length} soft · ${habilidades.filter((s) => s.status === 'ativa').length} em aprendizado`,
    },
    {
      n: 6, chave: 'areas', titulo: 'Os 3 Pilares da Vida Significativa', prazo: 'Contínuo', emoji: '🏛️',
      pergunta: 'Bem-estar (autonomia), Desenvolvimento Pessoal (competência) e Carreira (pertencimento).',
      rota: '/alinhamento/pilares', total: pilares.pilares.length,
      saude: pilares.vida?.indice ?? 0,
      itens: pilares.pilares.map((p) => `${p.icone || '🏛️'} ${p.titulo} · ${p.stats.equilibrioIndice}%`).slice(0, 5),
      conexao: pilares.vida ? `Equilíbrio da vida: ${pilares.vida.status}` : 'Sem pilares',
    },
    {
      n: 7, chave: 'projetos', titulo: 'Planos de Ação', prazo: '12 semanas a meses', emoji: '✅',
      pergunta: 'Qual(is) pilar(es) da sua vida você vai focar AGORA? Backlog, deadline, meta ligada a um sonho e avaliação semanal.',
      rota: '/alinhamento/projetos', total: ativos.length + metasCiclo.length,
      saude: (() => {
        const proj = ativos.length ? pct(ativos.filter((p) => !p.parado && p.proximaAcao).length, ativos.length) : null;
        const cic = placar?.scoreMedio ?? (ciclo ? 50 : null);
        const vals = [proj, cic].filter((v) => v != null);
        return vals.length ? vals.reduce((a, b) => a + b, 0) / vals.length : 0;
      })(),
      itens: [
        ...(ciclo ? [`🗓️ ${ciclo.titulo}`] : []),
        ...ativos.map((p) => `${p.foco ? '🎯 ' : ''}${p.icone || '📁'} ${p.titulo} · ${p.progresso}%`),
      ].slice(0, 5),
      conexao: `${ativos.filter((p) => p.foco).length} projeto(s) em foco · ${ativos.filter((p) => p.parado).length} parado(s) · ${
        ciclo ? `ciclo: semana ${cicloOut(ciclo, today).semanaAtual}/12, execução ${placar?.scoreMedio ?? '—'}% (alvo 85%)` : 'nenhum ciclo ativo'
      }`,
    },
    {
      n: 8, chave: 'acoes', titulo: 'Tarefas Vitais', prazo: 'Hoje e esta semana', emoji: '⚔️',
      pergunta: 'O que eu faço hoje?',
      rota: '/alinhamento/tarefas', total: abertas.length,
      saude: clamp((vitaisAbertas.length ? pct(vitaisAbertas.filter((t) => vitalEfetiva(t)).length, vitaisAbertas.length) : 100) - atrasadas * 5),
      itens: [
        ...abertas.filter((t) => t.top3).map((t) => `⭐ ${t.titulo}`),
        ...vitaisAbertas.filter((t) => !t.top3).map((t) => `⚔️ ${t.titulo}`),
      ].slice(0, 5),
      conexao: `${abertas.length} tarefa(s) abertas · ${vitaisAbertas.length} vital(is) · ${atrasadas} atrasada(s)`,
    },
  ]
    // Numeração do topo para a base: H8 = Valores & ID … H1 = Tarefas Vitais.
    .map((x) => ({ ...x, n: ORDEM_HORIZONTES[x.chave], saude: clamp(x.saude), status: x.total ? (x.saude >= 70 ? '🟢' : x.saude >= 40 ? '🟡' : '🔴') : '⚪' }))
    .sort((a, b) => b.n - a.n);
  const vazios = h.filter((x) => !x.total);
  return {
    horizontes: h,
    alinhamentoVertical: clamp(media(h.map((x) => x.saude))),
    mensagem: vazios.length
      ? `Horizonte(s) sem conteúdo: ${vazios.map((x) => x.titulo).join(', ')}. Cada horizonte dá sentido ao de baixo.`
      : 'Todos os 8 horizontes definidos: do propósito à ação de hoje. 🧭',
  };
}

// ── Queries ──────────────────────────────────────────────────────────────────

export const alinhamentoVidaQueries = {
  'alinhamento:piramide': async (req) => {
    const owner = await requireOwner(req);
    return montarPiramide(req, owner, todayStr());
  },

  'alinhamento:horizontes': async (req) => {
    const owner = await requireOwner(req);
    return montarHorizontes(req, owner, todayStr());
  },

  'alinhamento:octogono': async (req) => {
    const owner = await requireOwner(req);
    return montarOctogono(req, owner, todayStr());
  },

  'alinhamento:financas': async (req) => {
    const owner = await requireOwner(req);
    return calcFinancas(req, owner);
  },

  // Check-in de hoje + últimos 7 dias (saúde e descanso).
  'alinhamento:checkinDia': async (req) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const ultimos = await checkinsDesde(owner, addDaysStr(today, -6));
    return { hoje: today, atual: ultimos.find((c) => c.dia === today) || null, ultimos: ultimos.map(toConvex) };
  },

  'alinhamento:listPessoas': async (req) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const r = await pessoasComStatus(owner, today);
    return { ...r, hoje: today };
  },

  'alinhamento:listCiclos': async (req) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const [ciclos, registros] = await Promise.all([
      q(`SELECT ${CICLO_COLS} FROM aln_ciclos WHERE owner_email = $1 ORDER BY inicio DESC`, [owner]),
      loadRegistros(owner),
    ]);
    return { ciclos: ciclos.map((c) => cicloOut(c, today, placarCiclo(c, registros, today))), hoje: today };
  },

  // Ciclo: placar das 12 semanas, metas e projetos do ciclo.
  'alinhamento:getCiclo': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const c = await loadCiclo(owner, args.id);
    const [registros, metasPainel, projetos] = await Promise.all([
      loadRegistros(owner),
      painelMetas(req, owner, today),
      q(
        `SELECT id, titulo, icone, tipo, status, foco, ciclo_id FROM aln_projects WHERE owner_email = $1 AND (ciclo_id = $2 OR
           (ciclo_id IS NULL AND status IN ('planejado','em_andamento')))`,
        [owner, c.id]
      ),
    ]);
    const placar = placarCiclo(c, registros, today);
    const metas = metasPainel.metas.filter((m) => m.cicloId === c.id);
    return {
      ciclo: cicloOut(c, today, placar),
      semanas: placar.semanas,
      metas,
      projetos: projetos.filter((p) => p.ciclo_id === c.id).map(toConvex),
      // Projetos ativos sem ciclo: candidatos a entrar neste ciclo.
      projetosDisponiveis: projetos.filter((p) => !p.ciclo_id).map(toConvex),
      progressoMetas: metas.length ? clamp(media(metas.map((m) => m.calc.progresso))) : null,
    };
  },
};

// ── Mutations ────────────────────────────────────────────────────────────────

const num = (v, label, { min = 0, max = 1e12 } = {}) => {
  if (v === null || v === undefined || v === '') return null;
  const n = Number(v);
  if (!Number.isFinite(n) || n < min || n > max) throw httpError(`${label} inválido.`);
  return n;
};

export const alinhamentoVidaMutations = {
  // Check-in parcial: só os campos enviados mudam.
  'alinhamento:salvarCheckinDia': async (req, args) => {
    const owner = await requireOwner(req);
    const campos = {
      nivel: args.nivel !== undefined ? num(args.nivel, 'Energia', { min: 1, max: 5 }) : undefined,
      sono_horas: args.sonoHoras !== undefined ? num(args.sonoHoras, 'Sono', { max: 24 }) : undefined,
      exercicio_min: args.exercicioMin !== undefined ? num(args.exercicioMin, 'Exercício', { max: 1440 }) : undefined,
      descanso: args.descanso !== undefined ? !!args.descanso : undefined,
      autocuidado: args.autocuidado !== undefined ? !!args.autocuidado : undefined,
    };
    const cols = Object.keys(campos).filter((k) => campos[k] !== undefined);
    if (!cols.length) throw httpError('Nada para salvar.');
    await alinhamentoPool.query(
      `INSERT INTO aln_energy_checkins (owner_email, dia, ${cols.join(', ')})
       VALUES ($1, $2, ${cols.map((_, i) => `$${i + 3}`).join(', ')})
       ON CONFLICT (owner_email, dia) DO UPDATE SET ${cols.map((c) => `${c} = EXCLUDED.${c}`).join(', ')}`,
      [owner, optionalDate(args.dia, 'Dia') || todayStr(), ...cols.map((c) => campos[c])]
    );
    return { success: true };
  },

  'alinhamento:salvarFinancas': async (req, args) => {
    const owner = await requireOwner(req);
    const renda = num(args.rendaMensal, 'Renda');
    const reserva = num(args.reservaAtual, 'Reserva');
    const meses = args.reservaMetaMeses == null || args.reservaMetaMeses === '' ? null : Math.round(num(args.reservaMetaMeses, 'Meta', { min: 1, max: 60 }));
    await alinhamentoPool.query(
      `INSERT INTO aln_user_settings (owner_email, renda_mensal, reserva_atual, reserva_meta_meses) VALUES ($1, $2, $3, $4)
       ON CONFLICT (owner_email) DO UPDATE SET renda_mensal = EXCLUDED.renda_mensal, reserva_atual = EXCLUDED.reserva_atual,
         reserva_meta_meses = EXCLUDED.reserva_meta_meses, updated_at = NOW()`,
      [owner, renda, reserva, meses]
    );
    return { success: true };
  },

  'alinhamento:salvarPessoa': async (req, args) => {
    const owner = await requireOwner(req);
    const nome = String(args.nome || '').trim().slice(0, 120);
    if (!nome) throw httpError('Informe o nome.');
    const v = [
      nome,
      String(args.relacao || '').trim().slice(0, 60) || null,
      String(args.icone || '').trim().slice(0, 16) || null,
      args.frequenciaDias == null || args.frequenciaDias === '' ? null : Math.round(num(args.frequenciaDias, 'Frequência', { min: 1, max: 365 })),
      String(args.notas || '').trim() || null,
      args.trueFan === true,
    ];
    if (args.id) {
      const r = await q(
        `UPDATE aln_pessoas SET nome = $1, relacao = $2, icone = $3, frequencia_dias = $4, notas = $5, true_fan = $6
          WHERE id = $7 AND owner_email = $8 RETURNING id`,
        [...v, args.id, owner]
      );
      if (!r[0]) throw httpError('Pessoa não encontrada.', 404);
      return { _id: args.id };
    }
    const r = await q(
      'INSERT INTO aln_pessoas (owner_email, nome, relacao, icone, frequencia_dias, notas, true_fan) VALUES ($1,$2,$3,$4,$5,$6,$7) RETURNING id',
      [owner, ...v]
    );
    return { _id: r[0].id };
  },

  'alinhamento:removePessoa': async (req, args) => {
    const owner = await requireOwner(req);
    await q('DELETE FROM aln_pessoas WHERE id = $1 AND owner_email = $2', [args.id, owner]);
    return { success: true };
  },

  // Momento de qualidade com uma pessoa (ou sem pessoa: tempo para si / autocuidado).
  'alinhamento:registrarMomento': async (req, args) => {
    const owner = await requireOwner(req);
    if (args.pessoaId) {
      const p = await q('SELECT id FROM aln_pessoas WHERE id = $1 AND owner_email = $2', [args.pessoaId, owner]);
      if (!p[0]) throw httpError('Pessoa não encontrada.', 404);
    }
    const tipo = args.tipo || null;
    if (tipo && !['presencial', 'ligacao', 'mensagem', 'atividade', 'refeicao'].includes(tipo)) throw httpError('Tipo inválido.');
    const r = await q(
      `INSERT INTO aln_momentos (pessoa_id, owner_email, dia, minutos, tipo, descricao) VALUES ($1,$2,$3,$4,$5,$6) RETURNING id`,
      [
        args.pessoaId || null,
        owner,
        optionalDate(args.dia, 'Dia') || todayStr(),
        args.minutos == null || args.minutos === '' ? null : Math.round(num(args.minutos, 'Minutos', { max: 1440 })),
        tipo,
        String(args.descricao || '').trim() || null,
      ]
    );
    return { _id: r[0].id };
  },

  'alinhamento:removeMomento': async (req, args) => {
    const owner = await requireOwner(req);
    await q('DELETE FROM aln_momentos WHERE id = $1 AND owner_email = $2', [args.id, owner]);
    return { success: true };
  },

  // Novo ciclo de 12 semanas (+ semana 13 de revisão). Um ciclo ativo por vez.
  'alinhamento:createCiclo': async (req, args) => {
    const owner = await requireOwner(req);
    const ativo = await q(`SELECT id FROM aln_ciclos WHERE owner_email = $1 AND status = 'ativo'`, [owner]);
    if (ativo[0]) throw httpError('Já existe um ciclo ativo. Encerre-o (com a revisão) antes de começar outro.');
    const titulo = String(args.titulo || '').trim().slice(0, 255);
    if (!titulo) throw httpError('Dê um nome ao ciclo.');
    const inicio = optionalDate(args.inicio, 'Início') || todayStr();
    const r = await q(
      `INSERT INTO aln_ciclos (owner_email, titulo, inicio, fim, visao) VALUES ($1, $2, $3, $4, $5) RETURNING id`,
      [owner, titulo, inicio, addDaysStr(inicio, 90), String(args.visao || '').trim() || null]
    );
    return { _id: r[0].id };
  },

  'alinhamento:updateCiclo': async (req, args) => {
    const owner = await requireOwner(req);
    const c = await loadCiclo(owner, args.id);
    const pick = (k, col = k) => (args[k] !== undefined ? args[k] : c[col]);
    const status = pick('status');
    if (!['ativo', 'encerrado'].includes(status)) throw httpError('Status inválido.');
    const nota = pick('nota');
    const notaN = nota == null || nota === '' ? null : Math.round(num(nota, 'Nota', { min: 1, max: 5 }));
    const inicio = optionalDate(pick('inicio'), 'Início');
    await q(
      `UPDATE aln_ciclos SET titulo = $1, visao = $2, revisao = $3, aprendizados = $4, nota = $5, status = $6, inicio = $7,
         fim = $8, updated_at = NOW() WHERE id = $9 AND owner_email = $10`,
      [
        String(pick('titulo') || '').trim().slice(0, 255) || c.titulo,
        String(pick('visao') ?? '').trim() || null,
        String(pick('revisao') ?? '').trim() || null,
        String(pick('aprendizados') ?? '').trim() || null,
        notaN,
        status,
        inicio,
        addDaysStr(inicio, 90),
        c.id,
        owner,
      ]
    );
    return { _id: c.id };
  },

  'alinhamento:removeCiclo': async (req, args) => {
    const owner = await requireOwner(req);
    await q('DELETE FROM aln_ciclos WHERE id = $1 AND owner_email = $2', [args.id, owner]);
    return { success: true };
  },
};
