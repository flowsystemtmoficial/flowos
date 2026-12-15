// ============================================================
// alinhamento_mapa_routes.js — Triforce: Mapa de Decomposição de Metas 🎯
//   Pilares da Vida Significativa (pelo menos 1 meta por pilar) → por pilar, 4 anéis de dentro para fora:
//     ✅ Processos (batalhas/tarefas da semana) → 💪 Consistência (hábitos) → 🏆 Resultados (metas) → 🧭 Jornada (visões, sonhos, IDs)
//   Nível de transformação: a base sustenta o topo. Decomposição em macro e microciclos: Ano → Trimestre → Mês → Semana → Dia.
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { requireOwner, todayStr } from './alinhamento_routes.js';
import { addDaysStr, esperadosNaJanela, pilaresDoRegistro } from './alinhamento_identidade_routes.js';
import { segundaDe } from './alinhamento_semana_routes.js';
import { pilares, carregar, metaOut, cadeia, resolverAnuais } from './alinhamento_metas_planner_routes.js';

const qs = (sql, params) =>
  alinhamentoPool
    .query(sql, params)
    .then((r) => r.rows)
    .catch(() => []);
const pct = (a, b) => (b ? Math.round((a / b) * 100) : null);
const semaforo = (p) => (p == null ? '⚪' : p >= 80 ? '🟢' : p >= 50 ? '🟡' : '🔴');
const media = (xs) => {
  const v = xs.filter((x) => x != null);
  return v.length ? Math.round(v.reduce((a, b) => a + b, 0) / v.length) : null;
};
const ROTA_NIVEL = { anual: '/alinhamento/anos', trimestral: '/alinhamento/trimestre/revisao', mensal: '/alinhamento/resultados/mes', semanal: '/alinhamento/semanas' };

// Esperados de um hábito entre [de, ate] — mesma regra da tela de Pilares (dias fixos, frequência semanal, todo dia).
function esperados(h, de, ate) {
  const ini = h.criado > de ? h.criado : de;
  return ini > ate ? 0 : esperadosNaJanela(h, ini, ate);
}

const saudeRitmo = (st) => (st?.startsWith('🏆') || st?.startsWith('🟢') || st?.startsWith('⚪ Inicia') ? 100 : st?.startsWith('🟡') ? 80 : st?.startsWith('🔴') ? 35 : null);

