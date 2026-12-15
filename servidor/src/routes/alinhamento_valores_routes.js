// ============================================================
// alinhamento_valores_routes.js — Triforce: Direcionamento (1ª Força: Alinhamento & Significado)
// Horizonte 8 · Valores & ID: Ideias Governantes (Visão · Propósito · Valores), Hierarquia de
// valores (Bem-estar/Autonomia · Maestria/Competência · Legado/Pertencimento, fins × meios,
// origem da história), Motivações Centrais, Dharma Code, Bússola de Decisão e o alinhamento
// medido (valores declarados × vividos: 👉👉👉 × 👆👇👈).
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { todayStr, httpError, requireOwner, optionalDate } from './alinhamento_routes.js';
import { loadRegistros, addDaysStr, pilaresDoRegistro } from './alinhamento_identidade_routes.js';
import { parseValoresTexto } from './alinhamento_valores_parser.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const texto = (v) => String(v ?? '').trim() || null;
const clamp = (n) => Math.max(0, Math.min(100, Math.round(n)));

export const CATEGORIAS = ['bem_estar', 'maestria', 'legado'];
const TIPOS_VALOR = ['fim', 'meio'];
const REF_TIPOS = ['identidade', 'visao', 'meta', 'projeto', 'pilar'];
const REF_TABELA = { identidade: 'aln_identities', visao: 'aln_visions', meta: 'aln_goals', projeto: 'aln_projects', pilar: 'aln_pillars' };
const TOPO = 2; // os 2 primeiros de cada categoria são o "topo" da hierarquia

const VALOR_COLS = `id, nome, emoji, declaracao, porque, categoria, tipo, ordem, origem, dia_mudanca, created_at, updated_at`;

const ordemCategoria = (c) => (CATEGORIAS.indexOf(c) === -1 ? 9 : CATEGORIAS.indexOf(c));

async function opcoes(owner) {
  const [ids, vis, metas, proj, pil] = await Promise.all([
    q('SELECT id, titulo, icone FROM aln_identities WHERE owner_email = $1 ORDER BY created_at', [owner]),
    q(
      `SELECT id, titulo, icone, tipo FROM aln_visions WHERE owner_email = $1 AND data_conquista IS NULL ORDER BY created_at`,
      [owner]
    ),
    q('SELECT id, titulo FROM aln_goals WHERE owner_email = $1 AND atingida_em IS NULL ORDER BY created_at', [owner]),
    q(`SELECT id, titulo, icone FROM aln_projects WHERE owner_email = $1 AND status NOT IN ('concluido','cancelado') ORDER BY created_at`, [owner]),
    q('SELECT id, titulo, icone FROM aln_pillars WHERE owner_email = $1 ORDER BY ordem', [owner]),
  ]);
  return { identidade: ids, visao: vis, meta: metas, projeto: proj, pilar: pil };
}

