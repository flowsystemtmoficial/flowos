// ============================================================
// alinhamento_forcas_routes.js — Triforce: As 3 Forças Internas do Ser Humano 🎯
//   💪 Autonomia: decisões centradas nos valores, sem interferência externa
//   🧠 Competência: desenvolver o conhecimento para atingir novos níveis de conquista
//   👥 Pertencimento: contribuir para uma tribo e conseguir aliados na jornada
// Juntas formam a Motivação Autônoma (3ª força do Triforce). Cultivo diário pelo
// fechamento do dia (decidi pelos valores? aprendi algo? contribuí com alguém?).
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { todayStr, httpError, requireOwner, optionalDate } from './alinhamento_routes.js';
import { addDaysStr, loadRegistros } from './alinhamento_identidade_routes.js';
import { alinhamentoValores } from './alinhamento_valores_routes.js';
import { cerebroQueries } from './cerebro_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const clamp = (n) => Math.max(0, Math.min(100, Math.round(n)));
const min1 = (x) => Math.min(1, x);

export const TIPOS_CONTRIBUICAO = ['mentoria', 'conteudo', 'apoio', 'servico', 'conexao', 'outro'];

// Dias seguidos (até hoje, ou até ontem se hoje ainda não marcou) com a flag verdadeira.
function sequencia(fechs, campo, today) {
  const sim = new Set(fechs.filter((f) => f[campo] === true).map((f) => f.dia));
  let d = sim.has(today) ? today : addDaysStr(today, -1);
  let n = 0;
  while (sim.has(d)) {
    n += 1;
    d = addDaysStr(d, -1);
  }
  return n;
}

function componente(titulo, emoji, max, frac, detalhe) {
  return { titulo, emoji, max, pontos: Math.round(max * Math.max(0, Math.min(1, frac))), detalhe };
}

