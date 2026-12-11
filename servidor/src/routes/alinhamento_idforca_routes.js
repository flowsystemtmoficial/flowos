// ============================================================
// alinhamento_idforca_routes.js — Triforce: Os 5 Pilares da ID Pessoal Poderosa 👤
//   👀 Desejos de Reconhecimento · ✨ Princípios Guia · 💎 Padrões Inquestionáveis
//   · 🧬 Traços de Caráter · 🧭 Execução Coerente  →  "Força da ID" (0–100).
// Regra: o global (Valores & ID) é a base; cada ID escolhe o que encarna e complementa.
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { todayStr, httpError, requireOwner, optionalDate } from './alinhamento_routes.js';
import { addDaysStr, esperadosNaJanela, semanaPadrao, painelIdentidades } from './alinhamento_identidade_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const clamp = (n) => Math.max(0, Math.min(100, Math.round(n)));
const media = (xs) => (xs.length ? xs.reduce((a, b) => a + b, 0) / xs.length : null);
const isoDia = (v) => (v instanceof Date ? v.toISOString().slice(0, 10) : v ? String(v).slice(0, 10) : null);

const SECOES_PRINCIPIOS = ['motivacao', 'filosofia_vida', 'principio', 'filosofia_performance'];

// Carrega tudo o que os 5 pilares precisam, de todos os IDs (ou de um), numa leva só.
async function carregar(req, owner, today, identityId = null) {
  const desde14 = addDaysStr(today, -13);
  const desde28 = addDaysStr(today, -27);
  const filtroId = identityId ? 'AND identity_id = $2' : '';
  const p = identityId ? [owner, identityId] : [owner];
  const [ids, itens, links, valorLinks, padroes, checks, habitos, habCks, recon, painel] = await Promise.all([
    q(`SELECT id, titulo, icone, autoimagem, created_at FROM aln_identities WHERE owner_email = $1 ${identityId ? 'AND id = $2' : ''}`, p),
    q(`SELECT id, identity_id, secao, texto, extra FROM aln_identity_items WHERE owner_email = $1 ${filtroId} ORDER BY created_at`, p),
    q(`SELECT identity_id, ref_tipo, ref_id FROM aln_id_links WHERE owner_email = $1 ${filtroId}`, p),
    q(`SELECT valor_id, ref_id AS identity_id FROM aln_valor_links WHERE owner_email = $1 AND ref_tipo = 'identidade'`, [owner]),
    q(
      `SELECT p.id, p.identity_id, p.texto, p.tipo, p.habit_id, p.ativo, p.created_at, t.titulo AS habito_titulo
         FROM aln_padroes p LEFT JOIN aln_tasks t ON t.id = p.habit_id
        WHERE p.owner_email = $1 ${identityId ? 'AND p.identity_id = $2' : ''} ORDER BY p.created_at`,
      p
    ),
    q(`SELECT padrao_id, dia::text AS dia, cumprido FROM aln_padrao_checks WHERE owner_email = $1 AND dia >= $2`, [owner, desde14]),
    q(
      `SELECT id, titulo, diaria, ativo, dias_fixos, frequencia_semanal FROM aln_tasks
        WHERE owner_email = $1 AND diaria AND ativo ORDER BY titulo`,
      [owner]
    ),
    q(
      `SELECT task_id, dia::text AS dia FROM aln_task_checkins WHERE owner_email = $1 AND dia >= $2`,
      [owner, desde14]
    ),
    q(
      `SELECT c.item_id, c.semana::text AS semana, c.nota FROM aln_reconhecimento_checks c
        WHERE c.owner_email = $1 AND c.semana >= $2`,
      [owner, desde28]
    ),
    painelIdentidades(req, owner, today),
  ]);
  return { ids, itens, links, valorLinks, padroes, checks, habitos, habCks, recon, painel, desde14 };
}

