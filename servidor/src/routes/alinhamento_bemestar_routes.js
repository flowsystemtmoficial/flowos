// ============================================================
// alinhamento_bemestar_routes.js — Triforce: Bem-estar 🧘
//   Manutenção do bem-estar mental, físico e espiritual — Zona de Equilíbrio pela tríade da maestria
//   humana (corpo · mente · espírito). Reúne: KPIs do sono, diário de sonhos, diário de gratidão
//   (maiores alegrias e mais recentes) e fitness (corridas, treinos, água e alimentação).
//   A Rotina Vital e os Hábitos Essenciais vêm de alinhamento:listHabitos no app.
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { todayStr, requireOwner } from './alinhamento_routes.js';
import { addDaysStr } from './alinhamento_identidade_routes.js';
import { alinhamentoDiasQueries } from './alinhamento_dias_routes.js';
import { alinhamentoGratidaoQueries } from './alinhamento_gratidao_routes.js';
import { corridasPorDia } from './alinhamento_corridas_routes.js';
import { cerebroPool } from '../db_cerebro.js';
import { analisarSono } from './alinhamento_sono_estrategico.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const clamp = (n) => Math.max(0, Math.min(100, Math.round(n)));
const r1 = (n) => Math.round(n * 10) / 10;
const media = (l) => (l.length ? l.reduce((a, b) => a + b, 0) / l.length : null);
const pctDe = (l, f) => (l.length ? clamp((l.filter(f).length / l.length) * 100) : null);

// Hora "HH:MM" → minutos; para dormir, depois da meia-noite conta como +24h (ex.: 01:00 → 25:00).
const minutosHora = (h, noite = false) => {
  const [a, b] = h.split(':').map(Number);
  const m = a * 60 + b;
  return noite && a < 12 ? m + 1440 : m;
};
const hhmm = (m) => {
  const x = ((Math.round(m) % 1440) + 1440) % 1440;
  return `${String(Math.floor(x / 60)).padStart(2, '0')}:${String(x % 60).padStart(2, '0')}`;
};
const desvio = (l) => {
  const m = media(l);
  return l.length > 1 ? Math.sqrt(l.reduce((a, x) => a + (x - m) ** 2, 0) / l.length) : null;
};

function kpisSono(dias, meta) {
  const comSono = dias.filter((d) => d.horasSono != null);
  const ult7 = comSono.filter((d) => d.dia >= addDaysStr(todayStr(), -6));
  const dormir = comSono.filter((d) => d.horaDormi).map((d) => minutosHora(d.horaDormi, true));
  const acordar = comSono.filter((d) => d.horaAcordei).map((d) => minutosHora(d.horaAcordei));
  const dp = desvio(dormir);
  const m7 = media(ult7.map((d) => d.horasSono));
  const m30 = media(comSono.map((d) => d.horasSono));
  const alertas = [];
  if (m7 != null && m7 < meta - 1) alertas.push(`😴 Média de ${r1(m7)}h nos últimos 7 dias — ${r1(meta - m7)}h abaixo da meta.`);
  if (dp != null && dp > 60) alertas.push(`⏰ Horário de dormir varia ±${Math.round(dp)} min: regularidade é tão importante quanto a duração.`);
  const curtas = ult7.filter((d) => d.horasSono < meta - 1.5).length;
  if (curtas >= 2) alertas.push(`🔴 ${curtas} noite(s) de privação de sono nesta semana.`);
  return {
    metaHoras: meta,
    media7: m7 == null ? null : r1(m7),
    media30: m30 == null ? null : r1(m30),
    ciclosMedio: comSono.length ? r1(media(comSono.map((d) => d.ciclosSono || 0))) : null,
    pctNaMeta: pctDe(comSono, (d) => String(d.statusSono).startsWith('🟢')),
    horaDormirMedia: dormir.length ? hhmm(media(dormir)) : null,
    horaAcordarMedia: acordar.length ? hhmm(media(acordar)) : null,
    regularidadeMin: dp == null ? null : Math.round(dp),
    regularidade: dp == null ? '⚪ Sem dados' : dp <= 30 ? '🟢 Regular' : dp <= 60 ? '🟡 Irregular' : '🔴 Muito irregular',
    noitesRegistradas: comSono.length,
    noites: dias.slice(0, 30).map((d) => ({
      dia: d.dia,
      diaSemana: d.diaSemana,
      horas: d.horasSono,
      ciclos: d.ciclosSono,
      status: d.statusSono,
      dormi: d.horaDormi || null,
      acordei: d.horaAcordei || null,
      observacoes: d.observacoesSono || null,
    })),
    alertas,
  };
}