export const alinhamentoMapaQueries = {
  'alinhamento:mapaDecomposicao': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const seg = segundaDe(today);
    const fimSem = addDaysStr(seg, 6);
    const mes = `${today.slice(0, 7)}-01`;
    const [pils, ctx, tarefas, habitos, cks, visoes, skills] = await Promise.all([
      pilares(owner),
      carregar(owner),
      qs(
        `SELECT t.id, t.titulo, t.pillar_id, t.pillar_ids, t.goal_id, t.vital, t.top3, t.batalha_id, t.feita_em::text AS feita_em,
                COALESCE(t.data_prevista, t.data_inicio)::text AS plan, g.pillar_id AS goal_pillar
           FROM aln_tasks t LEFT JOIN aln_goals g ON g.id = t.goal_id
          WHERE t.owner_email = $1 AND COALESCE(t.diaria, FALSE) = FALSE AND COALESCE(t.status, '') <> 'cancelado'
            AND (t.feita_em BETWEEN $2::date AND $3::date OR (t.feita_em IS NULL AND (t.vital OR t.top3 OR t.batalha_id IS NOT NULL OR COALESCE(t.data_prevista, t.data_inicio) <= $3::date)))`,
        [owner, seg, fimSem]
      ),
      qs(
        `SELECT t.id, t.titulo, t.pillar_id, t.pillar_ids, t.goal_id, t.dias_fixos, t.frequencia_semanal, t.created_at::date::text AS criado, g.pillar_id AS goal_pillar
           FROM aln_tasks t LEFT JOIN aln_goals g ON g.id = t.goal_id WHERE t.owner_email = $1 AND t.diaria AND t.ativo IS NOT FALSE`,
        [owner]
      ),
      qs(`SELECT task_id, dia::text AS dia FROM aln_task_checkins WHERE owner_email = $1 AND dia BETWEEN $2::date AND $3::date`, [owner, mes < seg ? mes : seg, today]),
      qs(`SELECT id, titulo, tipo, pillar_id, ativa FROM aln_visions WHERE owner_email = $1 AND ativa IS NOT FALSE`, [owner]),
      qs(`SELECT id, nome, pillar_id, goal_id FROM aln_skills WHERE owner_email = $1`, [owner]),
    ]);
    const { ano, anuais: todasAnuais } = resolverAnuais(ctx, args?.ano, !!args?.anoExplicito);
    const anuais = todasAnuais.filter((g) => !g.pausada);
    // Uma tarefa pode servir a vários pilares (pillar_ids) e herda o pilar da meta quando não tem um próprio.
    const pilaresDe = (x) => pilaresDoRegistro(x);
    const noPilar = (x, id) => (id ? pilaresDe(x).has(id) : pilaresDe(x).size === 0);
    const metasComProcesso = new Set([...tarefas, ...habitos].map((t) => t.goal_id).filter(Boolean));
    const visoesComMeta = new Set(ctx.rows.map((g) => g.vision_id).filter(Boolean));
    const goalVision = await qs(`SELECT DISTINCT vision_id FROM aln_goals WHERE owner_email = $1 AND vision_id IS NOT NULL`, [owner]);
    for (const v of goalVision) visoesComMeta.add(v.vision_id);

    const porPilar = [...pils, { id: null, nome: 'Sem pilar', emoji: '🏷', ordem: 999 }].map((p) => {
      // ✅ Processos (semana)
      const tp = tarefas.filter((t) => noPilar(t, p.id));
      const planejadas = tp.filter((t) => t.plan && t.plan >= seg && t.plan <= fimSem);
      const vencidas = tp.filter((t) => t.feita_em);
      const atrasadas = tp.filter((t) => !t.feita_em && t.plan && t.plan < today);
      const saudeProc = planejadas.length ? pct(planejadas.filter((t) => t.feita_em).length, planejadas.length) : vencidas.length ? 100 : atrasadas.length ? 0 : null;
      // 💪 Consistência (hábitos: semana e mês)
      const hp = habitos.filter((h) => noPilar(h, p.id));
      const espSem = hp.reduce((a, h) => a + esperados(h, seg, today), 0);
      const feitosSem = cks.filter((c) => c.dia >= seg && hp.some((h) => h.id === c.task_id)).length;
      const espMes = hp.reduce((a, h) => a + esperados(h, mes, today), 0);
      const feitosMes = cks.filter((c) => c.dia >= mes && hp.some((h) => h.id === c.task_id)).length;
      const saudeCons = pct(Math.min(feitosSem, espSem), espSem);
      // 🏆 Resultados (metas anuais do pilar)
      const metas = anuais.filter((g) => g.pillar_id === p.id).map((g) => ({ ...metaOut(g, ctx, today), cadeia: cadeia(g, ctx, today) }));
      const saudeRes = media(metas.map((m) => saudeRitmo(m.ritmo?.status) ?? m.progresso));
      // 🧭 Jornada (visões, sonhos, IDs e habilidades do pilar)
      const vp = visoes.filter((v) => v.pillar_id === p.id);
      const sp = skills.filter((s) => s.pillar_id === p.id);
      const saudeJor = vp.length ? pct(vp.filter((v) => visoesComMeta.has(v.id)).length, vp.length) : metas.length ? 50 : null;

      // Metas por tipo (níveis 1–4) do pilar: metas principais (sem meta-mãe) ativas do ano resolvido.
      const metasTipo = anuais
        .filter((g) => g.pillar_id === p.id && g.tipo_meta && !g.parent_id && !g.atingida_em)
        .map((g) => metaOut(g, ctx, today));
      const porTipo = (t) => metasTipo.filter((m) => m.tipo === t);
      // Pirâmide de cada resultado/jornada: o que o sustenta.
      const piramides = metasTipo
        .filter((m) => m.tipo === 'resultado' || m.tipo === 'jornada')
        .map((m) => ({
          _id: m._id,
          titulo: m.titulo,
          tipo: m.tipo,
          status: m.ritmo?.status,
          base: m.apoiadores,
          faltam: m.tipo === 'resultado'
            ? ['processo', 'consistencia'].filter((t) => !m.apoiadores.some((a) => a.tipo === t))
            : m.apoiadores.some((a) => a.tipo === 'resultado') ? [] : ['resultado'],
        }));

      // Nível de transformação (a base sustenta o topo)
      const transformacao = [];
      if (saudeRes != null && saudeRes < 60 && saudeCons != null && saudeCons < 60) transformacao.push(`🏆 Resultado ${semaforo(saudeRes)} porque a consistência está em ${saudeCons}%.`);
      if (saudeCons != null && saudeCons < 60 && saudeProc != null && saudeProc >= 80) transformacao.push('💪 Os processos andam, mas os hábitos não sustentam: proteja a rotina.');
      if (saudeRes != null && saudeRes >= 80 && saudeCons != null && saudeCons >= 80) transformacao.push('🌱 Base forte: processos e hábitos estão sustentando os resultados.');
      // Elos quebrados
      const elos = [];
      if (p.id && !metas.length) elos.push('🚨 Pilar sem meta (pelo menos 1 por pilar).');
      for (const m of metas) if (!metasComProcesso.has(m._id) && !(m.cadeia || []).length) elos.push(`🏆 "${m.titulo}" sem hábito nem processo: resultado sem consistência.`);
      const habSemMeta = hp.filter((h) => !h.goal_id).length;
      if (habSemMeta && metas.length) elos.push(`💪 ${habSemMeta} hábito(s) sem meta: ligue-os a um resultado.`);
      const tarSemMeta = tp.filter((t) => !t.goal_id && !t.batalha_id && (t.vital || t.top3)).length;
      if (tarSemMeta) elos.push(`✅ ${tarSemMeta} batalha(s) vital(is) sem meta: esforço que não leva a um resultado.`);
      for (const v of vp) if (!visoesComMeta.has(v.id)) elos.push(`🧭 "${v.titulo}" sem meta: jornada sem resultado.`);
      for (const pm of piramides) {
        if (pm.tipo === 'resultado' && pm.faltam.length) {
          elos.push(`🏆 "${pm.titulo}" sem ${pm.faltam.map((t) => (t === 'processo' ? 'meta de processo ✅' : 'meta de consistência 💪')).join(' e ')} sustentando.`);
        }
        if (pm.tipo === 'jornada' && pm.faltam.length) elos.push(`🧭 "${pm.titulo}" sem resultados 🏆 que a construam.`);
      }
      for (const m of [...porTipo('processo'), ...porTipo('consistencia')]) {
        if (!m.apoiaId) elos.push(`${m.tipoInfo?.emoji || '•'} "${m.titulo}" não sustenta nenhum resultado.`);
      }
      for (const m of porTipo('consistencia')) if (m.consistencia?.emRisco) elos.push(`⚠️ "${m.titulo}": sequência de ${m.consistencia.sequencia} dias em risco hoje.`);

      const aneis = [
        { chave: 'processos', emoji: '✅', titulo: 'Processos', saude: saudeProc,
          detalhe: `${vencidas.length} vencida(s) na semana${planejadas.length ? ` · ${planejadas.filter((t) => t.feita_em).length}/${planejadas.length} planejadas` : ''}${atrasadas.length ? ` · ${atrasadas.length} atrasada(s)` : ''}`,
          metas: porTipo('processo'),
          itens: [...tp].sort((a, b) => (a.feita_em ? 1 : 0) - (b.feita_em ? 1 : 0)).slice(0, 8).map((t) => ({ _id: t.id, titulo: t.titulo, feito: !!t.feita_em })), rota: '/alinhamento/acao' },
        { chave: 'consistencia', emoji: '💪', titulo: 'Consistência', saude: saudeCons,
          detalhe: espSem ? `${Math.min(feitosSem, espSem)}/${espSem} na semana · ${pct(Math.min(feitosMes, espMes), espMes) ?? '—'}% no mês` : `${hp.length} hábito(s)`,
          metas: porTipo('consistencia'),
          itens: hp.slice(0, 8).map((h) => ({ _id: h.id, titulo: h.titulo, feito: cks.some((c) => c.task_id === h.id && c.dia === today) })), rota: '/alinhamento/habitos' },
        { chave: 'resultados', emoji: '🏆', titulo: 'Resultados', saude: saudeRes,
          detalhe: `${metas.length} meta(s) · ${metas.filter((m) => m.ritmo?.status?.startsWith('🔴')).length} atrasada(s)`,
          metas: porTipo('resultado'),
          itens: metas.map((m) => ({ _id: m._id, titulo: m.titulo, feito: !!m.atingida, status: m.ritmo?.status })), rota: '/alinhamento/metas-planner' },
        { chave: 'jornada', emoji: '🧭', titulo: 'Jornada', saude: saudeJor,
          detalhe: `${vp.length} visão(ões)/sonho(s) · ${sp.length} habilidade(s)`,
          itens: [...vp.map((v) => ({ _id: v.id, titulo: v.titulo, tipo: v.tipo, feito: visoesComMeta.has(v.id) })), ...sp.slice(0, 4).map((s) => ({ _id: s.id, titulo: `🎓 ${s.nome}`, feito: !!s.goal_id }))],
          metas: porTipo('jornada'),
          rota: '/alinhamento/visoes' },
      ].map((a) => ({ ...a, status: a.saude == null ? '⚪' : semaforo(a.saude) }));

      const decomposicao = metas.map((m) => ({
        _id: m._id,
        titulo: m.titulo,
        unidade: m.unidade,
        niveis: [
          { ciclo: 'anual', alvo: m.alvo, valor: m.valor, status: m.ritmo?.status, rota: ROTA_NIVEL.anual },
          ...(m.cadeia || []).map((c) => ({ ciclo: c.ciclo, alvo: c.alvo, valor: c.valor, status: c.ritmo?.status, rota: ROTA_NIVEL[c.ciclo] })),
          { ciclo: 'diario', alvo: m.ritmo?.diarioReplanejado ?? null, valor: null, status: null, rota: '/alinhamento/acao' },
        ],
      }));

      const nota = media(aneis.map((a) => a.saude));
      return {
        _id: p.id,
        nome: p.nome,
        emoji: p.emoji,
        nota,
        status: nota == null ? '⚪ Sem dados' : `${semaforo(nota)} ${nota}%`,
        aneis,
        transformacao,
        elos,
        decomposicao,
        piramides,
        totais: { metas: metas.length, habitos: hp.length, processos: tp.length, visoes: vp.length },
      };
    }).filter((p) => p._id || p.totais.metas || p.totais.habitos || p.totais.processos);

    const semMeta = porPilar.filter((p) => p._id && !p.totais.metas);
    return {
      ano,
      pilares: porPilar,
      regra: { ok: !semMeta.length, texto: semMeta.length ? `🚨 Pilar(es) sem meta: ${semMeta.map((p) => p.nome).join(', ')}` : '✅ Pelo menos 1 meta em cada pilar' },
      geral: media(porPilar.filter((p) => p._id).map((p) => p.nota)),
    };
  },
};