export async function tresForcas(req, owner, today = todayStr()) {
  const d7 = addDaysStr(today, -6);
  const d14 = addDaysStr(today, -13);
  const d28 = addDaysStr(today, -27);
  const d30 = addDaysStr(today, -29);
  const [valores, registros, dharma, nao, linksPlano, fechs, revisao, parceiros, trueFans, momentos, contribs, metasAt, livros] =
    await Promise.all([
      alinhamentoValores(req, owner, today),
      loadRegistros(owner),
      q('SELECT COUNT(*)::int AS n FROM aln_dharma WHERE owner_email = $1 AND created_at >= $2', [owner, d30]),
      q('SELECT COUNT(*)::int AS n FROM aln_lista_nao WHERE owner_email = $1 AND created_at >= $2', [owner, d30]),
      q(`SELECT DISTINCT ref_tipo, ref_id FROM aln_valor_links WHERE owner_email = $1 AND ref_tipo IN ('meta','projeto')`, [owner]),
      q(
        `SELECT dia::text AS dia, autonomia, aprendi, contribui FROM aln_fechamentos WHERE owner_email = $1 AND dia >= $2`,
        [owner, addDaysStr(today, -60)]
      ),
      q(
        `SELECT decisoes_proprias FROM aln_reviews WHERE owner_email = $1 AND identity_id IS NULL AND decisoes_proprias IS NOT NULL
          ORDER BY semana DESC LIMIT 1`,
        [owner]
      ),
      q('SELECT COUNT(*)::int AS n, MAX(ultimo_envio)::text AS ultimo FROM aln_parceiros WHERE owner_email = $1 AND ativo', [owner]),
      q('SELECT COUNT(*)::int AS n FROM aln_pessoas WHERE owner_email = $1 AND true_fan', [owner]),
      q('SELECT COUNT(*)::int AS n FROM aln_momentos WHERE owner_email = $1 AND dia >= $2', [owner, d7]),
      q('SELECT COUNT(*)::int AS n FROM aln_contribuicoes WHERE owner_email = $1 AND dia >= $2', [owner, d30]),
      q('SELECT COUNT(*)::int AS n FROM aln_goals WHERE owner_email = $1 AND atingida_em >= $2', [owner, d30]),
      cerebroQueries['cerebro:listLivros'](req, {}).catch(() => null),
    ]);

  const vividos = (cat) => {
    const vs = valores.valores.filter((v) => v.categoria === cat);
    return vs.length ? vs.filter((v) => v.execucoes28d > 0).length / vs.length : 0;
  };
  const diasSim = (campo) => fechs.filter((f) => f.dia >= d7 && f[campo] === true).length;

  // Raiz: metas abertas e projetos ativos ligados a algum valor.
  const ligados = new Set(linksPlano.map((l) => `${l.ref_tipo}:${l.ref_id}`));
  const metasAbertas = registros.meta.filter((m) => !m.atingida_em);
  const projetos = await q(`SELECT id FROM aln_projects WHERE owner_email = $1 AND status IN ('planejado','em_andamento')`, [owner]);
  const plano = [...metasAbertas.map((m) => `meta:${m.id}`), ...projetos.map((p) => `projeto:${p.id}`)];
  const raiz = plano.length ? plano.filter((k) => ligados.has(k)).length / plano.length : 0;

  // 💪 Autonomia
  const decisoesProprias = revisao[0]?.decisoes_proprias ?? null;
  const autonomia = [
    componente('Decisões pela bússola / Dharma Code', '🧭', 20, dharma[0].n / 2, `${dharma[0].n} decisão(ões) registrada(s) em 30 dias`),
    componente('Escolhas conscientes (Lista do Não)', '🚫', 10, nao[0].n / 2, `${nao[0].n} "não" consciente(s) em 30 dias`),
    componente('Plano com raiz nos valores', '🌱', 20, raiz, `${Math.round(raiz * 100)}% das metas e projetos ligados a valores`),
    componente('Valores de Bem-estar vividos', '💗', 20, vividos('bem_estar'), `${Math.round(vividos('bem_estar') * 100)}% vividos em 28 dias`),
    componente(
      'Decisões que foram suas',
      '🙋',
      15,
      decisoesProprias == null ? 0 : decisoesProprias / 5,
      decisoesProprias == null ? 'Responda na revisão da semana' : `${decisoesProprias}/5 na última revisão`
    ),
    componente('Cultivo diário: decidi pelos valores', '☀️', 15, diasSim('autonomia') / 7, `${diasSim('autonomia')}/7 dias`),
  ];

  // 🧠 Competência
  const estudoMin = registros.tarefa
    .filter((t) => !t.diaria && t.feita_em && t.feita_em >= d28 && (t.tipo_tarefa === 'estudo' || t.material_id))
    .reduce((a, t) => a + (t.minutos || 0), 0);
  const mat = await q(
    `SELECT COUNT(*) FILTER (WHERE status = 'concluido')::int AS concluidos, COUNT(*) FILTER (WHERE status = 'consumindo')::int AS consumindo
       FROM aln_skill_items WHERE owner_email = $1 AND tipo IN ('livro','curso','pesquisa','midia')`,
    [owner]
  );
  const skillsAtivas = registros.habilidade.filter((h) => h.status === 'ativa').length;
  const lendo = livros?.resumo?.lendo || 0;
  const lidosAno = livros?.resumo?.lidosNoAno || 0;
  const competencia = [
    componente('Horas de estudo (28 dias)', '⏱️', 20, estudoMin / 480, `${Math.round(estudoMin / 60)}h em tarefas de estudo/materiais`),
    componente(
      'Materiais em consumo e concluídos',
      '📚',
      20,
      min1(mat[0].concluidos / 5) * 0.75 + (mat[0].consumindo ? 0.25 : 0),
      `${mat[0].concluidos} concluído(s) · ${mat[0].consumindo} em andamento`
    ),
    componente('Leitura (Segundo Cérebro)', '📖', 10, (lendo ? 0.5 : 0) + min1(lidosAno / 4) * 0.5, `${lendo} lendo · ${lidosAno} lido(s) no ano`),
    componente('Skills em desenvolvimento', '🧠', 10, skillsAtivas / 2, `${skillsAtivas} habilidade(s) ativa(s)`),
    componente('Novos níveis de conquista', '🏆', 20, metasAt[0].n / 2, `${metasAt[0].n} meta(s) atingida(s) em 30 dias`),
    componente('Valores de Maestria vividos', '🧠', 10, vividos('maestria'), `${Math.round(vividos('maestria') * 100)}% vividos em 28 dias`),
    componente('Cultivo diário: aprendi algo', '☀️', 10, diasSim('aprendi') / 7, `${diasSim('aprendi')}/7 dias`),
  ];

  // 👥 Pertencimento
  const p = parceiros[0];
  const pertencimento = [
    componente('Aliados na jornada', '🤝', 15, p.n ? 1 : 0, p.n ? `${p.n} parceiro(s) de compromisso` : 'Nenhum parceiro de compromisso'),
    componente('Resumo enviado ao parceiro', '✉️', 10, p.ultimo && p.ultimo >= d14 ? 1 : 0, p.ultimo ? `Último em ${p.ultimo.split('-').reverse().join('/')}` : 'Nunca enviado'),
    componente('True Fans', '⭐', 5, trueFans[0].n ? 1 : 0, `${trueFans[0].n} true fan(s)`),
    componente('Tempo de qualidade com pessoas', '💛', 15, momentos[0].n / 3, `${momentos[0].n} momento(s) em 7 dias`),
    componente('Contribuições para a tribo', '🤲', 25, contribs[0].n / 4, `${contribs[0].n} contribuição(ões) em 30 dias`),
    componente('Valores de Legado vividos', '🧭', 15, vividos('legado'), `${Math.round(vividos('legado') * 100)}% vividos em 28 dias`),
    componente('Cultivo diário: contribuí com alguém', '☀️', 15, diasSim('contribui') / 7, `${diasSim('contribui')}/7 dias`),
  ];

  const soma = (cs) => clamp(cs.reduce((a, c) => a + c.pontos, 0));
  const pilaresForca = await q('SELECT id, titulo, icone, forca FROM aln_pillars WHERE owner_email = $1 AND forca IS NOT NULL', [owner]);
  const pilarDe = (f) => pilaresForca.filter((p) => p.forca === f).map((p) => ({ _id: p.id, titulo: p.titulo, icone: p.icone }));
  const forcas = [
    { chave: 'autonomia', titulo: 'Autonomia', emoji: '💪', descricao: 'Decisões centradas nos seus valores, sem interferência externa.', score: soma(autonomia), componentes: autonomia, sequencia: sequencia(fechs, 'autonomia', today), pilares: pilarDe('autonomia') },
    { chave: 'competencia', titulo: 'Competência', emoji: '🧠', descricao: 'Desenvolver o conhecimento para atingir novos níveis de conquista.', score: soma(competencia), componentes: competencia, sequencia: sequencia(fechs, 'aprendi', today), pilares: pilarDe('competencia') },
    { chave: 'pertencimento', titulo: 'Pertencimento', emoji: '👥', descricao: 'Contribuir para uma tribo e conseguir aliados que ajudem a crescer.', score: soma(pertencimento), componentes: pertencimento, sequencia: sequencia(fechs, 'contribui', today), pilares: pilarDe('pertencimento') },
  ];
  const fraca = [...forcas].sort((a, b) => a.score - b.score)[0];
  const recomendacao = {
    autonomia: '💪 Autonomia baixa: passe a próxima decisão difícil pela Bússola de Decisão e diga um "não" consciente esta semana.',
    competencia: '🧠 Competência baixa: bloqueie um horário de estudo, avance um material da sua habilidade principal e registre o que aprendeu.',
    pertencimento: '👥 Pertencimento baixo: registre uma contribuição para alguém da sua tribo ou envie o resumo da semana ao seu parceiro.',
  }[fraca.chave];
  return { score: clamp((forcas[0].score + forcas[1].score + forcas[2].score) / 3), forcas, fraca: fraca.chave, recomendacao };
}