// Cumprimento de um padrão nos últimos 14 dias (hábito ligado = automático).
function statsPadrao(p, d, today) {
  const inicio = isoDia(p.created_at) > d.desde14 ? isoDia(p.created_at) : d.desde14;
  if (p.habit_id) {
    const hab = d.habitos.find((h) => h.id === p.habit_id);
    const dias = new Set(d.habCks.filter((c) => c.task_id === p.habit_id && c.dia >= inicio).map((c) => c.dia));
    const esperados = hab ? esperadosNaJanela(hab, inicio, today) : 0;
    const cumpridos = Math.min(dias.size, esperados || dias.size);
    return {
      auto: true,
      hoje: dias.has(today) ? true : null,
      cumpridos,
      violacoes: Math.max(0, esperados - cumpridos - (dias.has(today) ? 0 : 1)),
      cumprimento: esperados ? Math.round((cumpridos / esperados) * 100) : null,
    };
  }
  const meus = d.checks.filter((c) => c.padrao_id === p.id && c.dia >= inicio);
  const cumpridos = meus.filter((c) => c.cumprido).length;
  const violacoes = meus.filter((c) => !c.cumprido).length;
  const hojeCk = meus.find((c) => c.dia === today);
  return {
    auto: false,
    hoje: hojeCk ? hojeCk.cumprido : null,
    cumpridos,
    violacoes,
    cumprimento: cumpridos + violacoes ? Math.round((cumpridos / (cumpridos + violacoes)) * 100) : null,
  };
}

function forcaDe(id, d, today) {
  const itens = d.itens.filter((i) => i.identity_id === id.id);
  const da = (secao) => itens.filter((i) => i.secao === secao);
  const desejos = da('reconhecimento');
  const notas = d.recon.filter((r) => desejos.some((x) => x.id === r.item_id)).map((r) => r.nota);
  const links = d.links.filter((l) => l.identity_id === id.id);
  const valores = d.valorLinks.filter((l) => l.identity_id === id.id).length;
  const motivLig = links.filter((l) => l.ref_tipo === 'motivacao').length;
  const tracosLig = links.filter((l) => l.ref_tipo === 'traco').length;
  const proprios = itens.filter((i) => SECOES_PRINCIPIOS.includes(i.secao)).length;
  const limitantes = da('crenca_limitante');
  const padroes = d.padroes.filter((p) => p.identity_id === id.id && p.ativo).map((p) => ({ ...p, stats: statsPadrao(p, d, today) }));
  const cumprimentos = padroes.map((p) => p.stats.cumprimento).filter((v) => v != null);
  const coer = d.painel.identidades.find((i) => i._id === id.id)?.coerencia;

  const pilares = [
    {
      chave: 'reconhecimento', titulo: 'Desejos de Reconhecimento', emoji: '👀',
      score: clamp((id.autoimagem ? 30 : 0) + Math.min(1, desejos.length / 2) * 30 + (notas.length ? (media(notas) / 5) * 40 : 0)),
      detalhe: desejos.length
        ? `${desejos.length} desejo(s)${notas.length ? ` · termômetro ${media(notas).toFixed(1)}/5 (4 semanas)` : ' · avalie o termômetro na revisão'}`
        : 'Como você quer ser percebido?',
    },
    {
      chave: 'principios', titulo: 'Princípios Guia', emoji: '✨',
      score: clamp(
        Math.min(1, valores / 2) * 30 +
          Math.min(1, (motivLig + proprios) / 3) * 25 +
          (da('crenca_forte').length ? 15 : 0) +
          (limitantes.length ? (limitantes.filter((c) => c.extra).length / limitantes.length) * 15 : 15) +
          (da('modelo_mental').length ? 15 : 0)
      ),
      detalhe: `${valores} valor(es) · ${motivLig + proprios} motivação(ões)/filosofia(s) · ${da('crenca_forte').length} crença(s) · ${da('modelo_mental').length} modelo(s) mental(is)`,
    },
    {
      chave: 'padroes', titulo: 'Padrões Inquestionáveis', emoji: '💎',
      score: padroes.length ? clamp(30 + (cumprimentos.length ? media(cumprimentos) / 100 : 0.5) * 70) : 0,
      detalhe: padroes.length
        ? `${padroes.length} padrão(ões)${cumprimentos.length ? ` · ${Math.round(media(cumprimentos))}% cumprido (14 dias)` : ''}`
        : 'Qual padrão de qualidade você não negocia?',
    },
    {
      chave: 'tracos', titulo: 'Traços de Caráter', emoji: '🧬',
      score: clamp(Math.min(1, (da('traco').length + tracosLig) / 3) * 100),
      detalhe: `${da('traco').length + tracosLig} traço(s)`,
    },
    {
      chave: 'execucao', titulo: 'Execução Coerente', emoji: '🧭',
      score: clamp(coer?.indice ?? 0),
      detalhe: coer ? `${coer.nivel} · índice de coerência ${coer.indice}%` : 'Sem execução ainda',
    },
  ];
  const alertas = [];
  if (!id.autoimagem) alertas.push('👀 Escreva sua autoimagem: como você se vê sendo essa pessoa.');
  if (!desejos.length) alertas.push('👀 Como você quer que as pessoas te percebam?');
  if (!valores) alertas.push('✨ Escolha quais dos seus valores este ID encarna.');
  for (const c of limitantes.filter((c) => !c.extra)) alertas.push(`✨ Crença limitante sem nova crença: "${c.texto}"`);
  if (!padroes.length) alertas.push('💎 Defina pelo menos um padrão inquestionável.');
  for (const p of padroes.filter((p) => p.stats.violacoes >= 3)) alertas.push(`💎 "${p.texto}" foi violado ${p.stats.violacoes}× em 14 dias.`);
  const fraco = [...pilares].sort((a, b) => a.score - b.score)[0];
  return { score: clamp(media(pilares.map((p) => p.score))), pilares, alertas, fraco: fraco.chave, padroes };
}

