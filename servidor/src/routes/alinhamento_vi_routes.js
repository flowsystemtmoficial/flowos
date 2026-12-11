// ============================================================
// alinhamento_vi_routes.js — Triforce: Horizonte 7 · As 3 Visões Infinitas 👁
//   🏛 Legado · 🌍 Experiências de vida · 🦋 Transformação pessoal
// Cada visão passa pelos 5 pilares (transformadora, inclusiva, direcionada a servir,
// resiliente, idealista) + teste do serviço e teste intrínseco, alinha-se aos valores do topo
// e aos IDs (a preocupação do mestre) e tem quem continue o bastão. Os grandes sonhos são os
// seus passos finitos; a visão não "termina": mostra movimento (90 dias).
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { todayStr, httpError, requireOwner } from './alinhamento_routes.js';
import { addDaysStr } from './alinhamento_identidade_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const texto = (v) => String(v ?? '').trim() || null;
const clamp = (n) => Math.max(0, Math.min(100, Math.round(n)));

export const TIPOS_VI = [
  { tipo: 'legado', titulo: 'Legado', emoji: '🏛️', pergunta: 'O que continua depois de você — e quem leva adiante?' },
  { tipo: 'experiencias', titulo: 'Experiências de vida', emoji: '🌍', pergunta: 'Que vida você quer viver e compartilhar, sem linha de chegada?' },
  { tipo: 'transformacao', titulo: 'Transformação pessoal', emoji: '🦋', pergunta: 'Em quem você está sempre se tornando?' },
];

export const PILARES_VI = [
  { chave: 'transformadora', titulo: 'Transformadora', emoji: '✨', dica: 'Afirmativa, otimista, gera transformações reais em quem tiver contato com o que você constrói.' },
  { chave: 'inclusiva', titulo: 'Inclusiva', emoji: '👥', dica: 'Aberta a todos que queiram contribuir — um convite para se unir e levá-la adiante.' },
  { chave: 'servico', titulo: 'Direcionada a servir', emoji: '🤲', dica: 'Para o benefício primário de outros: há contribuintes e beneficiários.' },
  { chave: 'resiliente', titulo: 'Resiliente', emoji: '💪', dica: 'Resiste a mudanças políticas, tecnológicas e culturais — durável e atemporal.' },
  { chave: 'idealista', titulo: 'Idealista', emoji: '🌌', dica: 'Grande, ousada e inatingível.' },
];
const TESTES = [
  { chave: 'teste_servico', titulo: 'Teste do serviço', dica: 'O benefício primário das contribuições vai para pessoas que não são os próprios contribuintes?' },
  { chave: 'teste_intrinseco', titulo: 'Teste intrínseco', dica: 'Você a deseja pelo valor dela — não pela posição que ocuparia em relação aos outros?' },
];
const RESPOSTAS = ['sim', 'parcial', 'nao'];

// Garante as 3 visões (a "Visão Infinita" antiga vira o Legado).
async function garantir(owner) {
  const existentes = await q('SELECT tipo FROM aln_visoes_infinitas WHERE owner_email = $1', [owner]);
  if (existentes.length >= TIPOS_VI.length) return;
  const antiga = (await q('SELECT visao_infinita FROM aln_governantes WHERE owner_email = $1', [owner]))[0]?.visao_infinita || null;
  for (const t of TIPOS_VI) {
    if (existentes.some((e) => e.tipo === t.tipo)) continue;
    await q(
      `INSERT INTO aln_visoes_infinitas (owner_email, tipo, declaracao) VALUES ($1, $2, $3) ON CONFLICT (owner_email, tipo) DO NOTHING`,
      [owner, t.tipo, t.tipo === 'legado' ? antiga : null]
    );
  }
}

