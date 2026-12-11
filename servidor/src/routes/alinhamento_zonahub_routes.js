// ============================================================
// alinhamento_zonahub_routes.js — Triforce: Zona de Alinhamento 🧭
//   A Jornada de Direcionamento, Autoconhecimento e Alinhamento da sua Visão Infinita com suas
//   Batalhas Diárias, pelos 8 Horizontes da clareza mental — visão sistêmica e maestria do planejamento.
//   Reúne: ID Pessoal, Vision Board, Pilares, Hábitos & Rotina, Grandes Sonhos, Metas, Habilidades
//   Valiosas, Planos de Ação, Calendário Vital, Planner Financeiro e Gamificação.
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { todayStr, requireOwner, optionalDate } from './alinhamento_routes.js';
import {
  addDaysStr,
  computeStats,
  painelIdentidades,
  sequenciaDias,
  xpDaConquista,
} from './alinhamento_identidade_routes.js';
import { alinhamentoVidaQueries, calcFinancas } from './alinhamento_vida_routes.js';
import { financeiroQueries } from './financeiro_routes.js';
import { financeiroPool } from '../db_financeiro.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const seguro = (fn) => fn().catch(() => null);
const AVATARES = [
  [1, '🌱 Iniciante'],
  [5, '🛡️ Aprendiz'],
  [10, '⚔️ Guerreiro'],
  [20, '🧙 Mestre'],
  [35, '👑 Lenda'],
];

// Segunda-feira da semana de `dia` (YYYY-MM-DD).
function segunda(dia) {
  const [y, m, d] = dia.split('-').map(Number);
  const dow = (new Date(Date.UTC(y, m - 1, d)).getUTCDay() + 6) % 7;
  return addDaysStr(dia, -dow);
}

// Fio de ouro: ID → visão/sonho → pilar → meta → plano → hábito/habilidade → batalha de hoje.
async function fiosDeOuro(owner) {
  const rows = await q(
    `SELECT g.id, g.titulo, g.progresso, g.foco,
            i.titulo AS id_titulo, i.icone AS id_icone,
            vi.declaracao AS visao_infinita,
            v.id AS sonho_id, v.titulo AS sonho, v.icone AS sonho_icone,
            pl.id AS pilar_id, pl.titulo AS pilar, pl.icone AS pilar_icone,
            p.id AS plano_id, p.titulo AS plano, p.icone AS plano_icone,
            (SELECT t.titulo FROM aln_tasks t WHERE t.owner_email = $1 AND t.diaria AND t.ativo IS NOT FALSE
               AND t.goal_id = g.id ORDER BY t.created_at LIMIT 1) AS habito,
            (SELECT s.nome FROM aln_skills s WHERE s.owner_email = $1 AND s.goal_id = g.id ORDER BY s.created_at LIMIT 1) AS habilidade,
            (SELECT t.id FROM aln_tasks t WHERE t.owner_email = $1 AND NOT t.diaria AND t.feita_em IS NULL
               AND COALESCE(t.status, '') <> 'cancelado'
               AND (t.goal_id = g.id OR (g.project_id IS NOT NULL AND t.project_id = g.project_id))
             ORDER BY t.top3 DESC, t.vital DESC, t.data_prevista ASC NULLS LAST LIMIT 1) AS batalha_id,
            (SELECT t.titulo FROM aln_tasks t WHERE t.owner_email = $1 AND NOT t.diaria AND t.feita_em IS NULL
               AND COALESCE(t.status, '') <> 'cancelado'
               AND (t.goal_id = g.id OR (g.project_id IS NOT NULL AND t.project_id = g.project_id))
             ORDER BY t.top3 DESC, t.vital DESC, t.data_prevista ASC NULLS LAST LIMIT 1) AS batalha
       FROM aln_goals g
       LEFT JOIN aln_visions v ON v.id = g.vision_id
       LEFT JOIN aln_visoes_infinitas vi ON vi.id = v.visao_infinita_id
       LEFT JOIN aln_pillars pl ON pl.id = COALESCE(g.pillar_id, v.pillar_id)
       LEFT JOIN aln_projects p ON p.id = g.project_id
       LEFT JOIN aln_identities i ON i.id = COALESCE(g.identity_id, v.identity_id)
      WHERE g.owner_email = $1 AND g.atingida_em IS NULL
      ORDER BY g.foco DESC, g.created_at DESC LIMIT 3`,
    [owner]
  );
  return rows.map((r) => {
    const elos = [
      { chave: 'visaoInfinita', label: 'Visão infinita', valor: r.visao_infinita, rota: '/alinhamento/visoes-infinitas' },
      { chave: 'id', label: 'ID', valor: r.id_titulo && `${r.id_icone || '🧬'} ${r.id_titulo}`, rota: '/alinhamento/ids' },
      { chave: 'sonho', label: 'Grande sonho', valor: r.sonho && `${r.sonho_icone || '🚀'} ${r.sonho}`, rota: r.sonho_id ? `/alinhamento/visoes/${r.sonho_id}` : '/alinhamento/visoes' },
      { chave: 'pilar', label: 'Pilar', valor: r.pilar && `${r.pilar_icone || '🏛️'} ${r.pilar}`, rota: r.pilar_id ? `/alinhamento/pilares/${r.pilar_id}` : '/alinhamento/pilares' },
      { chave: 'meta', label: 'Meta', valor: `🎯 ${r.titulo} · ${r.progresso || 0}%`, rota: `/alinhamento/metas/${r.id}` },
      { chave: 'plano', label: 'Plano de ação', valor: r.plano && `${r.plano_icone || '✅'} ${r.plano}`, rota: r.plano_id ? `/alinhamento/projetos/${r.plano_id}` : '/alinhamento/projetos' },
      { chave: 'processo', label: 'Hábito / habilidade', valor: [r.habito && `🔁 ${r.habito}`, r.habilidade && `🧠 ${r.habilidade}`].filter(Boolean).join(' · ') || null, rota: `/alinhamento/metas/${r.id}` },
      { chave: 'batalha', label: 'Batalha de hoje', valor: r.batalha && `⚔️ ${r.batalha}`, rota: r.batalha_id ? `/alinhamento/tarefas/${r.batalha_id}` : '/alinhamento/tarefas' },
    ];
    const quebrados = elos.filter((e) => !e.valor).map((e) => e.label);
    return {
      metaId: r.id,
      foco: r.foco,
      elos,
      integridade: Math.round(((elos.length - quebrados.length) / elos.length) * 100),
      quebrados,
    };
  });
}