// Valores com vínculos, execução vivida (28 dias) e o índice de alinhamento.
export async function alinhamentoValores(req, owner, today = todayStr()) {
  const desde = addDaysStr(today, -27);
  const [gov, valores, links, registros, ops] = await Promise.all([
    q('SELECT visao, proposito, visao_infinita FROM aln_governantes WHERE owner_email = $1', [owner]),
    q(`SELECT ${VALOR_COLS} FROM aln_valores WHERE owner_email = $1`, [owner]),
    q('SELECT valor_id, ref_tipo, ref_id FROM aln_valor_links WHERE owner_email = $1', [owner]),
    loadRegistros(owner),
    opcoes(owner),
  ]);
  valores.sort((a, b) => ordemCategoria(a.categoria) - ordemCategoria(b.categoria) || a.ordem - b.ordem);

  const titulos = new Map();
  for (const [tipo, rows] of Object.entries(ops)) for (const r of rows) titulos.set(`${tipo}:${r.id}`, r);
  const linksPorValor = new Map();
  // ref "tipo:id" → valores que ela honra
  const valoresDaRef = new Map();
  for (const l of links) {
    if (!linksPorValor.has(l.valor_id)) linksPorValor.set(l.valor_id, []);
    linksPorValor.get(l.valor_id).push(l);
    const k = `${l.ref_tipo}:${l.ref_id}`;
    if (!valoresDaRef.has(k)) valoresDaRef.set(k, new Set());
    valoresDaRef.get(k).add(l.valor_id);
  }

  // Execuções dos últimos 28 dias → valores honrados (pelo ID, visão, meta, projeto ou pilar da tarefa).
  const pilarDaMeta = new Map(registros.meta.map((g) => [g.id, g.pillar_id]));
  const valoresDaTarefa = (t) => {
    const s = new Set();
    for (const [tipo, col] of [['identidade', 'identity_id'], ['visao', 'vision_id'], ['meta', 'goal_id'], ['projeto', 'project_id']]) {
      if (t[col]) for (const v of valoresDaRef.get(`${tipo}:${t[col]}`) || []) s.add(v);
    }
    // Pilar: o próprio, os extras (pillar_ids) ou o da meta — igual à tela de Pilares.
    for (const pid of pilaresDoRegistro(t, pilarDaMeta)) for (const v of valoresDaRef.get(`pilar:${pid}`) || []) s.add(v);
    return s;
  };
  const tarefaPorId = new Map(registros.tarefa.map((t) => [t.id, t]));
  const vivido = new Map(); // valor_id → { minutos, execucoes }
  let minutosTotal = 0;
  let execTotal = 0;
  const somar = (t, minutos) => {
    minutosTotal += minutos;
    execTotal += 1;
    for (const v of valoresDaTarefa(t)) {
      const x = vivido.get(v) || { minutos: 0, execucoes: 0 };
      x.minutos += minutos;
      x.execucoes += 1;
      vivido.set(v, x);
    }
  };
  for (const t of registros.tarefa) if (!t.diaria && t.feita_em && t.feita_em >= desde && t.feita_em <= today) somar(t, t.minutos || 0);
  for (const c of registros.checkin) {
    if (c.dia < desde || c.dia > today) continue;
    const t = tarefaPorId.get(c.task_id);
    if (t) somar(t, c.minutos || 0);
  }

  const lista = valores.map((v) => {
    const ls = linksPorValor.get(v.id) || [];
    const x = vivido.get(v.id) || { minutos: 0, execucoes: 0 };
    return {
      ...toConvex(v),
      topo: v.ordem < TOPO,
      links: ls.map((l) => {
        const r = titulos.get(`${l.ref_tipo}:${l.ref_id}`);
        return { refTipo: l.ref_tipo, refId: l.ref_id, titulo: r?.titulo || '(removido)', icone: r?.icone || null };
      }),
      minutos28d: x.minutos,
      execucoes28d: x.execucoes,
      pctTempo: minutosTotal ? Math.round((x.minutos / minutosTotal) * 100) : null,
      pctExecucoes: execTotal ? Math.round((x.execucoes / execTotal) * 100) : null,
    };
  });

  // Índice de alinhamento: ideias governantes (30) + valores conectados ao plano (30) + topo vivido (40).
  const g = gov[0] || {};
  const comPorque = lista.filter((v) => v.porque).length;
  const pGov = (texto(g.visao) ? 10 : 0) + (texto(g.proposito) ? 10 : 0) + (comPorque >= 3 ? 10 : (comPorque / 3) * 10);
  const pCon = lista.length ? (lista.filter((v) => v.links.length).length / lista.length) * 30 : 0;
  const topo = lista.filter((v) => v.topo);
  const pViv = topo.length ? (topo.filter((v) => v.execucoes28d > 0).length / topo.length) * 40 : 0;
  const score = lista.length || g.visao || g.proposito ? clamp(pGov + pCon + pViv) : null;

  const alertas = [];
  if (!texto(g.visao)) alertas.push('🌠 Escreva sua Visão: "O quê?" — onde você quer chegar.');
  if (!texto(g.proposito)) alertas.push('🌠 Escreva seu Propósito: "Por quê?" — o motivo de tudo.');
  for (const v of topo) {
    if (!v.links.length) {
      alertas.push(`👆 ${v.nome} está no topo da sua hierarquia, mas nenhum ID, sonho, meta, projeto ou pilar está ligado a ele.`);
    } else if (!v.execucoes28d) {
      alertas.push(`👇 ${v.nome} está no topo, mas nenhuma ação dos últimos 28 dias o honrou.`);
    }
  }
  const semTipo = lista.filter((v) => !v.tipo).length;
  if (semTipo) alertas.push(`Classifique ${semTipo} valor(es) como fim (estado emocional) ou meio.`);
  else if (lista.length && !lista.some((v) => v.tipo === 'fim')) {
    alertas.push('⚠️ Todos os seus valores são meios. Quais estados emocionais (fins) eles buscam?');
  }

  // Declarado × vivido: posição na hierarquia × posição por tempo dedicado.
  const porTempo = [...lista].filter((v) => v.minutos28d > 0).sort((a, b) => b.minutos28d - a.minutos28d);
  return {
    governantes: { visao: g.visao || null, proposito: g.proposito || null, visaoInfinita: g.visao_infinita || null },
    valores: lista,
    score,
    componentes: { governantes: Math.round(pGov), conexoes: Math.round(pCon), vividos: Math.round(pViv) },
    alertas,
    maisVividos: porTempo.slice(0, 5).map((v) => ({ nome: v.nome, emoji: v.emoji, pctTempo: v.pctTempo })),
    minutosTotal28d: minutosTotal,
    opcoes: Object.fromEntries(Object.entries(ops).map(([k, rows]) => [k, rows.map(toConvex)])),
  };
}