export const alinhamentoIdForcaQueries = {
  // Força da ID de todos os IDs (lista).
  'alinhamento:forcaIds': async (req) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const d = await carregar(req, owner, today);
    return {
      ids: d.ids.map((id) => {
        const f = forcaDe(id, d, today);
        return { _id: id.id, score: f.score, pilares: f.pilares.map((p) => ({ chave: p.chave, emoji: p.emoji, score: p.score })) };
      }),
    };
  },

  // Os 5 pilares de um ID: dados para editar e a Força da ID.
  'alinhamento:getIdPilares': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const d = await carregar(req, owner, today, args.identityId);
    const id = d.ids[0];
    if (!id) throw httpError('ID Pessoal não encontrado.', 404);
    const semana = semanaPadrao(today);
    const [valores, motivacoes, tracos] = await Promise.all([
      q(`SELECT id, nome, emoji, categoria, ordem FROM aln_valores WHERE owner_email = $1 ORDER BY categoria, ordem`, [owner]),
      q('SELECT id, texto, destaque FROM aln_motivacoes WHERE owner_email = $1 ORDER BY ordem', [owner]),
      q('SELECT id, texto, emoji FROM aln_tracos WHERE owner_email = $1 ORDER BY ordem', [owner]),
    ]);
    const f = forcaDe(id, d, today);
    const itens = d.itens.filter((i) => i.identity_id === id.id);
    const ligado = (tipo, refId) => d.links.some((l) => l.identity_id === id.id && l.ref_tipo === tipo && l.ref_id === refId);
    const valoresDoId = new Set(d.valorLinks.filter((l) => l.identity_id === id.id).map((l) => l.valor_id));
    return {
      autoimagem: id.autoimagem,
      semana,
      forca: { score: f.score, pilares: f.pilares, alertas: f.alertas, fraco: f.fraco },
      reconhecimento: itens
        .filter((i) => i.secao === 'reconhecimento')
        .map((i) => {
          const notas = d.recon.filter((r) => r.item_id === i.id);
          return {
            _id: i.id,
            texto: i.texto,
            notaSemana: notas.find((r) => r.semana === semana)?.nota ?? null,
            media: notas.length ? Math.round(media(notas.map((r) => r.nota)) * 10) / 10 : null,
          };
        }),
      valores: valores.map((v) => ({ ...toConvex(v), ligado: valoresDoId.has(v.id) })),
      motivacoes: motivacoes.map((m) => ({ ...toConvex(m), ligado: ligado('motivacao', m.id) })),
      tracos: tracos.map((t) => ({ ...toConvex(t), ligado: ligado('traco', t.id) })),
      crencasFortes: itens.filter((i) => i.secao === 'crenca_forte').map(toConvex),
      crencasLimitantes: itens.filter((i) => i.secao === 'crenca_limitante').map(toConvex),
      modelosMentais: itens.filter((i) => i.secao === 'modelo_mental').map(toConvex),
      padroes: f.padroes.map((p) => ({
        _id: p.id,
        texto: p.texto,
        tipo: p.tipo,
        habitId: p.habit_id,
        habitoTitulo: p.habito_titulo,
        ...p.stats,
      })),
      habitos: d.habitos.map((h) => ({ _id: h.id, titulo: h.titulo })),
    };
  },

  // Padrões inquestionáveis de todos os IDs, com o status de hoje (tela Hoje).
  'alinhamento:padroesHoje': async (req) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const d = await carregar(req, owner, today);
    const ids = new Map(d.ids.map((i) => [i.id, i]));
    return {
      padroes: d.padroes
        .filter((p) => p.ativo)
        .map((p) => ({
          _id: p.id,
          texto: p.texto,
          tipo: p.tipo,
          identidade: ids.get(p.identity_id)?.titulo || null,
          identidadeIcone: ids.get(p.identity_id)?.icone || null,
          habitoTitulo: p.habito_titulo,
          ...statsPadrao(p, d, today),
        })),
    };
  },
};