function pontuar(v, links, topoIds) {
  const p = v.pilares || {};
  const val = (r) => (r === 'sim' ? 1 : r === 'parcial' ? 0.5 : 0);
  const valores = links.filter((l) => l.ref_tipo === 'valor');
  const comTopo = valores.some((l) => topoIds.has(l.ref_id));
  const ids = links.filter((l) => l.ref_tipo === 'identidade').length;
  const bastao = links.filter((l) => l.ref_tipo === 'pessoa').length;
  const score =
    (texto(v.declaracao) ? 15 : 0) +
    (texto(v.intrinseca) ? 5 : 0) +
    (texto(v.contribuintes) ? 5 : 0) +
    (texto(v.beneficiarios) ? 5 : 0) +
    PILARES_VI.reduce((a, x) => a + val(p[x.chave]) * 8, 0) +
    TESTES.reduce((a, x) => a + val(p[x.chave]) * 5, 0) +
    (comTopo ? 10 : 0) +
    (ids ? 5 : 0) +
    (bastao ? 5 : 0);
  const alertas = [];
  const nome = TIPOS_VI.find((t) => t.tipo === v.tipo)?.titulo || v.tipo;
  if (!texto(v.declaracao)) alertas.push(`👁 ${nome}: escreva a declaração (afirmativa e otimista).`);
  for (const x of PILARES_VI) if (p[x.chave] === 'nao') alertas.push(`👁 ${nome} não é ${x.titulo.toLowerCase()}: ${x.dica}`);
  if (p.teste_servico === 'nao') alertas.push(`🤲 ${nome}: o benefício vai para os próprios contribuintes — falta servir a outros.`);
  if (p.teste_intrinseco === 'nao') alertas.push(`⚖️ ${nome}: visão relativa (comparação com os outros) raramente leva à grandeza.`);
  if (!comTopo) alertas.push(`💗 ${nome} não está ligada a nenhum valor do topo — o mestre alinha a visão aos valores.`);
  if (!ids) alertas.push(`🧬 ${nome}: qual ID encarna esta visão?`);
  if (!bastao) alertas.push(`🏃 ${nome}: quem continuaria o bastão se você parasse?`);
  if (v.sentimento != null && v.sentimento <= 2) alertas.push(`❤️ ${nome}: você não sente profundamente que é o certo (${v.sentimento}/5). Revise.`);
  return { score: clamp(score), alertas };
}