function normalizeValor(args, cur = null) {
  const pick = (k, col = k) => (args[k] !== undefined ? args[k] : cur?.[col]);
  const nome = String(pick('nome') || '').trim().slice(0, 120);
  if (!nome) throw httpError('Dê um nome ao valor.');
  const categoria = pick('categoria') || null;
  if (categoria && !CATEGORIAS.includes(categoria)) throw httpError('Categoria inválida.');
  const tipo = pick('tipo') || null;
  if (tipo && !TIPOS_VALOR.includes(tipo)) throw httpError('Tipo inválido (fim ou meio).');
  return {
    nome,
    emoji: String(pick('emoji') || '').trim().slice(0, 16) || null,
    declaracao: texto(pick('declaracao')),
    porque: texto(pick('porque')),
    categoria,
    tipo,
    origem: texto(pick('origem')),
    diaMudanca: texto(pick('diaMudanca', 'dia_mudanca')),
  };
}

export const alinhamentoValoresQueries = {
  'alinhamento:getGovernantes': async (req) => {
    const owner = await requireOwner(req);
    const [base, motivacoes, dharma, tracos] = await Promise.all([
      alinhamentoValores(req, owner),
      q('SELECT id, texto, destaque, detalhe, ordem FROM aln_motivacoes WHERE owner_email = $1 ORDER BY ordem, created_at', [owner]),
      q(
        `SELECT id, decisao, reacao, sentimento, confianca, resultado, valores, avaliacao, data::text AS data, created_at
           FROM aln_dharma WHERE owner_email = $1 ORDER BY COALESCE(data, created_at::date) DESC, created_at DESC`,
        [owner]
      ),
      q('SELECT id, texto, emoji, ordem FROM aln_tracos WHERE owner_email = $1 ORDER BY ordem, created_at', [owner]),
    ]);
    return { ...base, motivacoes: motivacoes.map(toConvex), dharma: dharma.map(toConvex), tracos: tracos.map(toConvex) };
  },

  // Prévia da importação de texto (nada é gravado).
  'alinhamento:previewImportacao': async (req, args) => {
    const owner = await requireOwner(req);
    const r = parseValoresTexto(args.texto);
    const existentes = new Set((await q('SELECT lower(nome) AS n FROM aln_valores WHERE owner_email = $1', [owner])).map((x) => x.n));
    return {
      ...r,
      novos: r.valores.filter((v) => !existentes.has(v.nome.toLowerCase())).length,
      repetidos: r.valores.filter((v) => existentes.has(v.nome.toLowerCase())).length,
    };
  },
};

