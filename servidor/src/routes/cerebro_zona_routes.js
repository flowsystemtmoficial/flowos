// ============================================================
// cerebro_zona_routes.js — Segundo Cérebro: Zona de Maestria 🧠
//   Tela central do aprendizado contínuo. Junta os 6 módulos de consumo (cursos, livros, pesquisas, tópicos,
//   fontes de inspiração, frases) com a Zona de Maestria (habilidades valiosas + sabedoria), o aprendizado
//   ativo nas 5 camadas e dois índices: expansão da neuroplasticidade e pensamento ativo.
// ============================================================
import { cerebroPool } from '../db_cerebro.js';
import { requireOwner, todayStr } from './alinhamento_routes.js';
import { addDaysStr } from './alinhamento_identidade_routes.js';
import { cerebroCamadasQueries } from './cerebro_camadas_routes.js';
import { cerebroAprendizadoQueries } from './cerebro_aprendizado_routes.js';
import { cerebroAcervoQueries } from './cerebro_acervo_routes.js';

const qs = (sql, params) =>
  cerebroPool
    .query(sql, params)
    .then((r) => r.rows)
    .catch(() => []);
const pct = (a, b) => (b ? Math.round((a / b) * 100) : 0);
const limita = (v) => Math.max(0, Math.min(100, Math.round(v)));
const ORDEM_NIVEL = { vazio: 0, conceitos: 1, pratica: 2, maestria: 3 };

function zona(alvos) {
  const niveis = { vazio: 0, conceitos: 0, pratica: 0, maestria: 0 };
  for (const a of alvos) niveis[a.nivel] = (niveis[a.nivel] || 0) + 1;
  // Pontuação 0–100: conceitos valem 1, prática 2, maestria 3 (sobre o máximo possível).
  const pontos = alvos.reduce((s, a) => s + (ORDEM_NIVEL[a.nivel] || 0), 0);
  return {
    total: alvos.length,
    niveis,
    pontuacao: alvos.length ? pct(pontos, alvos.length * 3) : 0,
    destaques: [...alvos]
      .sort((x, y) => (ORDEM_NIVEL[y.nivel] || 0) - (ORDEM_NIVEL[x.nivel] || 0) || y.cumpridos - x.cumpridos || y.referencias - x.referencias)
      .slice(0, 6)
      .map((a) => ({ tipo: a.tipo, id: a.id, nome: a.nome, nivel: a.nivel, cumpridos: a.cumpridos, proximo: a.proximo })),
  };
}