export async function visoesInfinitasResumo(owner) {
  await garantir(owner);
  const today = todayStr();
  const desde = addDaysStr(today, -89);
  const [visoes, links, valores, sonhos, metas, conquistas, vitorias] = await Promise.all([
    q(
      `SELECT id, tipo, declaracao, intrinseca, contribuintes, beneficiarios, pilares, sentimento,
              sentimento_em::text AS sentimento_em, updated_at
         FROM aln_visoes_infinitas WHERE owner_email = $1`,
      [owner]
    ),
    q('SELECT vi_id, ref_tipo, ref_id FROM aln_vi_links WHERE owner_email = $1', [owner]),
    q('SELECT id, nome, emoji, categoria, ordem FROM aln_valores WHERE owner_email = $1 ORDER BY categoria, ordem', [owner]),
    q(
      `SELECT id, titulo, icone, ativa, data_conquista::text AS data_conquista, visao_infinita_id FROM aln_visions
        WHERE owner_email = $1 AND tipo = 'grande_sonho'`,
      [owner]
    ),
    q('SELECT vision_id FROM aln_goals WHERE owner_email = $1 AND atingida_em >= $2', [owner, desde]),
    q('SELECT vision_id FROM aln_achievements WHERE owner_email = $1 AND data >= $2', [owner, desde]),
    q(
      `SELECT p.vision_id FROM aln_project_items i JOIN aln_projects p ON p.id = i.project_id
        WHERE i.owner_email = $1 AND i.tipo = 'vitoria' AND i.data >= $2`,
      [owner, desde]
    ),
  ]);
  const topoIds = new Set(valores.filter((v) => v.ordem < 2).map((v) => v.id));
  const lista = TIPOS_VI.map((t) => {
    const v = visoes.find((x) => x.tipo === t.tipo) || { tipo: t.tipo, pilares: {} };
    const ls = links.filter((l) => l.vi_id === v.id);
    const meusSonhos = sonhos.filter((s) => s.visao_infinita_id === v.id);
    const ids = new Set(meusSonhos.map((s) => s.id));
    const { score, alertas } = pontuar(v, ls, topoIds);
    if (!meusSonhos.length) alertas.push(`🚀 ${t.titulo}: nenhum grande sonho é um passo desta visão.`);
    return {
      ...toConvex(v),
      ...t,
      score,
      alertas,
      links: {
        valores: ls.filter((l) => l.ref_tipo === 'valor').map((l) => l.ref_id),
        identidades: ls.filter((l) => l.ref_tipo === 'identidade').map((l) => l.ref_id),
        pessoas: ls.filter((l) => l.ref_tipo === 'pessoa').map((l) => l.ref_id),
      },
      sonhos: meusSonhos.map((s) => ({ _id: s.id, titulo: s.titulo, icone: s.icone, ativa: s.ativa, conquistado: !!s.data_conquista })),
      movimento: {
        sonhosAtivos: meusSonhos.filter((s) => s.ativa && !s.data_conquista).length,
        sonhosConquistados: meusSonhos.filter((s) => s.data_conquista).length,
        metasAtingidas90: metas.filter((m) => ids.has(m.vision_id)).length,
        conquistas90: conquistas.filter((c) => ids.has(c.vision_id)).length,
        vitorias90: vitorias.filter((x) => ids.has(x.vision_id)).length,
      },
    };
  });
  return {
    visoes: lista,
    score: clamp(lista.reduce((a, v) => a + v.score, 0) / lista.length),
    definidas: lista.filter((v) => texto(v.declaracao)).length,
    sonhosSemVisao: sonhos.filter((s) => s.ativa && !s.data_conquista && !s.visao_infinita_id).length,
    valores,
  };
}

export const alinhamentoViQueries = {
  'alinhamento:getVisoesInfinitas': async (req) => {
    const owner = await requireOwner(req);
    const r = await visoesInfinitasResumo(owner);
    const [ids, pessoas, sonhos] = await Promise.all([
      q('SELECT id, titulo, icone FROM aln_identities WHERE owner_email = $1 ORDER BY created_at', [owner]),
      q('SELECT id, nome, icone, true_fan FROM aln_pessoas WHERE owner_email = $1 ORDER BY true_fan DESC, nome', [owner]),
      q(
        `SELECT id, titulo, icone, visao_infinita_id FROM aln_visions
          WHERE owner_email = $1 AND tipo = 'grande_sonho' AND data_conquista IS NULL ORDER BY created_at`,
        [owner]
      ),
    ]);
    return {
      ...r,
      pilaresInfo: PILARES_VI,
      testesInfo: TESTES,
      opcoes: {
        valores: r.valores.map((v) => ({ ...toConvex(v), topo: v.ordem < 2 })),
        identidades: ids.map(toConvex),
        pessoas: pessoas.map(toConvex),
        sonhos: sonhos.map(toConvex),
      },
    };
  },
};