export const alinhamentoIdForcaMutations = {
  'alinhamento:salvarAutoimagem': async (req, args) => {
    const owner = await requireOwner(req);
    const r = await q('UPDATE aln_identities SET autoimagem = $1, updated_at = NOW() WHERE id = $2 AND owner_email = $3 RETURNING id', [
      String(args.texto ?? '').trim() || null,
      args.identityId,
      owner,
    ]);
    if (!r[0]) throw httpError('ID Pessoal não encontrado.', 404);
    return { success: true };
  },

  // O ID encarna (ligado) ou deixa de encarnar um valor, traço ou motivação global.
  'alinhamento:linkId': async (req, args) => {
    const owner = await requireOwner(req);
    const tipo = args.refTipo;
    if (!['valor', 'traco', 'motivacao'].includes(tipo)) throw httpError('Tipo inválido.');
    const id = await q('SELECT id FROM aln_identities WHERE id = $1 AND owner_email = $2', [args.identityId, owner]);
    if (!id[0]) throw httpError('ID Pessoal não encontrado.', 404);
    const tabela = { valor: 'aln_valores', traco: 'aln_tracos', motivacao: 'aln_motivacoes' }[tipo];
    const ref = await q(`SELECT id FROM ${tabela} WHERE id = $1 AND owner_email = $2`, [args.refId, owner]);
    if (!ref[0]) throw httpError('Item não encontrado.', 404);
    if (tipo === 'valor') {
      if (args.ligado === false) {
        await q(`DELETE FROM aln_valor_links WHERE valor_id = $1 AND ref_tipo = 'identidade' AND ref_id = $2`, [args.refId, args.identityId]);
      } else {
        await q(
          `INSERT INTO aln_valor_links (valor_id, owner_email, ref_tipo, ref_id) VALUES ($1, $2, 'identidade', $3) ON CONFLICT DO NOTHING`,
          [args.refId, owner, args.identityId]
        );
      }
    } else if (args.ligado === false) {
      await q('DELETE FROM aln_id_links WHERE identity_id = $1 AND ref_tipo = $2 AND ref_id = $3', [args.identityId, tipo, args.refId]);
    } else {
      await q(
        'INSERT INTO aln_id_links (identity_id, owner_email, ref_tipo, ref_id) VALUES ($1, $2, $3, $4) ON CONFLICT DO NOTHING',
        [args.identityId, owner, tipo, args.refId]
      );
    }
    return { success: true };
  },

  // Termômetro: "esta semana agi como alguém que é visto assim?" (1–5) para um desejo de reconhecimento.
  'alinhamento:avaliarReconhecimento': async (req, args) => {
    const owner = await requireOwner(req);
    const item = await q(`SELECT id FROM aln_identity_items WHERE id = $1 AND owner_email = $2 AND secao = 'reconhecimento'`, [
      args.itemId,
      owner,
    ]);
    if (!item[0]) throw httpError('Desejo não encontrado.', 404);
    const semana = optionalDate(args.semana, 'Semana') || semanaPadrao(todayStr());
    if (args.nota == null) {
      await q('DELETE FROM aln_reconhecimento_checks WHERE item_id = $1 AND semana = $2', [args.itemId, semana]);
      return { success: true };
    }
    const nota = Math.min(5, Math.max(1, Math.round(Number(args.nota))));
    await q(
      `INSERT INTO aln_reconhecimento_checks (item_id, owner_email, semana, nota) VALUES ($1, $2, $3, $4)
       ON CONFLICT (item_id, semana) DO UPDATE SET nota = EXCLUDED.nota`,
      [args.itemId, owner, semana, nota]
    );
    return { success: true };
  },

  'alinhamento:salvarPadrao': async (req, args) => {
    const owner = await requireOwner(req);
    const texto = String(args.texto ?? '').trim();
    if (!texto) throw httpError('Descreva o padrão.');
    const tipo = args.tipo || null;
    if (tipo && !['pensamento', 'acao'].includes(tipo)) throw httpError('Tipo inválido.');
    const habitId = args.habitId || null;
    if (habitId) {
      const h = await q('SELECT id FROM aln_tasks WHERE id = $1 AND owner_email = $2 AND diaria', [habitId, owner]);
      if (!h[0]) throw httpError('Hábito não encontrado.', 404);
    }
    if (args.id) {
      await q(
        'UPDATE aln_padroes SET texto = $1, tipo = $2, habit_id = $3, ativo = $4 WHERE id = $5 AND owner_email = $6',
        [texto, tipo, habitId, args.ativo !== false, args.id, owner]
      );
      return { _id: args.id };
    }
    const id = await q('SELECT id FROM aln_identities WHERE id = $1 AND owner_email = $2', [args.identityId, owner]);
    if (!id[0]) throw httpError('ID Pessoal não encontrado.', 404);
    const r = await q(
      'INSERT INTO aln_padroes (owner_email, identity_id, texto, tipo, habit_id) VALUES ($1, $2, $3, $4, $5) RETURNING id',
      [owner, args.identityId, texto, tipo, habitId]
    );
    return { _id: r[0].id };
  },

  'alinhamento:removePadrao': async (req, args) => {
    const owner = await requireOwner(req);
    await q('DELETE FROM aln_padroes WHERE id = $1 AND owner_email = $2', [args.id, owner]);
    return { success: true };
  },

  // Cumpri (true), violei (false) ou limpar (null) o padrão no dia.
  'alinhamento:marcarPadrao': async (req, args) => {
    const owner = await requireOwner(req);
    const p = await q('SELECT id FROM aln_padroes WHERE id = $1 AND owner_email = $2', [args.padraoId, owner]);
    if (!p[0]) throw httpError('Padrão não encontrado.', 404);
    const dia = optionalDate(args.dia, 'Dia') || todayStr();
    if (args.cumprido == null) {
      await q('DELETE FROM aln_padrao_checks WHERE padrao_id = $1 AND dia = $2', [args.padraoId, dia]);
    } else {
      await q(
        `INSERT INTO aln_padrao_checks (padrao_id, owner_email, dia, cumprido) VALUES ($1, $2, $3, $4)
         ON CONFLICT (padrao_id, dia) DO UPDATE SET cumprido = EXCLUDED.cumprido`,
        [args.padraoId, owner, dia, !!args.cumprido]
      );
    }
    return { success: true };
  },
};