export const cerebroZonaQueries = {
  'cerebro:zonaMaestria': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const de30 = addDaysStr(today, -29);
    const de7 = addDaysStr(today, -6);
    const um = (sql, p = [owner]) => qs(sql, p).then((r) => r[0] || {});

    const [camadas, aprendizado, frase, livros, cursos, pesquisas, topicos, fontes, frases, conexoes, ativo, passivo, revisoes7, livroAtual, cursoAtual] =
      await Promise.all([
        cerebroCamadasQueries['cerebro:camadas'](req, args).catch(() => null),
        cerebroAprendizadoQueries['cerebro:aprendizado'](req, args).catch(() => null),
        cerebroAcervoQueries['cerebro:fraseDoDia'](req, args).catch(() => null),
        um(`SELECT COUNT(*)::int AS total, COUNT(*) FILTER (WHERE status = 'lendo')::int AS ativos,
                   COUNT(*) FILTER (WHERE status = 'lido')::int AS concluidos,
                   COUNT(*) FILTER (WHERE status = 'lido' AND data_termino >= date_trunc('year', CURRENT_DATE))::int AS ano
              FROM cer_livros WHERE owner_email = $1`),
        um(`SELECT COUNT(*)::int AS total, COUNT(*) FILTER (WHERE status = 'fazendo')::int AS ativos,
                   COUNT(*) FILTER (WHERE status = 'concluido' OR feito)::int AS concluidos,
                   COALESCE(SUM(aulas_assistidas), 0)::int AS aulas
              FROM cer_cursos WHERE owner_email = $1`),
        um(`SELECT COUNT(*)::int AS total, COUNT(*) FILTER (WHERE status IN ('a_pesquisar','pesquisando'))::int AS ativos,
                   COUNT(*) FILTER (WHERE status IN ('consumida','aplicada'))::int AS concluidos,
                   COUNT(*) FILTER (WHERE status = 'aplicada')::int AS aplicadas
              FROM cer_pesquisas WHERE owner_email = $1`),
        um(`SELECT COUNT(*)::int AS total, COUNT(*) FILTER (WHERE length(COALESCE(sintese, '')) >= 140)::int AS sintetizados
              FROM cer_topicos WHERE owner_email = $1`),
        um(`SELECT COUNT(*)::int AS total, COUNT(*) FILTER (WHERE inspiracao >= 4)::int AS inspiradoras,
                   COUNT(*) FILTER (WHERE ultima_revisao IS NULL OR ultima_revisao < NOW() - INTERVAL '30 days')::int AS revisar
              FROM cer_fontes WHERE owner_email = $1`),
        um(`SELECT COUNT(*)::int AS total, COUNT(*) FILTER (WHERE created_at >= $2::date)::int AS recentes
              FROM cer_frases WHERE owner_email = $1`, [owner, de30]),
        // Tópicos e em quantos tipos de fonte aparecem (rede neural de conexões).
        qs(`SELECT lower(t) AS t, MIN(t) AS nome, COUNT(DISTINCT origem)::int AS origens, COUNT(*)::int AS refs FROM (
              SELECT unnest(topicos) AS t, 'livro' AS origem FROM cer_livros WHERE owner_email = $1
              UNION ALL SELECT unnest(topicos), 'curso' FROM cer_cursos WHERE owner_email = $1
              UNION ALL SELECT unnest(topicos), 'pesquisa' FROM cer_pesquisas WHERE owner_email = $1
              UNION ALL SELECT topico, 'conceito' FROM cer_conceitos WHERE owner_email = $1 AND topico IS NOT NULL
              UNION ALL SELECT unnest(topicos), 'estudo' FROM cer_estudos WHERE owner_email = $1
            ) x GROUP BY lower(t) ORDER BY origens DESC, refs DESC`, [owner]),
        // Aprendizado ativo nos últimos 30 dias (produzir, praticar, recuperar).
        um(`SELECT
              (SELECT COUNT(*) FROM cer_conceitos WHERE owner_email = $1 AND created_at >= $2::date)::int AS conceitos,
              (SELECT COUNT(*) FROM cer_praticas WHERE owner_email = $1 AND dia >= $2::date)::int AS praticas,
              (SELECT COUNT(*) FROM cer_estudos WHERE owner_email = $1 AND updated_at >= $2::date)::int AS estudos,
              (SELECT COUNT(*) FROM cer_notas WHERE owner_email = $1 AND 'insight' = ANY(tags) AND updated_at >= $2::date)::int AS ideias,
              (SELECT COUNT(*) FROM cer_topicos WHERE owner_email = $1 AND updated_at >= $2::date AND length(COALESCE(sintese, '')) >= 140)::int AS sinteses`,
          [owner, de30]),
        // Consumo (passivo) nos últimos 30 dias.
        um(`SELECT
              (SELECT COUNT(*) FROM cer_livros WHERE owner_email = $1 AND created_at >= $2::date)::int
            + (SELECT COUNT(*) FROM cer_cursos WHERE owner_email = $1 AND created_at >= $2::date)::int
            + (SELECT COUNT(*) FROM cer_pesquisas WHERE owner_email = $1 AND created_at >= $2::date)::int
            + (SELECT COUNT(*) FROM cer_frases WHERE owner_email = $1 AND created_at >= $2::date)::int
            + (SELECT COUNT(*) FROM cer_fontes WHERE owner_email = $1 AND created_at >= $2::date)::int AS n`,
          [owner, de30]),
        um(`SELECT COUNT(*)::int AS n, COUNT(DISTINCT ultima)::int AS dias FROM cer_revisoes WHERE owner_email = $1 AND ultima >= $2::date`, [owner, de7]),
        um(`SELECT id, titulo, paginas_lidas, total_paginas FROM cer_livros WHERE owner_email = $1 AND status = 'lendo' ORDER BY updated_at DESC LIMIT 1`),
        um(`SELECT id, titulo, aulas_assistidas, total_aulas FROM cer_cursos WHERE owner_email = $1 AND status = 'fazendo' ORDER BY updated_at DESC LIMIT 1`),
      ]);

    const alvos = aprendizado?.alvos || [];
    const habilidades = zona(alvos.filter((a) => a.tipo === 'habilidade'));
    const sabedoria = zona(alvos.filter((a) => a.tipo !== 'habilidade'));

    // 🧬 Expansão da neuroplasticidade: novidade + conexões entre fontes + diversidade de tópicos.
    const novos30 = camadas?.placar?.expansao || 0;
    const conectados = conexoes.filter((c) => c.origens >= 2);
    const novidade = limita((novos30 / 12) * 100);
    const conexao = limita(pct(conectados.length, Math.max(1, conexoes.length)) * 1.4);
    const diversidade = limita((conexoes.length / 25) * 100);
    const neuro = Math.round(novidade * 0.35 + conexao * 0.4 + diversidade * 0.25);

    // ⚡ Pensamento ativo: recuperar (revisão), praticar, produzir (conceitos, sínteses, estudos, ideias).
    const acoesAtivas = (ativo.conceitos || 0) + (ativo.praticas || 0) + (ativo.estudos || 0) + (ativo.ideias || 0) + (ativo.sinteses || 0) + (revisoes7.n || 0);
    const consumo = passivo.n || 0;
    const recuperacao = limita(((revisoes7.dias || 0) / 7) * 100);
    const pratica = limita(((aprendizado?.minutosSemana || 0) / 150) * 100);
    const producao = limita((((ativo.conceitos || 0) + (ativo.sinteses || 0) * 2 + (ativo.estudos || 0) * 3 + (ativo.ideias || 0) * 2) / 20) * 100);
    const pensamento = Math.round(recuperacao * 0.35 + pratica * 0.3 + producao * 0.35);
    const proporcao = acoesAtivas + consumo ? pct(acoesAtivas, acoesAtivas + consumo) : 0;

    const proximos = [];
    if (consumo > acoesAtivas * 2 && consumo > 3) proximos.push('📥 Muito consumo e pouca produção: transforme o último conteúdo em 3 conceitos com suas palavras.');
    if ((aprendizado?.revisoesHoje || 0) > 0) proximos.push(`🔁 ${aprendizado.revisoesHoje} revisão(ões) hoje: recuperar da memória é o que fixa.`);
    if ((topicos.total || 0) > (topicos.sintetizados || 0)) proximos.push(`💬 ${topicos.total - topicos.sintetizados} tópico(s) sem síntese: escreva o que você entendeu, sem copiar.`);
    if (conectados.length < 3 && conexoes.length >= 3) proximos.push('🔗 Poucas conexões: escolha 2 tópicos de fontes diferentes e crie um estudo autoral.');
    for (const s of aprendizado?.sugestoes || []) if (proximos.length < 5) proximos.push(s);
    if ((fontes.revisar || 0) > 0 && proximos.length < 5) proximos.push(`✨ ${fontes.revisar} fonte(s) de inspiração sem revisão há 30 dias.`);

    const prog = (a, b) => (b ? pct(a || 0, b) : null);
    return {
      modulos: [
        { chave: 'cursos', titulo: 'Cursos', emoji: '🎓', rota: '/cerebro/cursos', total: cursos.total || 0,
          detalhe: `${cursos.ativos || 0} em andamento · ${cursos.concluidos || 0} concluídos · ${cursos.aulas || 0} aulas`,
          atual: cursoAtual.id ? { id: cursoAtual.id, titulo: cursoAtual.titulo, progresso: prog(cursoAtual.aulas_assistidas, cursoAtual.total_aulas) } : null },
        { chave: 'livros', titulo: 'Livros', emoji: '📖', rota: '/cerebro/biblioteca', total: livros.total || 0,
          detalhe: `${livros.ativos || 0} lendo · ${livros.concluidos || 0} lidos · ${livros.ano || 0} este ano`,
          atual: livroAtual.id ? { id: livroAtual.id, titulo: livroAtual.titulo, progresso: prog(livroAtual.paginas_lidas, livroAtual.total_paginas) } : null },
        { chave: 'pesquisas', titulo: 'Pesquisas', emoji: '🔎', rota: '/cerebro/pesquisas', total: pesquisas.total || 0,
          detalhe: `${pesquisas.ativos || 0} na fila · ${pesquisas.concluidos || 0} consumidas · ${pesquisas.aplicadas || 0} aplicadas`, atual: null },
        { chave: 'topicos', titulo: 'Tópicos', emoji: '💬', rota: '/cerebro/topicos', total: Math.max(topicos.total || 0, conexoes.length),
          detalhe: `${topicos.sintetizados || 0} com síntese · ${conectados.length} conectados entre fontes`, atual: null },
        { chave: 'fontes', titulo: 'Fontes de inspiração', emoji: '✨', rota: '/cerebro/fontes', total: fontes.total || 0,
          detalhe: `${fontes.inspiradoras || 0} muito inspiradoras · ${fontes.revisar || 0} a revisar`, atual: null },
        { chave: 'frases', titulo: 'Frases', emoji: '💭', rota: '/cerebro/frases', total: frases.total || 0,
          detalhe: `${frases.recentes || 0} novas em 30 dias`, atual: null },
      ],
      fraseDoDia: frase?.frase ? { texto: frase.frase.texto, autor: frase.frase.autor || frase.frase.livro || null } : null,
      maestria: { habilidades, sabedoria },
      camadas: (camadas?.camadas || []).map((c) => ({ n: c.n, titulo: c.titulo, sub: c.sub, total: c.total, detalhe: c.detalhe })),
      neuroplasticidade: {
        indice: neuro,
        novidade,
        conexao,
        diversidade,
        novos30,
        conexoes: conectados.slice(0, 8).map((c) => ({ nome: c.nome, origens: c.origens, refs: c.refs })),
      },
      pensamentoAtivo: {
        indice: pensamento,
        recuperacao,
        pratica,
        producao,
        proporcaoAtiva: proporcao,
        acoesAtivas,
        consumo,
        minutosSemana: aprendizado?.minutosSemana || 0,
        diasRevisao7: revisoes7.dias || 0,
      },
      revisoesHoje: aprendizado?.revisoesHoje || 0,
      proximos,
    };
  },
};