export const alinhamentoViMutations = {
  // Campos parciais: declaracao, intrinseca, contribuintes, beneficiarios, pilares {chave: sim|parcial|nao}, sentimento (1–5).
  'alinhamento:salvarVisaoInfinita': async (req, args) => {
    const owner = await requireOwner(req);
    const cur = (await q('SELECT * FROM aln_visoes_infinitas WHERE id = $1 AND owner_email = $2', [args.id, owner]))[0];
    if (!cur) throw httpError('Visão infinita não encontrada.', 404);
    const pick = (k) => (args[k] !== undefined ? texto(args[k]) : cur[k]);
    let pilares = cur.pilares || {};
    if (args.pilares && typeof args.pilares === 'object') {
      pilares = { ...pilares };
      for (const [k, v] of Object.entries(args.pilares)) {
        if (![...PILARES_VI, ...TESTES].some((x) => x.chave === k)) continue;
        if (v == null) delete pilares[k];
        else if (RESPOSTAS.includes(v)) pilares[k] = v;
      }
    }
    let sentimento = cur.sentimento;
    let sentimentoEm = cur.sentimento_em;
    if (args.sentimento !== undefined) {
      sentimento = args.sentimento == null ? null : Math.min(5, Math.max(1, Math.round(Number(args.sentimento))));
      sentimentoEm = todayStr();
    }
    await q(
      `UPDATE aln_visoes_infinitas SET declaracao = $1, intrinseca = $2, contribuintes = $3, beneficiarios = $4, pilares = $5,
         sentimento = $6, sentimento_em = $7, updated_at = NOW() WHERE id = $8`,
      [pick('declaracao'), pick('intrinseca'), pick('contribuintes'), pick('beneficiarios'), JSON.stringify(pilares), sentimento, sentimentoEm, cur.id]
    );
    // Mantém a "Visão Infinita" das Ideias Governantes em sincronia com o Legado.
    if (cur.tipo === 'legado' && args.declaracao !== undefined) {
      await q(
        `INSERT INTO aln_governantes (owner_email, visao_infinita) VALUES ($1, $2)
         ON CONFLICT (owner_email) DO UPDATE SET visao_infinita = EXCLUDED.visao_infinita, updated_at = NOW()`,
        [owner, texto(args.declaracao)]
      );
    }
    return { _id: cur.id };
  },

  // Liga/desliga valor, ID ou pessoa (bastão) a uma visão infinita.
  'alinhamento:linkVisaoInfinita': async (req, args) => {
    const owner = await requireOwner(req);
    const tabela = { valor: 'aln_valores', identidade: 'aln_identities', pessoa: 'aln_pessoas' }[args.refTipo];
    if (!tabela) throw httpError('Tipo inválido.');
    const vi = await q('SELECT id FROM aln_visoes_infinitas WHERE id = $1 AND owner_email = $2', [args.viId, owner]);
    if (!vi[0]) throw httpError('Visão infinita não encontrada.', 404);
    if (args.ligado === false) {
      await q('DELETE FROM aln_vi_links WHERE vi_id = $1 AND ref_tipo = $2 AND ref_id = $3', [args.viId, args.refTipo, args.refId]);
      return { success: true };
    }
    const ref = await q(`SELECT id FROM ${tabela} WHERE id = $1 AND owner_email = $2`, [args.refId, owner]);
    if (!ref[0]) throw httpError('Item não encontrado.', 404);
    await q('INSERT INTO aln_vi_links (vi_id, owner_email, ref_tipo, ref_id) VALUES ($1, $2, $3, $4) ON CONFLICT DO NOTHING', [
      args.viId,
      owner,
      args.refTipo,
      args.refId,
    ]);
    return { success: true };
  },

  // Liga um grande sonho a uma visão infinita (ou desliga, com viId null).
  'alinhamento:ligarSonhoVisaoInfinita': async (req, args) => {
    const owner = await requireOwner(req);
    if (args.viId) {
      const vi = await q('SELECT id FROM aln_visoes_infinitas WHERE id = $1 AND owner_email = $2', [args.viId, owner]);
      if (!vi[0]) throw httpError('Visão infinita não encontrada.', 404);
    }
    const r = await q(
      `UPDATE aln_visions SET visao_infinita_id = $1, updated_at = NOW() WHERE id = $2 AND owner_email = $3 AND tipo = 'grande_sonho' RETURNING id`,
      [args.viId || null, args.sonhoId, owner]
    );
    if (!r[0]) throw httpError('Grande sonho não encontrado.', 404);
    return { success: true };
  },
};