export const alinhamentoBemEstarQueries = {
  // Santuário do Sono: análise estratégica do sono em 30/90/180 dias (`args.dias`).
  'alinhamento:sonoEstrategico': async (req, args) => {
    await requireOwner(req);
    const dias = [30, 90, 180].includes(Number(args?.dias)) ? Number(args.dias) : 90;
    const today = todayStr();
    const lista = await alinhamentoDiasQueries['alinhamento:listDias'](req, { de: addDaysStr(today, -(dias - 1)), ate: today });
    const meta = lista.metas?.metaSonoH || 8;
    return { periodo: dias, ...analisarSono(lista.dias || [], meta, addDaysStr(today, -6)) };
  },
  'alinhamento:bemEstar': async (req) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const de30 = addDaysStr(today, -29);
    const de7 = addDaysStr(today, -6);
    const [lista, grat, recentes, diasGratidao, sonhos, corridas] = await Promise.all([
      alinhamentoDiasQueries['alinhamento:listDias'](req, { de: de30, ate: today }),
      alinhamentoGratidaoQueries['alinhamento:listGratidao'](req, {}),
      q(
        `SELECT gd.dia::text AS dia, g.id, g.titulo, g.icone, gd.nota FROM aln_gratidao_dias gd
           JOIN aln_gratidao g ON g.id = gd.gratidao_id WHERE gd.owner_email = $1 ORDER BY gd.dia DESC, gd.created_at DESC LIMIT 12`,
        [owner]
      ),
      q(`SELECT DISTINCT dia::text AS dia FROM aln_gratidao_dias WHERE owner_email = $1 AND dia >= $2::date`, [owner, de7]),
      q(
        `SELECT dia::text AS dia, sonho, observacoes_sono FROM aln_dias WHERE owner_email = $1 AND sonho IS NOT NULL
          ORDER BY dia DESC LIMIT 15`,
        [owner]
      ),
      corridasPorDia(owner, de7, today).catch(() => new Map()),
    ]);
    const dias = lista.dias || [];
    const m = lista.metas || {};
    const sem = dias.filter((d) => d.registrado && d.dia >= de7);
    const gratDias = new Set(diasGratidao.map((d) => d.dia));

    // ── Tríade da Maestria (últimos 7 dias registrados): vértices + conexões ──
    // Componente: { label, valor (0–100 | null) } — a nota é a média dos componentes com dados.
    const comp = (label, valor) => ({ label, valor: valor == null ? null : clamp(valor) });
    const nota = (cs) => {
      const v = cs.map((c) => c.valor).filter((x) => x != null);
      return v.length ? clamp(media(v)) : null;
    };
    const comGratidao = (d) => gratDias.has(d.dia) || !!d.gratidao;
    const corpoC = [
      comp('Sono na meta', media(sem.filter((d) => d.horasSono != null).map((d) => Math.min(100, (d.horasSono / (m.metaSonoH || 8)) * 100)))),
      comp('Água', media(sem.filter((d) => d.litros != null).map((d) => Math.min(100, (d.litros / (m.metaAguaL || 3)) * 100)))),
      comp('Dias de treino', pctDe(sem, (d) => d.rituais?.treinar)),
      comp('Refeições saudáveis', media(sem.filter((d) => d.refeicoes).map((d) => Math.min(100, ((d.refeicoesSaudaveis || 0) / d.refeicoes) * 100)))),
    ];
    const menteC = [
      comp('Meditação', pctDe(sem, (d) => d.meditar)),
      comp('Leitura', pctDe(sem, (d) => d.rituais?.leitura)),
      comp('Como me sinto', media(sem.filter((d) => d.comoMeSinto != null).map((d) => ((d.comoMeSinto - 1) / 4) * 100))),
      comp('Disciplina', media(sem.filter((d) => d.disciplina != null).map((d) => ((d.disciplina - 1) / 4) * 100))),
    ];
    const espiritoC = [
      comp('Gratidão', sem.length ? (sem.filter(comGratidao).length / sem.length) * 100 : null),
      comp('Visualização', pctDe(sem, (d) => d.rituais?.visualizacao)),
      comp('Meditação (manhã/noite)', pctDe(sem, (d) => d.meditacaoNoite || d.meditacaoManha)),
      comp('Mindset / propósito do dia', pctDe(sem, (d) => d.mindset || d.focoSemana)),
    ];
    const vertices = [
      { chave: 'corpo', titulo: 'Corpo', subtitulo: 'Bem-estar físico', emoji: '💪', componentes: corpoC,
        dica: 'Sono na meta, água, treino e refeições saudáveis.' },
      { chave: 'mente', titulo: 'Mente', subtitulo: 'Bem-estar mental', emoji: '🧠', componentes: menteC,
        dica: 'Meditação, leitura, como você se sente e disciplina.' },
      { chave: 'espirito', titulo: 'Espírito', subtitulo: 'Bem-estar espiritual', emoji: '🙏', componentes: espiritoC,
        dica: 'Gratidão, visualização, meditação e propósito do dia.' },
    ].map((v) => ({ ...v, score: nota(v.componentes) }));
    const V = Object.fromEntries(vertices.map((v) => [v.chave, v]));

    // Práticas que unem dois vértices (contexto extra: rituais e insights da semana).
    const [rituaisSem, insightsSem] = await Promise.all([
      q('SELECT COUNT(*) FILTER (WHERE pronta)::int AS prontas, COUNT(*)::int AS n FROM aln_ritual_execucoes WHERE owner_email = $1 AND dia >= $2::date', [
        owner,
        de7,
      ])
        .then((r) => r[0])
        .catch(() => ({ prontas: 0, n: 0 })),
      cerebroPool
        .query("SELECT COUNT(*)::int AS n FROM cer_notas WHERE owner_email = $1 AND created_at >= $2::date", [owner, de7])
        .then((r) => r.rows[0].n)
        .catch(() => 0),
    ]);
    const sonoBom = sem.filter((d) => String(d.statusSono).startsWith('🟢'));
    const conexoes = [
      {
        chave: 'corpo_mente', de: 'corpo', ate: 'mente', titulo: 'Alta Performance', emoji: '⚡',
        componentes: [
          comp('Treinou e executou bem (ação ≥ 70%)', sem.filter((d) => d.rituais?.treinar).length
            ? (sem.filter((d) => d.rituais?.treinar && d.scoreAcao >= 70).length / sem.filter((d) => d.rituais?.treinar).length) * 100
            : sem.length ? 0 : null),
          comp('Dormiu bem → dia produtivo', sonoBom.length
            ? (sonoBom.filter((d) => d.tempoProdutivo >= (m.metaProdutivoMin || 240) * 0.7).length / sonoBom.length) * 100
            : null),
          comp('Rituais de pré-performance (mente pronta)', rituaisSem.n ? Math.min(100, (rituaisSem.prontas / 3) * 100) : sem.length ? 0 : null),
        ],
        dica: {
          baixa: 'Treina, mas não converte em foco: faça um ritual de pré-performance logo após o treino e ataque a batalha vital do dia.',
          ok: 'Corpo e mente trabalhando juntos: mantenha treino + bloco de foco no mesmo período.',
        },
      },
      {
        chave: 'mente_espirito', de: 'mente', ate: 'espirito', titulo: 'Inteligência Infinita', emoji: '♾️',
        componentes: [
          comp('Meditação', pctDe(sem, (d) => d.meditar)),
          comp('Visualização', pctDe(sem, (d) => d.rituais?.visualizacao)),
          comp('Insights no Segundo Cérebro (3/semana)', Math.min(100, (insightsSem / 3) * 100)),
          comp('Dia guiado pela visão (mindset/foco)', pctDe(sem, (d) => d.mindset || d.focoSemana)),
        ],
        dica: {
          baixa: 'Pouca conexão entre o pensar e o propósito: medite/visualize 10 min e registre 1 insight ligado à sua visão infinita.',
          ok: 'Mente conectada ao propósito: suas ideias estão servindo à sua visão infinita.',
        },
      },
      {
        chave: 'corpo_espirito', de: 'corpo', ate: 'espirito', titulo: 'Intuição', emoji: '🔮',
        componentes: [
          comp('Sono reparador', sem.length ? (sonoBom.length / sem.length) * 100 : null),
          comp('Sonhos registrados', pctDe(sem, (d) => !!d.sonho)),
          comp('Meditação', pctDe(sem, (d) => d.meditar)),
          comp('Escuta do corpo ("como me sinto")', pctDe(sem, (d) => d.comoMeSinto != null)),
          comp('Gratidão', sem.length ? (sem.filter(comGratidao).length / sem.length) * 100 : null),
        ],
        dica: {
          baixa: 'Intuição fraca: priorize o sono, anote seus sonhos ao acordar e registre como o corpo se sente antes de decidir.',
          ok: 'Corpo e espírito em sintonia: confie mais na sua intuição nas decisões.',
        },
      },
    ].map((c) => {
      const pratica = nota(c.componentes);
      const a = V[c.de].score;
      const b = V[c.ate].score;
      // Forte só quando os dois lados estão fortes E existe a prática que os une.
      const score = pratica == null || a == null || b == null ? null : clamp(Math.sqrt(Math.min(a, b) * pratica));
      return { ...c, pratica, score, dica: score != null && score < 60 ? c.dica.baixa : c.dica.ok };
    });

    const comScore = vertices.filter((t) => t.score != null);
    const arestas = conexoes.filter((c) => c.score != null);
    const equilibrio = comScore.length
      ? clamp(media([...comScore.map((t) => t.score), ...arestas.map((c) => c.score)]))
      : null;
    let zona = '⚪ Registre seus dias para medir o equilíbrio.';
    if (comScore.length === 3) {
      const min = comScore.reduce((a, t) => (t.score < a.score ? t : a));
      const max = comScore.reduce((a, t) => (t.score > a.score ? t : a));
      const fraca = arestas.length ? arestas.reduce((a, c) => (c.score < a.score ? c : a)) : null;
      if (max.score - min.score > 20) {
        zona = `🟠 Fora da zona de equilíbrio: ${min.emoji} ${min.titulo} (${min.score}) está puxando para baixo — cuide dele primeiro.`;
      } else if (fraca && fraca.score < 50) {
        zona = `🟡 Vértices equilibrados, mas a conexão ${fraca.emoji} ${fraca.titulo} (${V[fraca.de].titulo} ↔ ${V[fraca.ate].titulo}) está fraca: ${fraca.score}.`;
      } else if (equilibrio >= 70) {
        zona = '🟢 Zona de equilíbrio: corpo, mente e espírito conectados.';
      } else {
        zona = '🟡 Equilibrado, mas com pouca energia: eleve os três juntos.';
      }
    }
    const triade = vertices;

    // ── Fitness ──
    const km = [...corridas.values()].reduce((a, c) => a + c.km, 0);
    const nCorridas = [...corridas.values()].reduce((a, c) => a + c.n, 0);
    const fitness = {
      corridas: nCorridas,
      km: r1(km),
      diasTreino: sem.filter((d) => d.rituais?.treinar).length,
      minutosTreino: sem.reduce((a, d) => a + (d.treinoMin || 0), 0),
      aguaMedia: sem.filter((d) => d.litros != null).length ? r1(media(sem.filter((d) => d.litros != null).map((d) => d.litros))) : null,
      metaAgua: m.metaAguaL,
      kcalMedia: sem.filter((d) => d.totalKcal != null).length ? Math.round(media(sem.filter((d) => d.totalKcal != null).map((d) => d.totalKcal))) : null,
      metaKcal: m.metaKcal,
      pctRefeicoesSaudaveis: (() => {
        const tot = sem.reduce((a, d) => a + (d.refeicoes || 0), 0);
        return tot ? clamp((sem.reduce((a, d) => a + (d.refeicoesSaudaveis || 0), 0) / tot) * 100) : null;
      })(),
    };

    return {
      triade,
      conexoes,
      equilibrio,
      zona,
      diasRegistrados7: sem.length,
      sono: kpisSono(dias.filter((d) => d.registrado), m.metaSonoH || 8),
      gratidao: {
        geral: grat.geral,
        maioresAlegrias: grat.itens.filter((i) => i.total > 0).slice(0, 6),
        recentes: recentes.map((r) => ({ dia: r.dia, _id: r.id, titulo: r.titulo, icone: r.icone, nota: r.nota })),
        textos: dias
          .filter((d) => d.gratidao)
          .slice(0, 5)
          .map((d) => ({ dia: d.dia, texto: d.gratidao })),
      },
      sonhos: sonhos.map((s) => ({ dia: s.dia, sonho: s.sonho, observacoes: s.observacoes_sono })),
      fitness,
    };
  },
};