export const alinhamentoForcasQueries = {
  'alinhamento:tresForcas': async (req) => {
    const owner = await requireOwner(req);
    return tresForcas(req, owner, todayStr());
  },

  'alinhamento:listContribuicoes': async (req) => {
    const owner = await requireOwner(req);
    const r = await q(
      `SELECT c.id, c.dia::text AS dia, c.descricao, c.tipo, c.tribo, c.pessoa_id, p.nome AS pessoa, c.pillar_id, pl.titulo AS pilar
         FROM aln_contribuicoes c LEFT JOIN aln_pessoas p ON p.id = c.pessoa_id LEFT JOIN aln_pillars pl ON pl.id = c.pillar_id
        WHERE c.owner_email = $1 ORDER BY c.dia DESC, c.created_at DESC LIMIT 200`,
      [owner]
    );
    const tribos = [...new Set(r.map((c) => c.tribo).filter(Boolean))].sort((a, b) => a.localeCompare(b, 'pt-BR'));
    return { contribuicoes: r.map(toConvex), tribos };
  },
};

export const alinhamentoForcasMutations = {
  'alinhamento:salvarContribuicao': async (req, args) => {
    const owner = await requireOwner(req);
    const descricao = String(args.descricao ?? '').trim();
    if (!descricao) throw httpError('Descreva a contribuição.');
    const tipo = args.tipo || 'outro';
    if (!TIPOS_CONTRIBUICAO.includes(tipo)) throw httpError('Tipo inválido.');
    if (args.pessoaId) {
      const p = await q('SELECT id FROM aln_pessoas WHERE id = $1 AND owner_email = $2', [args.pessoaId, owner]);
      if (!p[0]) throw httpError('Pessoa não encontrada.', 404);
    }
    if (args.pillarId) {
      const pl = await q('SELECT id FROM aln_pillars WHERE id = $1 AND owner_email = $2', [args.pillarId, owner]);
      if (!pl[0]) throw httpError('Pilar não encontrado.', 404);
    }
    const vals = [descricao, tipo, String(args.tribo ?? '').trim().slice(0, 80) || null, args.pessoaId || null, optionalDate(args.dia, 'Dia') || todayStr(), args.pillarId || null];
    if (args.id) {
      await q('UPDATE aln_contribuicoes SET descricao = $1, tipo = $2, tribo = $3, pessoa_id = $4, dia = $5, pillar_id = $6 WHERE id = $7 AND owner_email = $8', [
        ...vals,
        args.id,
        owner,
      ]);
      return { _id: args.id };
    }
    const r = await q(
      'INSERT INTO aln_contribuicoes (owner_email, descricao, tipo, tribo, pessoa_id, dia, pillar_id) VALUES ($1,$2,$3,$4,$5,$6,$7) RETURNING id',
      [owner, ...vals]
    );
    return { _id: r[0].id };
  },

  'alinhamento:removeContribuicao': async (req, args) => {
    const owner = await requireOwner(req);
    await q('DELETE FROM aln_contribuicoes WHERE id = $1 AND owner_email = $2', [args.id, owner]);
    return { success: true };
  },
};