export const alinhamentoValoresMutations = {
  'alinhamento:salvarGovernantes': async (req, args) => {
    const owner = await requireOwner(req);
    const cur = (await q('SELECT visao, proposito, visao_infinita FROM aln_governantes WHERE owner_email = $1', [owner]))[0] || {};
    const val = (k, col) => (args[k] !== undefined ? texto(args[k]) : cur[col] ?? null);
    await q(
      `INSERT INTO aln_governantes (owner_email, visao, proposito, visao_infinita) VALUES ($1, $2, $3, $4)
       ON CONFLICT (owner_email) DO UPDATE SET visao = EXCLUDED.visao, proposito = EXCLUDED.proposito,
         visao_infinita = EXCLUDED.visao_infinita, updated_at = NOW()`,
      [owner, val('visao', 'visao'), val('proposito', 'proposito'), val('visaoInfinita', 'visao_infinita')]
    );
    return { success: true };
  },

  'alinhamento:salvarValor': async (req, args) => {
    const owner = await requireOwner(req);
    if (args.id) {
      const cur = (await q(`SELECT ${VALOR_COLS} FROM aln_valores WHERE id = $1 AND owner_email = $2`, [args.id, owner]))[0];
      if (!cur) throw httpError('Valor não encontrado.', 404);
      const v = normalizeValor(args, cur);
      await q(
        `UPDATE aln_valores SET nome = $1, emoji = $2, declaracao = $3, porque = $4, categoria = $5, tipo = $6, origem = $7,
           dia_mudanca = $8, ordem = CASE WHEN categoria IS DISTINCT FROM $5 THEN 999 ELSE ordem END, updated_at = NOW()
         WHERE id = $9`,
        [v.nome, v.emoji, v.declaracao, v.porque, v.categoria, v.tipo, v.origem, v.diaMudanca, cur.id]
      );
      return { _id: cur.id };
    }
    const v = normalizeValor(args);
    const r = await q(
      `INSERT INTO aln_valores (owner_email, nome, emoji, declaracao, porque, categoria, tipo, origem, dia_mudanca, ordem)
       VALUES ($1::varchar,$2,$3,$4,$5,$6::varchar,$7,$8,$9,
         (SELECT COALESCE(MAX(ordem), -1) + 1 FROM aln_valores WHERE owner_email = $1::varchar AND categoria IS NOT DISTINCT FROM $6::varchar))
       RETURNING id`,
      [owner, v.nome, v.emoji, v.declaracao, v.porque, v.categoria, v.tipo, v.origem, v.diaMudanca]
    );
    return { _id: r[0].id };
  },

  'alinhamento:removeValor': async (req, args) => {
    const owner = await requireOwner(req);
    await q('DELETE FROM aln_valores WHERE id = $1 AND owner_email = $2', [args.id, owner]);
    return { success: true };
  },

  // Nova ordem da hierarquia: { ids: [...] } (ordem = posição; categoria opcional para mover entre grupos).
  'alinhamento:reordenarValores': async (req, args) => {
    const owner = await requireOwner(req);
    const ids = Array.isArray(args.ids) ? args.ids : [];
    const categoria = args.categoria && CATEGORIAS.includes(args.categoria) ? args.categoria : undefined;
    for (const [i, id] of ids.entries()) {
      if (categoria !== undefined) {
        await q('UPDATE aln_valores SET ordem = $1, categoria = $2 WHERE id = $3 AND owner_email = $4', [i, categoria, id, owner]);
      } else {
        await q('UPDATE aln_valores SET ordem = $1 WHERE id = $2 AND owner_email = $3', [i, id, owner]);
      }
    }
    return { success: true };
  },

  // Liga (ligado = true) ou desliga um valor de um ID, visão/sonho, meta, projeto ou pilar.
  'alinhamento:linkValor': async (req, args) => {
    const owner = await requireOwner(req);
    if (!REF_TIPOS.includes(args.refTipo)) throw httpError('Tipo de vínculo inválido.');
    const v = await q('SELECT id FROM aln_valores WHERE id = $1 AND owner_email = $2', [args.valorId, owner]);
    if (!v[0]) throw httpError('Valor não encontrado.', 404);
    if (args.ligado === false) {
      await q('DELETE FROM aln_valor_links WHERE valor_id = $1 AND ref_tipo = $2 AND ref_id = $3', [args.valorId, args.refTipo, args.refId]);
      return { success: true };
    }
    const ref = await q(`SELECT id FROM ${REF_TABELA[args.refTipo]} WHERE id = $1 AND owner_email = $2`, [args.refId, owner]);
    if (!ref[0]) throw httpError('Item não encontrado.', 404);
    await q(
      `INSERT INTO aln_valor_links (valor_id, owner_email, ref_tipo, ref_id) VALUES ($1, $2, $3, $4) ON CONFLICT DO NOTHING`,
      [args.valorId, owner, args.refTipo, args.refId]
    );
    return { success: true };
  },

  'alinhamento:salvarMotivacao': async (req, args) => {
    const owner = await requireOwner(req);
    const t = texto(args.texto);
    if (!t) throw httpError('Escreva a motivação.');
    if (args.id) {
      await q('UPDATE aln_motivacoes SET texto = $1, destaque = $2, detalhe = $3 WHERE id = $4 AND owner_email = $5', [
        t,
        texto(args.destaque)?.slice(0, 80) ?? null,
        texto(args.detalhe),
        args.id,
        owner,
      ]);
      return { _id: args.id };
    }
    const r = await q(
      `INSERT INTO aln_motivacoes (owner_email, texto, destaque, detalhe, ordem)
       VALUES ($1::varchar, $2, $3, $4, (SELECT COALESCE(MAX(ordem), -1) + 1 FROM aln_motivacoes WHERE owner_email = $1::varchar)) RETURNING id`,
      [owner, t, texto(args.destaque)?.slice(0, 80) ?? null, texto(args.detalhe)]
    );
    return { _id: r[0].id };
  },

  // Traços de caráter (globais, parte do Yin: o que você preserva).
  'alinhamento:salvarTraco': async (req, args) => {
    const owner = await requireOwner(req);
    const t = texto(args.texto);
    if (!t) throw httpError('Descreva o traço de caráter.');
    const emoji = String(args.emoji || '').trim().slice(0, 16) || null;
    if (args.id) {
      await q('UPDATE aln_tracos SET texto = $1, emoji = $2 WHERE id = $3 AND owner_email = $4', [t, emoji, args.id, owner]);
      return { _id: args.id };
    }
    const r = await q(
      `INSERT INTO aln_tracos (owner_email, texto, emoji, ordem)
       VALUES ($1::varchar, $2, $3, (SELECT COALESCE(MAX(ordem), -1) + 1 FROM aln_tracos WHERE owner_email = $1::varchar)) RETURNING id`,
      [owner, t, emoji]
    );
    return { _id: r[0].id };
  },

  'alinhamento:removeTraco': async (req, args) => {
    const owner = await requireOwner(req);
    await q('DELETE FROM aln_tracos WHERE id = $1 AND owner_email = $2', [args.id, owner]);
    return { success: true };
  },

  'alinhamento:removeMotivacao': async (req, args) => {
    const owner = await requireOwner(req);
    await q('DELETE FROM aln_motivacoes WHERE id = $1 AND owner_email = $2', [args.id, owner]);
    return { success: true };
  },

  // Dharma Code (também recebe o resultado da Bússola de Decisão em `avaliacao`).
  'alinhamento:salvarDharma': async (req, args) => {
    const owner = await requireOwner(req);
    const decisao = texto(args.decisao);
    if (!decisao) throw httpError('Descreva a decisão.');
    const confianca = args.confianca == null || args.confianca === '' ? null : Math.min(5, Math.max(1, Math.round(Number(args.confianca))));
    const valores = (Array.isArray(args.valores) ? args.valores : []).filter(Boolean);
    const vals = [decisao, texto(args.reacao), texto(args.sentimento), confianca, texto(args.resultado), valores,
      args.avaliacao ? JSON.stringify(args.avaliacao) : null, optionalDate(args.data, 'Data')];
    if (args.id) {
      await q(
        `UPDATE aln_dharma SET decisao = $1, reacao = $2, sentimento = $3, confianca = $4, resultado = $5, valores = $6::uuid[],
           avaliacao = COALESCE($7::jsonb, avaliacao), data = $8 WHERE id = $9 AND owner_email = $10`,
        [...vals, args.id, owner]
      );
      return { _id: args.id };
    }
    const r = await q(
      `INSERT INTO aln_dharma (owner_email, decisao, reacao, sentimento, confianca, resultado, valores, avaliacao, data)
       VALUES ($1,$2,$3,$4,$5,$6,$7::uuid[],$8::jsonb,$9) RETURNING id`,
      [owner, ...vals]
    );
    return { _id: r[0].id };
  },

  'alinhamento:removeDharma': async (req, args) => {
    const owner = await requireOwner(req);
    await q('DELETE FROM aln_dharma WHERE id = $1 AND owner_email = $2', [args.id, owner]);
    return { success: true };
  },

  // Importa valores, motivações centrais e Dharma Code de um texto (ex.: Notion). Não duplica o que já existe.
  'alinhamento:importarValores': async (req, args) => {
    const owner = await requireOwner(req);
    const r = parseValoresTexto(args.texto);
    if (!r.valores.length && !r.motivacoes.length && !r.dharma.length) {
      throw httpError('Não encontrei valores ("Eu valorizo … porque …"), motivações centrais nem Dharma Code no texto.');
    }
    const [vExist, mExist, dExist] = await Promise.all([
      q('SELECT lower(nome) AS k FROM aln_valores WHERE owner_email = $1', [owner]),
      q('SELECT lower(texto) AS k FROM aln_motivacoes WHERE owner_email = $1', [owner]),
      q('SELECT lower(decisao) AS k FROM aln_dharma WHERE owner_email = $1', [owner]),
    ]);
    const tem = (rows) => new Set(rows.map((x) => x.k));
    const [vs, ms, ds] = [tem(vExist), tem(mExist), tem(dExist)];
    const criados = { valores: 0, motivacoes: 0, dharma: 0 };
    for (const v of r.valores) {
      if (vs.has(v.nome.toLowerCase())) continue;
      await q(
        `INSERT INTO aln_valores (owner_email, nome, emoji, declaracao, porque, categoria, ordem, origem, dia_mudanca)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9)`,
        [owner, v.nome, v.emoji, v.declaracao, v.porque, v.categoria, v.ordem, v.origem, v.diaMudanca]
      );
      criados.valores += 1;
    }
    for (const [i, m] of r.motivacoes.entries()) {
      if (ms.has(m.texto.toLowerCase())) continue;
      await q('INSERT INTO aln_motivacoes (owner_email, texto, destaque, detalhe, ordem) VALUES ($1,$2,$3,$4,$5)', [
        owner,
        m.texto,
        m.destaque,
        m.detalhe,
        i,
      ]);
      criados.motivacoes += 1;
    }
    for (const d of r.dharma) {
      if (ds.has(d.decisao.toLowerCase())) continue;
      await q('INSERT INTO aln_dharma (owner_email, decisao, reacao, sentimento, resultado) VALUES ($1,$2,$3,$4,$5)', [
        owner,
        d.decisao,
        d.reacao,
        d.sentimento,
        d.resultado,
      ]);
      criados.dharma += 1;
    }
    return { success: true, criados };
  },
};