export const alinhamentoZonaHubQueries = {
  // Visão geral: 8 horizontes + 11 módulos + fios de ouro (visão infinita → batalha diária).
  'alinhamento:zonaAlinhamento': async (req) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const [horizontes, cnt, fios, fin, painel] = await Promise.all([
      alinhamentoVidaQueries['alinhamento:horizontes'](req, {}),
      q(
        `SELECT
          (SELECT COUNT(*) FROM aln_identities WHERE owner_email = $1)::int AS ids,
          (SELECT COUNT(*) FROM aln_visions WHERE owner_email = $1 AND ativa AND data_conquista IS NULL)::int AS visoes,
          (SELECT COUNT(*) FROM aln_visions WHERE owner_email = $1 AND tipo = 'grande_sonho' AND ativa AND data_conquista IS NULL)::int AS sonhos,
          (SELECT COUNT(*) FROM aln_visions WHERE owner_email = $1 AND tipo = 'grande_sonho' AND data_conquista IS NOT NULL)::int AS sonhos_conquistados,
          (SELECT COUNT(*) FROM aln_pillars WHERE owner_email = $1)::int AS pilares,
          (SELECT COUNT(*) FROM aln_tasks WHERE owner_email = $1 AND diaria AND ativo IS NOT FALSE)::int AS habitos,
          (SELECT COUNT(*) FROM aln_task_checkins WHERE owner_email = $1 AND dia = $2::date)::int AS checkins_hoje,
          (SELECT COUNT(*) FROM aln_goals WHERE owner_email = $1 AND atingida_em IS NULL)::int AS metas,
          (SELECT COUNT(*) FROM aln_goals WHERE owner_email = $1 AND atingida_em IS NULL AND foco)::int AS metas_foco,
          (SELECT COUNT(*) FROM aln_skills WHERE owner_email = $1)::int AS skills,
          (SELECT COUNT(*) FROM aln_skills WHERE owner_email = $1 AND status = 'ativa')::int AS skills_ativas,
          (SELECT COUNT(*) FROM aln_projects WHERE owner_email = $1 AND status NOT IN ('concluido','cancelado','pausado'))::int AS planos,
          (SELECT COUNT(*) FROM aln_tasks WHERE owner_email = $1 AND NOT diaria AND feita_em IS NULL AND COALESCE(status,'') <> 'cancelado'
             AND COALESCE(data_prevista, data_inicio) BETWEEN $2::date AND ($2::date + 6))::int AS agenda7,
          (SELECT COUNT(*) FROM aln_tasks WHERE owner_email = $1 AND NOT diaria AND vital AND feita_em IS NULL
             AND COALESCE(status,'') <> 'cancelado')::int AS vitais_abertas`,
        [owner, today]
      ),
      fiosDeOuro(owner),
      seguro(() => calcFinancas(req, owner)),
      painelIdentidades(req, owner, today),
    ]);
    const c = cnt[0];
    const g = computeStats(painel.registros, today);
    const h = Object.fromEntries((horizontes.horizontes || []).map((x) => [x.chave, x]));
    const saude = (k) => h[k]?.saude ?? null;
    const modulos = [
      { chave: 'id', titulo: 'ID Pessoal', emoji: '🧬', horizonte: 8, rota: '/alinhamento/ids', destaque: `${c.ids} identidade(s)`, saude: saude('valores') },
      { chave: 'visionBoard', titulo: 'Vision Board', emoji: '✨', horizonte: 7, rota: '/alinhamento/visoes', destaque: `${c.visoes} visão(ões) ativas`, saude: saude('visoes_infinitas') },
      { chave: 'pilares', titulo: 'Pilares', emoji: '🏛️', horizonte: 6, rota: '/alinhamento/pilares', destaque: `${c.pilares} pilar(es)`, saude: saude('areas') },
      { chave: 'habitos', titulo: 'Hábitos & Rotina', emoji: '🧘', horizonte: 5, rota: '/alinhamento/habitos', destaque: `${c.habitos} ativos · ${c.checkins_hoje} feitos hoje`, saude: saude('habitos') },
      { chave: 'sonhos', titulo: 'Grandes Sonhos', emoji: '🚀', horizonte: 4, rota: '/alinhamento/visoes', destaque: `${c.sonhos} em jornada · ${c.sonhos_conquistados} conquistado(s)`, saude: saude('sonhos') },
      { chave: 'metas', titulo: 'Metas', emoji: '🎯', horizonte: 4, rota: '/alinhamento/metas', destaque: `${c.metas} abertas · ${c.metas_foco} em foco`, saude: saude('sonhos') },
      { chave: 'habilidades', titulo: 'Habilidades Valiosas', emoji: '🧠', horizonte: 3, rota: '/alinhamento/habilidades', destaque: `${c.skills_ativas} em aprendizado de ${c.skills}`, saude: saude('habilidades') },
      { chave: 'planos', titulo: 'Planos de Ação', emoji: '✅', horizonte: 2, rota: '/alinhamento/projetos', destaque: `${c.planos} em execução`, saude: saude('projetos') },
      { chave: 'calendario', titulo: 'Calendário Vital', emoji: '🗓️', horizonte: 1, rota: '/alinhamento/calendario', destaque: `${c.agenda7} batalha(s) nos próximos 7 dias · ${c.vitais_abertas} vitais abertas`, saude: saude('acoes') },
      {
        chave: 'financeiro',
        titulo: 'Planner Financeiro',
        emoji: '💰',
        horizonte: null,
        rota: '/alinhamento/planner-financeiro',
        destaque: fin?.compromissoMensal != null ? `Compromisso mensal R$ ${Math.round(fin.compromissoMensal)}` : 'Configure renda, reserva e contas',
        saude: fin?.score ?? null,
      },
      { chave: 'bemEstar', titulo: 'Bem-estar', emoji: '🧘', horizonte: null, rota: '/alinhamento/bem-estar', destaque: 'Corpo · mente · espírito — zona de equilíbrio', saude: null },
      { chave: 'gamificacao', titulo: 'Gamificação', emoji: '🏆', horizonte: null, rota: '/alinhamento/gamificacao', destaque: `Nível ${g.nivel} · ${g.statusAvatar} · ${g.xpTotal} XP`, saude: null },
    ];
    return {
      horizontes,
      modulos,
      fios,
      gamificacao: {
        xpTotal: g.xpTotal,
        nivel: g.nivel,
        statusAvatar: g.statusAvatar,
        xpNoNivel: g.xpNoNivel,
        xpProximoNivel: g.xpProximoNivel,
      },
    };
  },

  // Calendário Vital: { de?, dias? } → por dia: batalhas/tarefas, eventos, hábitos programados, metas, prazos e contas.
  'alinhamento:calendarioVital': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const de = optionalDate(args?.de, 'Início') || segunda(today);
    const n = Math.max(1, Math.min(42, Math.round(Number(args?.dias) || 7)));
    const ate = addDaysStr(de, n - 1);
    const [tarefas, habitos, checkins, metas, projetos, fin] = await Promise.all([
      q(
        `SELECT id, titulo, vital, top3, evento, horario, feita_em::text AS feita_em, status,
                COALESCE(data_prevista, data_inicio)::text AS dia, data_fim::text AS data_fim
           FROM aln_tasks WHERE owner_email = $1 AND NOT diaria AND COALESCE(status,'') <> 'cancelado'
            AND (COALESCE(data_prevista, data_inicio) BETWEEN $2::date AND $3::date
                 OR (evento AND data_inicio <= $3::date AND data_fim >= $2::date)
                 OR feita_em BETWEEN $2::date AND $3::date)`,
        [owner, de, ate]
      ),
      q(
        `SELECT id, titulo, dias_fixos, horario, frequencia_semanal FROM aln_tasks
          WHERE owner_email = $1 AND diaria AND ativo IS NOT FALSE`,
        [owner]
      ),
      q('SELECT task_id, dia::text AS dia FROM aln_task_checkins WHERE owner_email = $1 AND dia BETWEEN $2::date AND $3::date', [
        owner,
        de,
        ate,
      ]),
      q(
        `SELECT id, titulo, data_alvo::text AS dia FROM aln_goals
          WHERE owner_email = $1 AND atingida_em IS NULL AND data_alvo BETWEEN $2::date AND $3::date`,
        [owner, de, ate]
      ),
      q(
        `SELECT id, titulo, icone, prazo::text AS dia FROM aln_projects
          WHERE owner_email = $1 AND status NOT IN ('concluido','cancelado') AND prazo BETWEEN $2::date AND $3::date`,
        [owner, de, ate]
      ),
      seguro(() => financeiroQueries['financeiro:listSaidas'](req, {})),
    ]);
    const feitos = new Set(checkins.map((c) => `${c.task_id}:${c.dia}`));
    const dias = [];
    for (let i = 0; i < n; i++) {
      const dia = addDaysStr(de, i);
      const [y, m, d] = dia.split('-').map(Number);
      const dow = (new Date(Date.UTC(y, m - 1, d)).getUTCDay() + 6) % 7;
      const itens = [];
      for (const t of tarefas) {
        const noDia = t.evento && t.data_fim ? t.dia <= dia && t.data_fim >= dia : (t.feita_em || t.dia) === dia || t.dia === dia;
        if (!noDia) continue;
        itens.push({
          tipo: t.evento ? 'evento' : 'tarefa',
          id: t.id,
          titulo: t.titulo,
          vital: t.vital,
          top3: t.top3,
          horario: t.horario,
          feito: !!t.feita_em,
          atrasado: !t.feita_em && t.dia < today,
          rota: `/alinhamento/tarefas/${t.id}`,
        });
      }
      for (const h of habitos) {
        const fixos = String(h.dias_fixos || '').split(',').filter(Boolean).map(Number);
        const programado = fixos.length ? fixos.includes(dow) : !h.frequencia_semanal || h.frequencia_semanal >= 7;
        if (!programado && !feitos.has(`${h.id}:${dia}`)) continue;
        itens.push({ tipo: 'habito', id: h.id, titulo: h.titulo, horario: h.horario, feito: feitos.has(`${h.id}:${dia}`), rota: `/alinhamento/habitos/${h.id}` });
      }
      for (const g of metas.filter((x) => x.dia === dia)) itens.push({ tipo: 'meta', id: g.id, titulo: `🎯 ${g.titulo}`, rota: `/alinhamento/metas/${g.id}` });
      for (const p of projetos.filter((x) => x.dia === dia)) {
        itens.push({ tipo: 'prazo', id: p.id, titulo: `${p.icone || '✅'} Estimativa: ${p.titulo}`, rota: `/alinhamento/projetos/${p.id}` });
      }
      for (const s of fin?.saidas || []) {
        if (s.proximoVencimento !== dia || s.quitado) continue;
        itens.push({ tipo: 'conta', id: s._id, titulo: `💸 ${s.descricao}`, valor: s.valorMensal ?? null, feito: !!s.pagoEsteMes, rota: '/financeiro/saidas' });
      }
      const ordem = { evento: 0, tarefa: 1, habito: 2, meta: 3, prazo: 4, conta: 5 };
      itens.sort((a, b) => (a.horario || '99') .localeCompare(b.horario || '99') || ordem[a.tipo] - ordem[b.tipo] || (b.vital ? 1 : 0) - (a.vital ? 1 : 0));
      dias.push({
        dia,
        hoje: dia === today,
        itens,
        vitais: itens.filter((x) => x.tipo === 'tarefa' && x.vital).length,
      });
    }
    return { de, ate, dias };
  },

  // Planner Financeiro: segurança financeira + contas do mês + dinheiro dos planos de ação e metas.
  'alinhamento:plannerFinanceiro': async (req, args) => {
    const owner = await requireOwner(req);
    const mes = (args?.mes && /^\d{4}-\d{2}$/.test(args.mes)) ? args.mes : null;
    const [financas, fin, entradasData, projetos, metas, categoriasData, investimentosData, planejamentosData, contasData] = await Promise.all([
      calcFinancas(req, owner, mes),
      seguro(() => financeiroQueries['financeiro:listSaidas'](req, mes ? { mes } : {})),
      seguro(() => financeiroQueries['financeiro:listEntradas'](req, mes ? { mes } : {})),
      q(
        `SELECT id, titulo, icone, orcamento::float8 AS orcamento, investido::float8 AS investido FROM aln_projects
          WHERE owner_email = $1 AND status NOT IN ('concluido','cancelado') AND (orcamento IS NOT NULL OR investido IS NOT NULL)
          ORDER BY orcamento DESC NULLS LAST`,
        [owner]
      ),
      q(
        `SELECT id, titulo, orcamento::float8 AS orcamento, investido::float8 AS investido FROM aln_goals
          WHERE owner_email = $1 AND atingida_em IS NULL AND (orcamento IS NOT NULL OR investido IS NOT NULL)
          ORDER BY orcamento DESC NULLS LAST`,
        [owner]
      ),
      seguro(() => financeiroQueries['financeiro:listCategorias'](req, mes ? { mes } : {})),
      seguro(() => financeiroQueries['financeiro:listInvestimentos'](req, mes ? { mes } : {})),
      seguro(() => financeiroQueries['financeiro:listPlanejamentos'](req, {})),
      seguro(() => financeiroQueries['financeiro:listContas'](req, mes ? { mes } : {})),
    ]);
    const soma = (l, k) => Math.round(l.reduce((a, x) => a + (Number(x[k]) || 0), 0) * 100) / 100;
    const proximas = (fin?.saidas || [])
      .filter((s) => !s.quitado && s.proximoVencimento)
      .sort((a, b) => a.proximoVencimento.localeCompare(b.proximoVencimento))
      .slice(0, 8)
      .map((s) => ({
        _id: s._id,
        descricao: s.descricao,
        categoria: s.categoria || 'Outros',
        subcategoria: s.subcategoria || null,
        valor: s.valorMensal ?? null,
        dia: s.proximoVencimento,
        status: s.statusPagamento || null,
        formaPagamento: s.formaPagamento || 'pix',
        saiuDaConta: !!s.saiuDaConta,
        parcelado: !!s.parcelado,
        totalParcelas: s.totalParcelas || null,
        parcelasPagas: s.parcelasPagas || 0,
        significado: s.significado || 0,
      }));
    const orcadoPlanos = soma(projetos, 'orcamento') + soma(metas, 'orcamento');
    const investidoPlanos = soma(projetos, 'investido') + soma(metas, 'investido');
    const alertas = [...(financas.alertas || [])];
    if (financas.rendaMensal && orcadoPlanos - investidoPlanos > financas.rendaMensal * 3) {
      alertas.push('🎯 O que falta investir nos planos passa de 3 meses de renda: priorize os planos em foco.');
    }

    const totalEntradas = entradasData?.totalMes || 0;
    const totalEntradasRecebidas = entradasData?.totalRecebido || 0;
    const totalEntradasPrevistas = entradasData?.totalPrevisto || 0;
    const compromisso = fin?.resumo?.compromissoMensal || 0;
    const pagoNoMes = fin?.resumo?.pagoNoMes || 0;
    const saldoPrevisto = Math.round((totalEntradas - compromisso) * 100) / 100;
    const saldoRealizado = Math.round((totalEntradasRecebidas - pagoNoMes) * 100) / 100;

    // === CÁLCULO DO RELATÓRIO MENSAL & ANUAL (NOTION DB) ===
    const mesRefStr = mes || fin?.resumo?.mesReferencia || entradasData?.mesReferencia || todayStr().slice(0, 7);
    const anoRef = mesRefStr.slice(0, 4);
    const mesNum = mesRefStr.slice(5, 7);
    const hojeStr = todayStr();
    const anoHoje = hojeStr.slice(0, 4);
    const mesHoje = hojeStr.slice(5, 7);

    // Consulta acumulados anuais em paralelo de forma segura
    const [rendaAnoRes, saidasAnoRes, investAnoRes] = await Promise.all([
      financeiroPool.query(
        `SELECT COALESCE(SUM(valor), 0)::float8 AS total
           FROM fin_incomes
          WHERE owner_email = $1 AND to_char(data, 'YYYY') = $2`,
        [owner, anoRef]
      ).catch(() => ({ rows: [{ total: 0 }] })),
      financeiroPool.query(
        `SELECT COALESCE(SUM(valor), 0)::float8 AS total
           FROM fin_expense_payments
          WHERE owner_email = $1 AND to_char(pago_em, 'YYYY') = $2`,
        [owner, anoRef]
      ).catch(() => ({ rows: [{ total: 0 }] })),
      financeiroPool.query(
        `SELECT COALESCE(SUM(valor), 0)::float8 AS total
           FROM fin_investments
          WHERE owner_email = $1 AND to_char(data, 'YYYY') = $2`,
        [owner, anoRef]
      ).catch(() => ({ rows: [{ total: 0 }] })),
    ]);

    // Último dia do mês
    const ultimoDiaNum = new Date(Number(anoRef), Number(mesNum), 0).getDate();
    const dataFechamento = `${anoRef}-${mesNum}-${String(ultimoDiaNum).padStart(2, '0')}`;
    const dataFechamentoFormatada = `${String(ultimoDiaNum).padStart(2, '0')}/${mesNum}/${anoRef}`;

    // Orçamento do mês
    const orcamentoCategorias = (categoriasData?.categorias || []).reduce(
      (acc, c) => acc + (Number(c.orcamentoMensal) || 0),
      0
    );
    // Se o usuário já cadastrou orçamentos nas categorias, usa a soma; caso contrário, usa 7000.0 (como o print do Notion do usuário)
    const orcamentoMes = Math.round((orcamentoCategorias > 0 ? orcamentoCategorias : 7000.0) * 100) / 100;

    const rendaMes = totalEntradas;
    const investimentosMes = investimentosData?.totalMes || 0;
    const totalSaidasMes = compromisso > 0 ? compromisso : pagoNoMes;
    const balancoMensal = Math.round((rendaMes - totalSaidasMes - investimentosMes) * 100) / 100;
    const positivo = balancoMensal >= 0;

    // Canais de saída do mês (Cartões, Contas Fixas, Outras saídas)
    const cartoesMap = new Map();
    let saidasCreditoTotal = 0;
    let contasFixasTotal = 0;
    let outrasSaidasTotal = 0;

    for (const s of (fin?.saidas || [])) {
      let v = 0;
      if (s.pagoEsteMes) {
        v = s.valorMensal;
      } else if (!s.quitado && (s.venceEsteMes || s.statusPagamento === 'atrasado')) {
        v = s.valorMensal;
      } else if (!s.quitado && s.recorrencia !== 'unica') {
        v = s.parcelado ? s.valorMensal : s.valorMensalEquivalente;
      }

      if (v > 0) {
        if (s.inclusoCartao) {
          saidasCreditoTotal += v;
          const cNome = (s.cartaoNome && s.cartaoNome.trim()) ? s.cartaoNome.trim() : 'Cartão 1';
          cartoesMap.set(cNome, Math.round(((cartoesMap.get(cNome) || 0) + v) * 100) / 100);
        } else if (s.recorrencia === 'mensal' || s.recorrencia === 'fixa') {
          contasFixasTotal += v;
        } else {
          outrasSaidasTotal += v;
        }
      }
    }

    const cartoesLista = [...cartoesMap.entries()].map(([nome, valor]) => ({ nome, valor }));
    const cartao1 = cartoesLista[0] || null;
    const cartao2 = cartoesLista[1] || null;

    // Métricas diárias
    const custoDiario = ultimoDiaNum > 0 ? Math.round((totalSaidasMes / ultimoDiaNum) * 100) / 100 : 0;
    const ganhoDiario = ultimoDiaNum > 0 ? Math.round((rendaMes / ultimoDiaNum) * 100) / 100 : 0;

    // Métricas temporais
    const triNum = Math.ceil(Number(mesNum) / 3);
    const triAtual = Math.ceil(Number(mesHoje) / 3);
    const esteAno = anoRef === anoHoje;
    const esteMes = anoRef === anoHoje && mesNum === mesHoje;
    const esteTrimestre = anoRef === anoHoje && triNum === triAtual;

    // Métricas Anuais
    const rendaAnual = Math.round((Number(rendaAnoRes.rows[0]?.total) || 0) * 100) / 100;
    const saidasAno = Math.round((Number(saidasAnoRes.rows[0]?.total) || 0) * 100) / 100;
    const investimentosAno = Math.round((Number(investAnoRes.rows[0]?.total) || 0) * 100) / 100;
    const balancoAnual = Math.round((rendaAnual - saidasAno - investimentosAno) * 100) / 100;
    const mesesDecorridos = esteAno ? Math.max(1, Number(mesHoje)) : 12;
    const rendaMediaAnual = Math.round((rendaAnual / mesesDecorridos) * 100) / 100;
    const mediaAnualSaidas = Math.round((saidasAno / mesesDecorridos) * 100) / 100;

    const relatorio = {
      tipo: 'Mensal',
      positivo,
      data: dataFechamento,
      dataFormatada: dataFechamentoFormatada,
      orcamentoMes,
      renda: rendaMes,
      investimentosMes,
      orcamentoUsado: totalSaidasMes,
      orcamentoUsadoPct: orcamentoMes > 0 ? Math.round((totalSaidasMes / orcamentoMes) * 100) : 0,
      totalSaidas: totalSaidasMes,
      balancoMensal,
      conta: 'Principal',
      contasFixas: Math.round(contasFixasTotal * 100) / 100,
      cartao1Nome: cartao1 ? cartao1.nome : null,
      cartao1Valor: cartao1 ? cartao1.valor : 0,
      cartao2Nome: cartao2 ? cartao2.nome : null,
      cartao2Valor: cartao2 ? cartao2.valor : 0,
      outrasSaidas: Math.round(outrasSaidasTotal * 100) / 100,
      saidasCredito: Math.round(saidasCreditoTotal * 100) / 100,
      custoDiario,
      ganhoDiario,
      ano: Number(anoRef),
      esteAno,
      mesNumero: mesNum,
      esteMes,
      trimestre: triNum,
      esteTrimestre,
      rendaAnual,
      rendaMediaAnual,
      saidasAno,
      mediaAnualSaidas,
      balancoAnual,
      investimentosAno,
    };

    return {
      mesReferencia: mes || fin?.resumo?.mesReferencia || entradasData?.mesReferencia || todayStr().slice(0, 7),
      financas,
      resumoMes: fin?.resumo || null,
      categorias: categoriasData?.categorias || [],
      entradas: {
        totalMes: totalEntradas,
        totalRecebido: totalEntradasRecebidas,
        totalPrevisto: totalEntradasPrevistas,
        saldoPrevisto,
        saldoRealizado,
        itens: entradasData?.itens || [],
      },
      investimentos: {
        totalMes: investimentosData?.totalMes || 0,
        totalInvestidoNaConta: investimentosData?.totalInvestidoNaConta || 0,
        totalSaiuDaConta: investimentosData?.totalSaiuDaConta || 0,
        totalPendente: investimentosData?.totalPendente || 0,
        porSubcategoria: investimentosData?.porSubcategoria || [],
        porInstituicao: investimentosData?.porInstituicao || [],
        itens: investimentosData?.itens || [],
      },
      relatorio,
      planejamentos: planejamentosData || {
        itens: [],
        ativos: [],
        concluidos: [],
        resumo: {
          totalPlanejado: 0,
          totalEconomizado: 0,
          totalInvestido: 0,
          totalGuardado: 0,
          totalFalta: 0,
          totalReservaMensalNecessaria: 0,
          totalItens: 0,
          totalAtivos: 0,
          totalConcluidos: 0,
        },
      },
      contas: contasData || {
        itens: [],
        ativas: [],
        resumo: {
          totalSaldo: 0,
          totalCreditoDisponivel: 0,
          totalInvestido: 0,
          totalEntradas: 0,
          totalSaidas: 0,
          totalPatrimonioLiquido: 0,
          totalContas: 0,
          totalAtivas: 0,
        },
      },
      proximas,
      planos: { projetos: projetos.map(toConvex), metas: metas.map(toConvex), orcado: orcadoPlanos, investido: investidoPlanos },
      alertas,
    };
  },

  // Gamificação: XP e nível global, avatar por ID, sequências, conquistas e missões da semana.
  'alinhamento:gamificacao': async (req) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const seg = segunda(today);
    const [painel, conquistas, missoes] = await Promise.all([
      painelIdentidades(req, owner, today),
      q(
        `SELECT id, titulo, tipo, dificuldade, data::text AS data FROM aln_achievements
          WHERE owner_email = $1 ORDER BY data DESC NULLS LAST, created_at DESC LIMIT 6`,
        [owner]
      ),
      q(
        `SELECT
          (SELECT COUNT(*) FROM aln_tasks WHERE owner_email = $1 AND NOT diaria AND vital AND feita_em >= $2::date)::int AS vitais,
          (SELECT COUNT(*) FROM aln_fechamentos WHERE owner_email = $1 AND dia >= $2::date)::int AS fechamentos,
          (SELECT COUNT(*) FROM aln_diario_performance WHERE owner_email = $1 AND dia >= $2::date)::int AS diarios,
          (SELECT COUNT(*) FROM aln_ritual_execucoes WHERE owner_email = $1 AND dia >= $2::date)::int AS rituais,
          (SELECT COUNT(*) FROM aln_contribuicoes WHERE owner_email = $1 AND dia >= $2::date)::int AS contribuicoes,
          (SELECT COUNT(*) FROM aln_task_checkins WHERE owner_email = $1 AND dia >= $2::date)::int AS checkins`,
        [owner, seg]
      ),
    ]);
    const g = computeStats(painel.registros, today);
    const habitos = painel.registros.tarefa.filter((t) => t.diaria && t.ativo !== false);
    const porTarefa = new Map();
    for (const c of painel.registros.checkin || []) {
      if (!porTarefa.has(c.task_id)) porTarefa.set(c.task_id, []);
      porTarefa.get(c.task_id).push(c.dia);
    }
    const sequencias = habitos
      .map((h) => ({ _id: h.id, titulo: h.titulo, dias: sequenciaDias(porTarefa.get(h.id) || [], today, h) }))
      .filter((s) => s.dias > 0)
      .sort((a, b) => b.dias - a.dias)
      .slice(0, 5);
    const m = missoes[0];
    const missao = (chave, titulo, feito, alvo, xp) => ({ chave, titulo, feito: Math.min(feito, alvo), alvo, xp, completa: feito >= alvo });
    const proximoAvatar = AVATARES.find(([nv]) => nv > g.nivel) || null;
    return {
      global: {
        xpTotal: g.xpTotal,
        nivel: g.nivel,
        xpNoNivel: g.xpNoNivel,
        xpProximoNivel: g.xpProximoNivel,
        xpRestante: g.xpRestante,
        statusAvatar: g.statusAvatar,
        proximoAvatar: proximoAvatar ? { nivel: proximoAvatar[0], titulo: proximoAvatar[1] } : null,
        fontes: [
          { titulo: '⚔️ Batalhas vitais', xp: g.xpTarefasVitais },
          { titulo: '✅ Tarefas', xp: g.xpTarefas },
          { titulo: '⏱ Tempo de execução', xp: g.xpTempo },
          { titulo: '🎯 Metas', xp: g.xpMetas },
          { titulo: '🏆 Conquistas e marcos', xp: g.xpConquistas + g.xpMarcos },
          { titulo: '🧠 Conhecimento', xp: g.xpConhecimento },
          { titulo: '🔥 Sequências', xp: g.xpSequencia },
          { titulo: '🧭 Bônus de alinhamento', xp: g.xpAlinhamento },
          { titulo: '🎁 Bônus surpresa', xp: g.xpSurpresa },
        ].filter((f) => f.xp > 0),
      },
      ids: painel.identidades.map((i) => ({
        _id: i._id,
        titulo: i.titulo,
        icone: i.icone,
        nivel: i.stats.nivel,
        statusAvatar: i.stats.statusAvatar,
        xpTotal: i.stats.xpTotal,
        xpNoNivel: i.stats.xpNoNivel,
        xpProximoNivel: i.stats.xpProximoNivel,
      })),
      sequencias,
      conquistas: conquistas.map((c) => ({ ...toConvex(c), xp: xpDaConquista(c) })),
      missoes: [
        missao('vitais', '⚔️ Vencer 5 batalhas vitais', m.vitais, 5, 100),
        missao('checkins', '🔁 Cumprir 15 hábitos', m.checkins, 15, 75),
        missao('fechamentos', '🌙 Fechar o dia 5 vezes', m.fechamentos, 5, 50),
        missao('diarios', '📓 Registrar 1 performance no diário', m.diarios, 1, 30),
        missao('rituais', '🎬 Executar 2 rituais de pré-performance', m.rituais, 2, 30),
        missao('contribuicoes', '👥 Contribuir com alguém 2 vezes', m.contribuicoes, 2, 40),
      ],
      avatares: AVATARES.map(([nivel, titulo]) => ({ nivel, titulo })),
    };
  },
};
