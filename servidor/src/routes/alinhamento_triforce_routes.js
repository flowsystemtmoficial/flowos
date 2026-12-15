// ============================================================
// alinhamento_triforce_routes.js — Triforce: as 3 Forças
//   🧭 Alinhamento & Significado (combate ansiedade)
//   ✅ Foco Seletivo (combate estresse, ansiedade e procrastinação)
//   🎯 Motivação Autônoma (autonomia, competência, pertencimento — combate procrastinação)
// Painel com uma nota por força, os 3 inimigos medidos na revisão, energia do dia,
// tarefas travadas, parceiros de compromisso (pertencimento) e a Lista do Não.
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { financeiroPool } from '../db_financeiro.js';
import { toConvex } from './convex_emu_core.js';
import { todayStr, httpError, requireOwner, optionalDate } from './alinhamento_routes.js';
import { execucoes, painelIdentidades, addDaysStr } from './alinhamento_identidade_routes.js';
import { alinhamentoValores } from './alinhamento_valores_routes.js';
import { alinhamentoPilarQueries } from './alinhamento_pilar_routes.js';
import { tresForcas } from './alinhamento_forcas_routes.js';

const clamp = (n, a = 0, b = 100) => Math.max(a, Math.min(b, Math.round(n)));

function nivelForca(score) {
  if (score >= 80) return '🟢 Forte';
  if (score >= 60) return '🟡 Boa';
  if (score >= 40) return '🟠 Frágil';
  return '🔴 Fraca';
}

// Sugestão por causa de trava (anti-procrastinação).
export const SUGESTAO_TRAVA = {
  clareza: 'Escreva o resultado esperado e um primeiro passo concreto de 5 minutos.',
  tamanho: 'Quebre em tarefas de até 30 minutos — crie as partes dentro da batalha.',
  medo: 'Faça a versão feia em 5 minutos. Rascunho primeiro, perfeição depois.',
  capacidade: 'Falta de competência é a raiz: ligue a tarefa a uma habilidade e estude 25 minutos antes de começar.',
  energia: 'Mova para o seu bloco de maior energia ou faça só o primeiro passo agora.',
  outro: 'Pergunte: qual é a menor ação que move isso hoje?',
};

async function dadosSemana(req, owner, today) {
  const desde = addDaysStr(today, -6);
  const [painelIds, tarefasRes, ckRes, vitRes, conqRes, revRes, parcRes, energiaRes, capRes, pqRes, valores, pilares] = await Promise.all([
    painelIdentidades(req, owner, today),
    alinhamentoPool.query(
      `SELECT id, titulo, vital, diaria, top3, feita_em::text AS feita_em, data_prevista::text AS data_prevista,
              data_inicio::text AS data_inicio, minutos, tempo_esperado, status, adiamentos, trava, primeiro_passo,
              energia, project_id, batalha_id, goal_id, vision_id, identity_id, pillar_id, created_at
         FROM aln_tasks WHERE owner_email = $1`,
      [owner]
    ),
    alinhamentoPool.query(
      `SELECT c.task_id, c.dia::text AS dia, c.minutos, t.vital, t.titulo, t.vision_id
         FROM aln_task_checkins c JOIN aln_tasks t ON t.id = c.task_id
        WHERE c.owner_email = $1 AND c.dia >= $2`,
      [owner, desde]
    ),
    alinhamentoPool.query(
      `SELECT COUNT(*)::int AS n FROM aln_project_items WHERE owner_email = $1 AND tipo = 'vitoria' AND data >= $2`,
      [owner, desde]
    ),
    alinhamentoPool.query('SELECT COUNT(*)::int AS n FROM aln_achievements WHERE owner_email = $1 AND data >= $2', [
      owner,
      desde,
    ]),
    alinhamentoPool.query(
      `SELECT semana::text AS semana, ROUND(AVG(ansiedade), 1)::float8 AS ansiedade, ROUND(AVG(estresse), 1)::float8 AS estresse,
              ROUND(AVG(procrastinacao), 1)::float8 AS procrastinacao, ROUND(AVG(nota), 1)::float8 AS nota
         FROM aln_reviews WHERE owner_email = $1 GROUP BY semana ORDER BY semana DESC LIMIT 8`,
      [owner]
    ),
    alinhamentoPool.query('SELECT COUNT(*)::int AS n FROM aln_parceiros WHERE owner_email = $1 AND ativo', [owner]),
    alinhamentoPool.query('SELECT nivel FROM aln_energy_checkins WHERE owner_email = $1 AND dia = $2', [owner, today]),
    alinhamentoPool.query('SELECT capacidade FROM aln_user_settings WHERE owner_email = $1', [owner]),
    alinhamentoPool.query(
      `SELECT
         (SELECT COUNT(*)::int FROM aln_visions WHERE owner_email = $1 AND tipo = 'grande_sonho' AND ativa AND data_conquista IS NULL) AS sonhos,
         (SELECT COUNT(*)::int FROM aln_visions WHERE owner_email = $1 AND tipo = 'grande_sonho' AND ativa AND data_conquista IS NULL
             AND para_quem IS NOT NULL) AS sonhos_para_quem,
         (SELECT COUNT(*)::int FROM aln_projects WHERE owner_email = $1 AND status IN ('planejado','em_andamento')) AS projetos,
         (SELECT COUNT(*)::int FROM aln_projects WHERE owner_email = $1 AND status IN ('planejado','em_andamento')
             AND para_quem IS NOT NULL) AS projetos_para_quem,
         (SELECT COUNT(*)::int FROM aln_lista_nao WHERE owner_email = $1) AS lista_nao`,
      [owner]
    ),
    alinhamentoValores(req, owner, today).catch(() => null),
    alinhamentoPilarQueries['alinhamento:listPilares'](req, {}).catch(() => null),
  ]);
  const forcasInternas = await tresForcas(req, owner, today).catch(() => null);
  const financas = await import('./alinhamento_vida_routes.js')
    .then((m) => m.calcFinancas(req, owner).catch(() => null))
    .catch(() => null);
  return {
    desde,
    identidades: painelIds.identidades,
    tarefas: tarefasRes.rows,
    checkins: ckRes.rows,
    vitorias: vitRes.rows[0].n + conqRes.rows[0].n,
    revisoes: revRes.rows,
    parceiros: parcRes.rows[0].n,
    energiaHoje: energiaRes.rows[0]?.nivel ?? null,
    capacidade: capRes.rows[0]?.capacidade || null,
    pq: pqRes.rows[0],
    valores,
    pilares,
    forcasInternas,
    financas,
  };
}

function calcularTriforce(d, today) {
  const { desde } = d;
  const naSemana = (dia) => dia && dia >= desde && dia <= today;

  // 🧭 Alinhamento: média do Índice de Coerência dos IDs, menos excesso de sonhos.
  const indices = d.identidades.map((i) => i.coerencia?.indice ?? 0);
  const partes = [];
  const detAlinhamento = [];
  if (!indices.length) detAlinhamento.push('Crie seu ID Pessoal: quem você quer ser.');
  else {
    const coerencia = indices.reduce((a, b) => a + b, 0) / indices.length;
    partes.push(coerencia);
    detAlinhamento.push(`Coerência média dos IDs: ${Math.round(coerencia)}%`);
  }
  // Ideias Governantes e valores vividos (👉👉👉) pesam como uma parte da força.
  if (d.valores?.score != null) {
    partes.push(d.valores.score);
    detAlinhamento.push(`Valores: ${d.valores.score}% alinhados (declarados × vividos)`);
    if (d.valores.alertas[0]) detAlinhamento.push(d.valores.alertas[0]);
  } else {
    detAlinhamento.push('Defina sua hierarquia de valores (Horizonte 8).');
  }
  // Pilares da Vida: o equilíbrio (média + pilar mais fraco) entra como terceira parte — área negligenciada pesa.
  const vida = d.pilares?.vida;
  if (vida) {
    partes.push(vida.indice);
    detAlinhamento.push(`Pilares da Vida: ${vida.indice}% de equilíbrio (${vida.status.replace(/^\S+\s/, '')})`);
    if (vida.pilarMaisFraco) {
      detAlinhamento.push(`${vida.pilarMaisFraco.icone || '🏛️'} ${vida.pilarMaisFraco.titulo} pede atenção${vida.acaoSugerida ? `: ${vida.acaoSugerida}` : '.'}`);
    }
  } else {
    detAlinhamento.push('Crie os Pilares da Vida: as áreas que dão sentido ao seu dia.');
  }
  let alinhamento = partes.length ? partes.reduce((a, b) => a + b, 0) / partes.length : 0;
  if (d.pq.sonhos > 3) {
    alinhamento -= (d.pq.sonhos - 3) * 5;
    detAlinhamento.push(`${d.pq.sonhos} grandes sonhos ativos — muitos sonhos dividem a atenção.`);
  }
  if (d.pq.lista_nao > 0) detAlinhamento.push(`Lista do Não: ${d.pq.lista_nao} escolha(s) consciente(s) de não fazer.`);
  else detAlinhamento.push('Lista do Não vazia: o que você decidiu NÃO perseguir agora?');

  // ✅ Foco Seletivo: tempo em vitais, Vital 3 cumprido, carga dentro da capacidade.
  const ex = execucoes(d.tarefas, d.checkins).filter((e) => naSemana(e.dia));
  const minTotal = ex.reduce((a, e) => a + (e.minutos || 0), 0);
  const minVital = ex.filter((e) => e.vital).reduce((a, e) => a + (e.minutos || 0), 0);
  const pctVital = minTotal ? Math.round((minVital / minTotal) * 100) : null;
  const vital3Feitas = d.tarefas.filter((t) => t.top3 && naSemana(t.feita_em)).length;
  const abertasHoje = d.tarefas.filter((t) => {
    if (t.diaria || t.feita_em || t.status === 'cancelado') return false;
    const q = t.data_prevista || t.data_inicio;
    return t.top3 || (q && q <= today);
  });
  const cap = d.capacidade ? ['manha', 'tarde', 'noite'].reduce((a, b) => a + (Number(d.capacidade[b]) || 0), 0) : 0;
  const cargaTarefas = abertasHoje.reduce((a, t) => a + (t.tempo_esperado || 0), 0);
  const execVitais = ex.filter((e) => e.vital).length;
  const parteTempo = pctVital == null ? (execVitais ? 25 : 0) : (pctVital / 100) * 40;
  const parteVital3 = Math.min(1, vital3Feitas / 5) * 30;
  const parteCarga = !cap ? 15 : cargaTarefas <= cap ? 30 : 10;
  const foco = parteTempo + parteVital3 + parteCarga;
  const detFoco = [
    pctVital == null ? 'Registre o tempo gasto para medir o foco.' : `${pctVital}% do tempo da semana em ações vitais`,
    `Vital 3 cumprido: ${vital3Feitas} tarefa(s) na semana`,
    !cap ? 'Defina sua capacidade diária para proteger a energia.' : cargaTarefas > cap ? 'Hoje está acima da capacidade.' : 'Carga de hoje cabe no seu dia.',
  ];

  // 🎯 Motivação Autônoma: competência (constância + vitórias), autonomia (escolhas) e pertencimento.
  const diasAtivos = new Set(ex.map((e) => e.dia)).size;
  const travadas = d.tarefas.filter((t) => !t.diaria && !t.feita_em && t.status !== 'cancelado' && (t.adiamentos || 0) >= 2);
  const totalPq = d.pq.sonhos + d.pq.projetos;
  const comPq = d.pq.sonhos_para_quem + d.pq.projetos_para_quem;
  const pertencimento = (d.parceiros > 0 ? 15 : 0) + (totalPq ? (comPq / totalPq) * 10 : 0);
  const competencia = (diasAtivos / 7) * 35 + Math.min(1, d.vitorias / 3) * 25;
  const semProcrastinar = Math.max(0, 15 - travadas.length * 5);
  // As 3 Forças Internas (autonomia, competência, pertencimento); tarefas travadas tiram pontos.
  const fi = d.forcasInternas;
  const motivacao = fi
    ? fi.score - Math.min(15, travadas.length * 5)
    : competencia + pertencimento + semProcrastinar;
  const detMotivacao = fi
    ? [
        ...fi.forcas.map((f) => `${f.emoji} ${f.titulo}: ${f.score}%${f.sequencia ? ` · 🔥 ${f.sequencia} dia(s)` : ''}`),
        fi.recomendacao,
        travadas.length ? `🧱 ${travadas.length} tarefa(s) travada(s) (adiadas 2× ou mais)` : null,
      ].filter(Boolean)
    : [
        `Competência: ${diasAtivos}/7 dias com execução · ${d.vitorias} vitória(s) na semana`,
        totalPq ? `Para quem importa: ${comPq}/${totalPq} sonhos e projetos com alguém por trás` : null,
      ].filter(Boolean);

  const forcas = [
    { chave: 'alinhamento', titulo: 'Alinhamento & Significado', emoji: '🧭', combate: 'Ansiedade', score: clamp(alinhamento), detalhes: detAlinhamento },
    { chave: 'foco', titulo: 'Foco Seletivo', emoji: '✅', combate: 'Estresse, Ansiedade & Procrastinação', score: clamp(foco), detalhes: detFoco },
    { chave: 'motivacao', titulo: 'Motivação Autônoma', emoji: '🎯', combate: 'Procrastinação', score: clamp(motivacao), detalhes: detMotivacao },
  ].map((f) => ({ ...f, nivel: nivelForca(f.score) }));
  const fraca = [...forcas].sort((a, b) => a.score - b.score)[0];
  const conselho = {
    alinhamento: 'Sua força mais fraca é o Alinhamento: revise seu ID e corte o que não importa (Lista do Não).',
    foco: 'Sua força mais fraca é o Foco: escolha o Vital 3 e proteja tempo para ele antes de tudo.',
    motivacao: 'Sua força mais fraca é a Motivação: destrave uma tarefa com o primeiro passo de 5 min e conte a alguém.',
  }[fraca.chave];

  return { forcas, triforce: clamp((forcas[0].score + forcas[1].score + forcas[2].score) / 3), fraca: fraca.chave, conselho, travadas };
}

export const alinhamentoTriforceQueries = {
  'alinhamento:painelTriforce': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const d = await dadosSemana(req, owner, today);
    const t = calcularTriforce(d, today);
    const [atual, anterior] = d.revisoes;
    const tendencia = (k) => (atual?.[k] != null && anterior?.[k] != null ? Math.round((atual[k] - anterior[k]) * 10) / 10 : null);

    // Energia de hoje → sugestão de tarefas compatíveis.
    const abertas = d.tarefas.filter((x) => !x.diaria && !x.feita_em && x.status !== 'cancelado');
    let sugestaoEnergia = null;
    if (d.energiaHoje != null) {
      const alvo = d.energiaHoje >= 4 ? 'alta' : d.energiaHoje <= 2 ? 'baixa' : 'media';
      const compat = abertas.filter((x) => x.energia === alvo).slice(0, 3);
      sugestaoEnergia = {
        alvo,
        mensagem:
          alvo === 'alta'
            ? '⚡ Energia alta: ataque agora a batalha mais difícil.'
            : alvo === 'baixa'
              ? '🪫 Energia baixa: faça versões mini, primeiros passos e tarefas leves. Descanso também é estratégia.'
              : '🔋 Energia média: avance tarefas vitais de duração curta.',
        tarefas: compat.map((x) => ({ _id: x.id, titulo: x.titulo })),
      };
    }

    const abertasHoje = d.tarefas.filter((t) => {
      if (t.diaria || t.feita_em || t.status === 'cancelado') return false;
      const q = t.data_prevista || t.data_inicio;
      return t.top3 || (q && q <= today);
    });
    const cap = d.capacidade ? ['manha', 'tarde', 'noite'].reduce((a, b) => a + (Number(d.capacidade[b]) || 0), 0) : 0;
    const cargaTarefas = abertasHoje.reduce((a, t) => a + (t.tempo_esperado || 0), 0);
    const minutosHoje = d.checkins.filter((c) => c.dia === today).reduce((a, c) => a + (c.minutos || 0), 0);

    const ted = {
      tempo: {
        capacidadeMin: cap,
        cargaHojeMin: cargaTarefas,
        executadoHojeMin: minutosHoje,
        status: !cap ? 'normal' : cargaTarefas > cap ? 'sobrecarga' : 'otimo',
        rotulo: !cap
          ? (cargaTarefas ? `${Math.round((cargaTarefas / 60) * 10) / 10}h de carga` : 'Sem limite definido')
          : `${Math.round((cargaTarefas / 60) * 10) / 10}h / ${Math.round((cap / 60) * 10) / 10}h`,
      },
      energia: {
        nivel: d.energiaHoje,
        rotulo: d.energiaHoje ? ['🪫 Crítica', '😮‍💨 Baixa', '🙂 Média', '💪 Alta', '⚡ Pico'][d.energiaHoje - 1] : 'Não registrado',
      },
      dinheiro: {
        score: d.financas?.score ?? null,
        comprometimentoPct: d.financas?.comprometimentoPct ?? null,
        atrasadas: d.financas?.atrasadas ?? 0,
        alerta: d.financas?.alertas?.[0] || null,
      },
    };

    return {
      hoje: today,
      triforce: t.triforce,
      forcas: t.forcas,
      fraca: t.fraca,
      conselho: t.conselho,
      inimigos: {
        atual: atual ? { semana: atual.semana, ansiedade: atual.ansiedade, estresse: atual.estresse, procrastinacao: atual.procrastinacao } : null,
        tendencia: { ansiedade: tendencia('ansiedade'), estresse: tendencia('estresse'), procrastinacao: tendencia('procrastinacao') },
        historico: [...d.revisoes].reverse(),
      },
      energiaHoje: d.energiaHoje,
      sugestaoEnergia,
      travadas: t.travadas.map((x) => ({
        _id: x.id,
        titulo: x.titulo,
        adiamentos: x.adiamentos,
        trava: x.trava,
        primeiroPasso: x.primeiro_passo,
        sugestao: x.trava ? SUGESTAO_TRAVA[x.trava] : null,
        linkCerebro: x.trava === 'capacidade' ? '/cerebro/biblioteca' : null,
      })),
      sugestoesTrava: SUGESTAO_TRAVA,
      ted,
    };
  },

  'alinhamento:listParceiros': async (req, args) => {
    const owner = await requireOwner(req);
    const r = await alinhamentoPool.query(
      `SELECT id, nome, email, papel, ativo, ultimo_envio::text AS ultimo_envio, created_at
         FROM aln_parceiros WHERE owner_email = $1 ORDER BY created_at ASC`,
      [owner]
    );
    return { parceiros: r.rows.map(toConvex) };
  },

  // Resumo da semana para o parceiro de compromisso (o app envia por e-mail/compartilhar).
  'alinhamento:resumoParceiro': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const d = await dadosSemana(req, owner, today);
    const t = calcularTriforce(d, today);
    const desde = d.desde;
    const [vitorias, focoRes] = await Promise.all([
      alinhamentoPool.query(
        `SELECT titulo FROM aln_project_items WHERE owner_email = $1 AND tipo = 'vitoria' AND data >= $2
         UNION ALL SELECT titulo FROM aln_achievements WHERE owner_email = $1 AND data >= $2 LIMIT 10`,
        [owner, desde]
      ),
      alinhamentoPool.query(
        `SELECT titulo FROM aln_projects WHERE owner_email = $1 AND foco AND status IN ('planejado','em_andamento')`,
        [owner]
      ),
    ]);
    const vitais = d.tarefas.filter((x) => x.vital && x.feita_em && x.feita_em >= desde && !x.diaria).map((x) => x.titulo);
    const linhas = [
      `Minha semana no Triforce (${desde.split('-').reverse().join('/')} – ${today.split('-').reverse().join('/')})`,
      '',
      `Triforce: ${t.triforce}%`,
      ...t.forcas.map((f) => `${f.emoji} ${f.titulo}: ${f.score}% (${f.nivel})`),
      '',
      '🏅 Vitórias:',
      ...(vitorias.rows.length ? vitorias.rows.map((v) => `• ${v.titulo}`) : ['• (nenhuma registrada)']),
      '',
      '⚔️ Batalhas vitais vencidas:',
      ...(vitais.length ? vitais.slice(0, 10).map((v) => `• ${v}`) : ['• (nenhuma)']),
      '',
      '🎯 Projetos em foco:',
      ...(focoRes.rows.length ? focoRes.rows.map((p) => `• ${p.titulo}`) : ['• (nenhum)']),
      ...(t.travadas.length ? ['', '🧱 Onde estou travado:', ...t.travadas.map((x) => `• ${x.titulo}`)] : []),
      '',
      'Obrigado por caminhar comigo. Me cobra na próxima semana! 🙏',
    ];
    return { assunto: `Minha semana — Triforce ${t.triforce}%`, texto: linhas.join('\n') };
  },

  'alinhamento:listNao': async (req, args) => {
    const owner = await requireOwner(req);
    const r = await alinhamentoPool.query(
      `SELECT id, texto, motivo, revisitar_em::text AS revisitar_em, created_at
         FROM aln_lista_nao WHERE owner_email = $1 ORDER BY created_at DESC`,
      [owner]
    );
    return { itens: r.rows.map(toConvex), hoje: todayStr() };
  },

  'alinhamento:leiAtracaoDados': async (req) => {
    const owner = await requireOwner(req);
    await initDeclaracoes();
    const hoje = todayStr();

    let rows = (
      await alinhamentoPool.query(
        `SELECT id, titulo, tipo, texto, nivel_desejo,
                ultima_recitacao::text AS ultima_recitacao,
                streak_dias, ativo, ordem, created_at
           FROM aln_declaracoes
          WHERE owner_email = $1 AND ativo IS NOT FALSE
          ORDER BY ordem ASC, created_at ASC`,
        [owner]
      )
    ).rows;

    if (rows.length === 0) {
      for (const d of DECLARACOES_PADRAO) {
        await alinhamentoPool.query(
          `INSERT INTO aln_declaracoes (owner_email, titulo, tipo, texto, nivel_desejo, ordem)
           VALUES ($1, $2, $3, $4, $5, $6)`,
          [owner, d.titulo, d.tipo, d.texto, d.nivel_desejo, d.ordem]
        );
      }
      rows = (
        await alinhamentoPool.query(
          `SELECT id, titulo, tipo, texto, nivel_desejo,
                  ultima_recitacao::text AS ultima_recitacao,
                  streak_dias, ativo, ordem, created_at
             FROM aln_declaracoes
            WHERE owner_email = $1 AND ativo IS NOT FALSE
            ORDER BY ordem ASC, created_at ASC`,
          [owner]
        )
      ).rows;
    }

    const declaracoes = rows.map((r) => ({
      _id: r.id,
      id: r.id,
      titulo: r.titulo,
      tipo: r.tipo,
      texto: r.texto,
      nivelDesejo: r.nivel_desejo,
      ultimaRecitacao: r.ultima_recitacao,
      recitadoHoje: r.ultima_recitacao === hoje,
      streakDias: r.streak_dias || 0,
      ativo: r.ativo !== false,
      ordem: r.ordem || 0,
    }));

    const totalRecitadasHoje = declaracoes.filter((d) => d.recitadoHoje).length;
    const maiorStreak = declaracoes.reduce((acc, d) => Math.max(acc, d.streakDias), 0);

    return {
      hoje,
      totalRecitadasHoje,
      totalDeclaracoes: declaracoes.length,
      maiorStreak,
      declaracoes,
      citacaoMagna:
        'A definição de comprometer-se é: dedicar-se incondicionalmente. A palavra-chave é: incondicionalmente.',
      comparativo: {
        afirmacao: {
          rotulo: 'Afirmação',
          emoji: '🔮',
          definicao:
            'Enunciado positivo segundo o qual um objetivo que você pretende alcançar já está se concretizando.',
          exemplo: 'Eu já sou uma pessoa milionária, já sinto isso.',
          vozInterna: 'Uma voz dentro da nossa cabeça costuma responder: "Isso não é verdade, é lorota."',
          efeito: 'A mente lógica rejeita de imediato por perceber a incoerência com a realidade física presente.',
        },
        declaracao: {
          rotulo: 'Declaração',
          emoji: '⚡',
          definicao:
            'O anúncio formal da intenção de empreender um dado curso de ação ou de adotar uma posição específica.',
          exemplo:
            'Eu estou comprometido(a) a dar o máximo de mim todos os dias para construir meus 2 sistemas de liberdade financeira, cada vez mais aumentando minhas fontes de renda passiva e diminuindo meu tempo comprometido com trabalho ativo.',
          vozInterna:
            'Por outro lado, declarar não é dizer que algo já é real, e sim que temos a intenção de fazer ou de ser alguma coisa. É uma posição que a voz consegue aceitar, porque não estamos afirmando que é verdade agora, mas um propósito para o futuro.',
          efeito:
            'Uma declaração é também, por definição, formal. É a emissão formal de uma energia que penetra no universo e percorre o nosso corpo. Outra palavra importante da definição de declaração é AÇÃO.',
        },
      },
      niveisRiqueza: [
        {
          nivel: 1,
          rotulo: '1. Eu quero ser rico',
          emoji: '😍',
          postura: 'Passiva',
          significado: '"Pegarei tudo o que cair no meu colo."',
          explicacao:
            'Desejar é inócuo se desprovido de ação e compromisso. Milhões querem ser ricos, mas esperar a sorte não transforma destinos.',
          allIn: false,
        },
        {
          nivel: 2,
          rotulo: '2. Eu escolho ser rico',
          emoji: '📝',
          postura: 'Decisão ativa',
          significado:
            'A palavra decisão vem do latim decidere, que equivale a "eliminar todas as outras alternativas".',
          explicacao:
            'Optar conscientemente, cortar pontes com desculpas e assumir a responsabilidade de construir riqueza.',
          allIn: false,
        },
        {
          nivel: 3,
          rotulo: '3. Eu me comprometo a ser rico',
          badge: 'ALL IN',
          emoji: '✅',
          postura: 'Compromisso Incondicional (Caminho do Guerreiro)',
          significado:
            'O significado de comprometer-se é "dedicar-se sem restrições", o que exige não se refrear e dar 100% de tudo o que se tem para obter riqueza. Isso requer disposição para fazer o que for necessário durante o tempo que for preciso. É o caminho do guerreiro. Nenhuma desculpa, nenhum se, nenhum mas, nenhum talvez - e o fracasso não é uma opção. O caminho do guerreiro é simples: "Serei rico ou morrerei tentando."',
          explicacao:
            'A definição de comprometer-se é: dedicar-se incondicionalmente. A palavra-chave é: incondicionalmente.',
          allIn: true,
        },
      ],
      processoManifestacao: {
        formula: 'P-S-A = R',
        titulo: 'O Processo de Manifestação: P-S-A = R 🧠',
        lema: 'Mude como pensa, que teu resultado com certeza será diferente.',
        modeloFinanceiro:
          'O modelo financeiro de uma pessoa consiste numa combinação dos seus pensamentos, dos seus sentimentos e das suas ações em questões de dinheiro.',
        passos: [
          { sigla: 'P', nome: 'Pensamentos', seta: 'conduzem a sentimentos', icone: 'psychology' },
          { sigla: 'S', nome: 'Sentimentos', seta: 'conduzem a ações', icone: 'favorite' },
          { sigla: 'A', nome: 'Ações', seta: 'conduzem a resultados', icone: 'bolt' },
          { sigla: 'R', nome: 'Resultados', seta: 'o destino alcançado', icone: 'emoji_events' },
        ],
      },
      manifestoLiberdade: {
        titulo: 'Manifesto da Liberdade Financeira',
        textoPrincipal:
          'Eu estou comprometido(a) e dando o máximo de mim todos os dias para construir meus 2 sistemas de liberdade financeira, cada vez mais aumentando minhas fontes de renda passiva e diminuindo meu tempo comprometido com trabalho ativo.',
        pactoTempoVida:
          'Eu não troco meu tempo de vida e meu suado esforço pra gastar com coisas que só me trazem satisfação temporária e não a vida que eu sempre sonhei em ter, e não a liberdade completa do ser que eu tenho buscado incessantemente durante anos.',
        focoFiltro:
          'Meu foco é sempre no Big Money e no máximo Good Money, o que não estiver dentro desse grupo é apenas distração do meu caminho único, não me interessa e eu elimino da minha vida.',
        exercitoSoldados:
          'Absolutamente qualquer real que eu ganho é um soldado do meu patrimônio e somados se tornam um exército sólido e invencível do meu império.',
        categoriasDinheiro: [
          {
            tipo: 'big_money',
            titulo: 'Big Money',
            emoji: '💎',
            potencial: 'Pelo menos R$ 100.000 por mês',
            regra: 'Potencial de me dar pelo menos R$ 100.000 por mês',
            acao: 'Foco prioritário absoluto',
            cor: '#06B6D4',
          },
          {
            tipo: 'good_money',
            titulo: 'Good Money',
            emoji: '💰',
            potencial: 'Pelo menos R$ 10.000 por mês',
            regra: 'Potencial de me dar pelo menos R$ 10.000 por mês',
            acao: 'Aceitável / Ponte de escala',
            cor: '#F5C542',
          },
          {
            tipo: 'distracao',
            titulo: 'Distração',
            emoji: '❌',
            potencial: 'Potencial máximo de 4 dígitos',
            regra: 'Potencial máximo de 4 dígitos (elimino da minha vida)',
            acao: 'Eliminar imediatamente da minha vida',
            cor: '#EF4444',
          },
        ],
      },
      modeloDinheiro: await getModeloDinheiro(owner),
    };
  },

  'alinhamento:modeloDinheiro': async (req) => {
    const owner = await requireOwner(req);
    return await getModeloDinheiro(owner);
  },

  'alinhamento:decisaoFinanceira': async (req) => {
    const owner = await requireOwner(req);
    return await getDecisaoFinanceira(owner);
  },
};

export const alinhamentoTriforceMutations = {
  'alinhamento:simularDecisaoCompra': async (req, args) => {
    const valor = Number(args.valor);
    if (isNaN(valor) || valor <= 0) {
      throw httpError('Valor da compra deve ser maior que zero.');
    }
    const economiaExigida = Math.round(valor * 0.30 * 100) / 100;
    const taxaJuros = 0.13;
    const taxaInflacao = 0.045;

    const projecoes = [
      {
        prazo: '5 anos',
        anos: 5,
        jurosCompostos: Math.round(valor * Math.pow(1 + taxaJuros, 5) * 100) / 100,
        inflacao: Math.round(valor * Math.pow(1 + taxaInflacao, 5) * 100) / 100,
      },
      {
        prazo: '10 anos',
        anos: 10,
        jurosCompostos: Math.round(valor * Math.pow(1 + taxaJuros, 10) * 100) / 100,
        inflacao: Math.round(valor * Math.pow(1 + taxaInflacao, 10) * 100) / 100,
      },
      {
        prazo: '20 anos',
        anos: 20,
        jurosCompostos: Math.round(valor * Math.pow(1 + taxaJuros, 20) * 100) / 100,
        inflacao: Math.round(valor * Math.pow(1 + taxaInflacao, 20) * 100) / 100,
      },
    ];

    return {
      valorCompra: valor,
      economiaRecomendada: economiaExigida,
      regra: 'A cada 1 real economize R$ 0,30',
      projecoes,
    };
  },

  'alinhamento:salvarModeloDinheiro': async (req, args) => {
    const owner = await requireOwner(req);
    await initModeloDinheiro();
    const lifestyle = Number(args.lifestyleIdealMensal);
    if (isNaN(lifestyle) || lifestyle <= 0) {
      throw httpError('Custo do lifestyle mensal deve ser maior que zero.');
    }
    const taxaFixa = 13.0; // Taxa de retorno anual é fixa em 13% (Regra dos 13% a.a.)

    await alinhamentoPool.query(
      `INSERT INTO aln_user_settings (owner_email, lifestyle_ideal_mensal, taxa_liberdade_pct)
       VALUES ($1, $2, $3)
       ON CONFLICT (owner_email) DO UPDATE
       SET lifestyle_ideal_mensal = EXCLUDED.lifestyle_ideal_mensal,
           taxa_liberdade_pct = EXCLUDED.taxa_liberdade_pct,
           updated_at = NOW()`,
      [owner, lifestyle, taxaFixa]
    );

    return await getModeloDinheiro(owner);
  },

  'alinhamento:recitarDeclaracao': async (req, args) => {
    const owner = await requireOwner(req);
    await initDeclaracoes();
    const id = args.id;
    if (!id) throw httpError('ID da declaração é obrigatório.');
    const hoje = todayStr();
    const ontem = addDaysStr(hoje, -1);

    const r = await alinhamentoPool.query(
      `SELECT id, ultima_recitacao::text AS ultima_recitacao, streak_dias
         FROM aln_declaracoes WHERE id = $1 AND owner_email = $2`,
      [id, owner]
    );
    if (!r.rows[0]) throw httpError('Declaração não encontrada.', 404);

    const dec = r.rows[0];
    let streak = Number(dec.streak_dias || 0);

    if (dec.ultima_recitacao === hoje) {
      // Já recitado hoje, mantém o streak
    } else if (dec.ultima_recitacao === ontem) {
      streak += 1;
    } else {
      streak = 1;
    }

    await alinhamentoPool.query(
      `UPDATE aln_declaracoes
          SET ultima_recitacao = $1, streak_dias = $2, updated_at = NOW()
        WHERE id = $3 AND owner_email = $4`,
      [hoje, streak, id, owner]
    );

    return { success: true, recitadoHoje: true, streakDias: streak };
  },

  'alinhamento:salvarDeclaracao': async (req, args) => {
    const owner = await requireOwner(req);
    await initDeclaracoes();
    const titulo = String(args.titulo || '').trim().slice(0, 255);
    if (!titulo) throw httpError('Informe o título da declaração.');
    const texto = String(args.texto || '').trim();
    if (!texto) throw httpError('Informe o texto da declaração.');
    const tipo = String(args.tipo || 'declaracao').trim();
    const nivelDesejo = Math.max(1, Math.min(3, Number(args.nivelDesejo || 3)));
    const ativo = args.ativo !== false;

    if (args.id) {
      const r = await alinhamentoPool.query(
        `UPDATE aln_declaracoes
            SET titulo = $1, texto = $2, tipo = $3, nivel_desejo = $4, ativo = $5, updated_at = NOW()
          WHERE id = $6 AND owner_email = $7 RETURNING id`,
        [titulo, texto, tipo, nivelDesejo, ativo, args.id, owner]
      );
      if (!r.rows[0]) throw httpError('Declaração não encontrada.', 404);
      return { _id: args.id };
    }

    const r = await alinhamentoPool.query(
      `INSERT INTO aln_declaracoes (owner_email, titulo, texto, tipo, nivel_desejo, ativo)
       VALUES ($1, $2, $3, $4, $5, $6) RETURNING id`,
      [owner, titulo, texto, tipo, nivelDesejo, ativo]
    );
    return { _id: r.rows[0].id };
  },

  'alinhamento:removerDeclaracao': async (req, args) => {
    const owner = await requireOwner(req);
    await initDeclaracoes();
    await alinhamentoPool.query(
      'DELETE FROM aln_declaracoes WHERE id = $1 AND owner_email = $2',
      [args.id, owner]
    );
    return { success: true };
  },

  'alinhamento:registrarEnergia': async (req, args) => {
    const owner = await requireOwner(req);
    const nivel = Math.round(Number(args.nivel));
    if (!(nivel >= 1 && nivel <= 5)) throw httpError('Energia de 1 a 5.');
    await alinhamentoPool.query(
      `INSERT INTO aln_energy_checkins (owner_email, dia, nivel) VALUES ($1, $2, $3)
       ON CONFLICT (owner_email, dia) DO UPDATE SET nivel = EXCLUDED.nivel`,
      [owner, todayStr(), nivel]
    );
    return { success: true };
  },

  'alinhamento:salvarParceiro': async (req, args) => {
    const owner = await requireOwner(req);
    const nome = String(args.nome || '').trim().slice(0, 120);
    if (!nome) throw httpError('Informe o nome.');
    const email = String(args.email || '').trim().toLowerCase() || null;
    if (email && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) throw httpError('E-mail inválido.');
    const papel = String(args.papel || '').trim().slice(0, 120) || null;
    const ativo = args.ativo !== false;
    if (args.id) {
      const r = await alinhamentoPool.query(
        'UPDATE aln_parceiros SET nome = $1, email = $2, papel = $3, ativo = $4 WHERE id = $5 AND owner_email = $6 RETURNING id',
        [nome, email, papel, ativo, args.id, owner]
      );
      if (!r.rows[0]) throw httpError('Parceiro não encontrado.', 404);
      return { _id: args.id };
    }
    const r = await alinhamentoPool.query(
      'INSERT INTO aln_parceiros (owner_email, nome, email, papel, ativo) VALUES ($1,$2,$3,$4,$5) RETURNING id',
      [owner, nome, email, papel, ativo]
    );
    return { _id: r.rows[0].id };
  },

  'alinhamento:removeParceiro': async (req, args) => {
    const owner = await requireOwner(req);
    await alinhamentoPool.query('DELETE FROM aln_parceiros WHERE id = $1 AND owner_email = $2', [args.id, owner]);
    return { success: true };
  },

  // Marca que o resumo foi enviado ao parceiro hoje.
  'alinhamento:marcarEnvioParceiro': async (req, args) => {
    const owner = await requireOwner(req);
    await alinhamentoPool.query('UPDATE aln_parceiros SET ultimo_envio = $1 WHERE id = $2 AND owner_email = $3', [
      todayStr(),
      args.id,
      owner,
    ]);
    return { success: true };
  },

  'alinhamento:salvarNao': async (req, args) => {
    const owner = await requireOwner(req);
    const texto = String(args.texto || '').trim().slice(0, 255);
    if (!texto) throw httpError('Escreva o que você decidiu não fazer.');
    const motivo = String(args.motivo || '').trim() || null;
    const revisitar = optionalDate(args.revisitarEm, 'Data para revisitar');
    if (args.id) {
      const r = await alinhamentoPool.query(
        'UPDATE aln_lista_nao SET texto = $1, motivo = $2, revisitar_em = $3 WHERE id = $4 AND owner_email = $5 RETURNING id',
        [texto, motivo, revisitar, args.id, owner]
      );
      if (!r.rows[0]) throw httpError('Item não encontrado.', 404);
      return { _id: args.id };
    }
    const r = await alinhamentoPool.query(
      'INSERT INTO aln_lista_nao (owner_email, texto, motivo, revisitar_em) VALUES ($1,$2,$3,$4) RETURNING id',
      [owner, texto, motivo, revisitar]
    );
    return { _id: r.rows[0].id };
  },

  'alinhamento:removeNao': async (req, args) => {
    const owner = await requireOwner(req);
    await alinhamentoPool.query('DELETE FROM aln_lista_nao WHERE id = $1 AND owner_email = $2', [args.id, owner]);
    return { success: true };
  },
};

// ── Funções de Apoio do Schema de Declarações ──

export async function ensureDeclaracoesSchema() {
  await alinhamentoPool.query(`
    CREATE TABLE IF NOT EXISTS aln_declaracoes (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      owner_email VARCHAR(255) NOT NULL,
      titulo VARCHAR(255) NOT NULL,
      tipo VARCHAR(50) NOT NULL DEFAULT 'declaracao',
      texto TEXT NOT NULL,
      nivel_desejo SMALLINT NOT NULL DEFAULT 3,
      ultima_recitacao DATE,
      streak_dias INTEGER NOT NULL DEFAULT 0,
      ativo BOOLEAN NOT NULL DEFAULT TRUE,
      ordem INTEGER NOT NULL DEFAULT 0,
      created_at TIMESTAMPTZ DEFAULT NOW(),
      updated_at TIMESTAMPTZ DEFAULT NOW()
    );
    CREATE INDEX IF NOT EXISTS idx_aln_declaracoes_owner ON aln_declaracoes(owner_email, ativo, ordem);
  `).catch((err) => console.error('[aln_declaracoes] schema err:', err?.message));
}

let _declaracoesInit = false;
async function initDeclaracoes() {
  if (_declaracoesInit) return;
  _declaracoesInit = true;
  await ensureDeclaracoesSchema();
}

const DECLARACOES_PADRAO = [
  {
    titulo: 'Declaração Mestra de Liberdade Financeira',
    tipo: 'declaracao',
    texto: 'Eu estou comprometido(a) a dar o máximo de mim todos os dias para construir meus 2 sistemas de liberdade financeira, cada vez mais aumentando minhas fontes de renda passiva e diminuindo meu tempo comprometido com trabalho ativo.',
    nivel_desejo: 3,
    ordem: 1,
  },
  {
    titulo: 'O Caminho do Guerreiro (ALL IN)',
    tipo: 'compromisso',
    texto: 'Eu me dedico sem restrições. Dou 100% de tudo o que tenho para obter riqueza e liberdade. Disposição incondicional para fazer o que for necessário durante o tempo que for preciso. Nenhuma desculpa, nenhum se, nenhum mas, nenhum talvez: o fracasso não é uma opção. Serei rico ou morrerei tentando.',
    nivel_desejo: 3,
    ordem: 2,
  },
  {
    titulo: 'Emissão de Energia Formal & Ação',
    tipo: 'declaracao',
    texto: 'Minha declaração é formal. É a emissão de uma energia que penetra no universo e percorre o meu corpo, unindo propósito inabalável com ação física diária.',
    nivel_desejo: 2,
    ordem: 3,
  },
  {
    titulo: 'O Exército de Soldados do Meu Império',
    tipo: 'compromisso',
    texto: 'Absolutamente qualquer real que eu ganho é um soldado do meu patrimônio e somados se tornam um exército sólido e invencível do meu império. Meu foco é sempre no Big Money e no Good Money; toda distração eu elimino da minha vida.',
    nivel_desejo: 3,
    ordem: 4,
  },
];

// ── Modelo de Dinheiro / Framework de Liberdade Financeira (@gurisonhador) ──

export async function ensureModeloDinheiroSchema() {
  await alinhamentoPool.query(`
    ALTER TABLE aln_user_settings ADD COLUMN IF NOT EXISTS lifestyle_ideal_mensal NUMERIC(14,2) DEFAULT 10000.00;
    ALTER TABLE aln_user_settings ADD COLUMN IF NOT EXISTS taxa_liberdade_pct NUMERIC(6,2) DEFAULT 13.00;
  `).catch((err) => console.error('[aln_user_settings] modelo_dinheiro schema err:', err?.message));
}

let _modeloDinheiroInit = false;
async function initModeloDinheiro() {
  if (_modeloDinheiroInit) return;
  _modeloDinheiroInit = true;
  await ensureModeloDinheiroSchema();
}

export async function getModeloDinheiro(owner) {
  await initModeloDinheiro();

  const [userSettingsRes, expRes] = await Promise.all([
    alinhamentoPool.query(
      `SELECT lifestyle_ideal_mensal::float8 AS lifestyle_ideal_mensal,
              taxa_liberdade_pct::float8 AS taxa_liberdade_pct,
              reserva_atual::float8 AS reserva_atual,
              renda_mensal::float8 AS renda_mensal
         FROM aln_user_settings WHERE owner_email = $1`,
      [owner]
    ),
    financeiroPool.query(
      `SELECT COALESCE(SUM(valor_mensal), 0)::float8 AS total_mensal
         FROM fin_expenses
        WHERE owner_email = $1`,
      [owner]
    ).catch(() => ({ rows: [{ total_mensal: 0 }] })),
  ]);

  const st = userSettingsRes.rows[0] || {};
  const lifestyleSistema = Number(expRes.rows[0]?.total_mensal) || 0;
  const automaticoFinanceiro = lifestyleSistema > 0;

  // Se houver despesas no sistema financeiro, puxa automaticamente o lifestyle atual real!
  const lifestyleMensal = automaticoFinanceiro
    ? Math.round(lifestyleSistema * 100) / 100
    : (st.lifestyle_ideal_mensal && st.lifestyle_ideal_mensal > 0 ? st.lifestyle_ideal_mensal : 10000.0);

  // Taxa de retorno anual fixa da Regra dos 13% a.a. (@gurisonhador)
  const taxaLiberdadePct = 13.0;
  const taxaDecimal = 0.13;

  // Custo de Vida Anual = Custo do Lifestyle Atual x 12
  const custoVidaAnual = Math.round(lifestyleMensal * 12 * 100) / 100;

  // Regra de 3 dos 13%:
  // Patrimonio Liquido (100%) / Custo de Vida Anual (13%)
  // Patrimonio Liquido = (Custo de Vida Anual x 100) / 13 = Custo de Vida Anual / 0,13
  const patrimonioAlvo = Math.round((custoVidaAnual / taxaDecimal) * 100) / 100;

  // Patrimonio Liquido Atual Real do usuario: soma das contas bancarias ativas, aportes e ativos geradores de caixa
  let totalContas = 0;
  let totalInvestidoContas = 0;
  let totalAportes = 0;
  let totalAtivosCaixa = 0;
  let rendaAtivosCaixa = 0;
  try {
    const [cRes, iRes, aRes] = await Promise.all([
      financeiroPool.query(
        `SELECT COALESCE(SUM(saldo_atual), 0)::float8 AS saldo,
                COALESCE(SUM(investido_na_conta), 0)::float8 AS investido
           FROM fin_contas WHERE owner_email = $1 AND ativa IS NOT FALSE`,
        [owner]
      ),
      financeiroPool.query(
        `SELECT COALESCE(SUM(valor), 0)::float8 AS total
           FROM fin_investments WHERE owner_email = $1`,
        [owner]
      ),
      financeiroPool.query(
        `SELECT COALESCE(SUM(valor_investido), 0)::float8 AS total,
                COALESCE(SUM(renda_mensal), 0)::float8 AS renda
           FROM fin_ativos_caixa WHERE owner_email = $1 AND ativo IS NOT FALSE`,
        [owner]
      ).catch(() => ({ rows: [{ total: 0, renda: 0 }] })),
    ]);
    totalContas = Number(cRes.rows[0]?.saldo) || 0;
    totalInvestidoContas = Number(cRes.rows[0]?.investido) || 0;
    totalAportes = Number(iRes.rows[0]?.total) || 0;
    totalAtivosCaixa = Number(aRes.rows[0]?.total) || 0;
    rendaAtivosCaixa = Number(aRes.rows[0]?.renda) || 0;
  } catch (err) {
    console.warn('[modeloDinheiro] contas/investimentos fallback:', err?.message);
  }

  const reservaAtual = Number(st.reserva_atual) || 0;
  const patrimonioAtualReal = totalContas + totalInvestidoContas + totalAportes + totalAtivosCaixa;
  const patrimonioAtual = Math.round(Math.max(patrimonioAtualReal, reservaAtual) * 100) / 100;

  const progressoPct = patrimonioAlvo > 0 ? Math.min(100, Math.round((patrimonioAtual / patrimonioAlvo) * 1000) / 10) : 0;
  const faltamParaLiberdade = Math.max(0, Math.round((patrimonioAlvo - patrimonioAtual) * 100) / 100);

  // Renda Passiva Mensal Atual: soma a renda real cadastrada nos ativos de caixa + estimativa 13% a.a. sobre o restante
  const patrimonioSemAtivosCaixa = Math.max(0, patrimonioAtual - totalAtivosCaixa);
  const rendaPassivaMensalAtual = Math.round((rendaAtivosCaixa + ((patrimonioSemAtivosCaixa * taxaDecimal) / 12)) * 100) / 100;
  const coberturaLifestylePct = lifestyleMensal > 0 ? Math.min(100, Math.round((rendaPassivaMensalAtual / lifestyleMensal) * 1000) / 10) : 0;

  return {
    titulo: 'Modelo de Dinheiro',
    autor: '@gurisonhador',
    perguntaCentral: 'Qual é o valor da minha liberdade?',
    lifestyleIdealMensal: lifestyleMensal,
    automaticoFinanceiro,
    taxaLiberdadePct,
    custoVidaAnual,
    patrimonioAlvo,
    patrimonioAtual,
    progressoPct,
    faltamParaLiberdade,
    rendaPassivaMensalAtual,
    coberturaLifestylePct,
    totalContas,
    totalInvestidoContas,
    totalAportes,
    resumoFormula: {
      formulaTexto: 'Patrimônio Líquido = (Custo de Vida Anual × 100) / 13  ou  (Custo de Vida Anual / 0,13)',
      regraDeTres: [
        { label: 'Patrimônio Líquido', pct: '100%' },
        { label: 'Custo de Vida Anual', pct: `${taxaLiberdadePct}%` },
      ],
      exemploImagem: {
        custoAnual: 120000,
        lifestyleMensal: 10000,
        patrimonioLiquido: 923000,
        texto: 'Ex: Custo de vida Anual: R$ 120.000 => Patrimônio Líquido = R$ 923.000',
      },
    },
    doisSistemas: [
      {
        id: 'renda_passiva',
        titulo: 'Árvore da Fortuna de Renda Passiva',
        emoji: '🌳',
        badge: 'Sistema 1',
        tipo: 'Passivo / Liberdade de Tempo',
        subtitulo: 'O dinheiro trabalhando incansavelmente para você',
        descricao: 'Construção contínua de ativos geradores de fluxo de caixa sem depender do seu tempo físico: Fundos Imobiliários, Dividendos, Renda Fixa / Tesouro a 13% a.a., Royalties e Negócios Automatizados.',
        meta: `Gerar R$ ${lifestyleMensal.toLocaleString('pt-BR', { minimumFractionDigits: 2 })}/mês no piloto automático.`,
        cor: '#10B981',
      },
      {
        id: 'renda_ativa',
        titulo: 'Aumentar Rendimentos Ativos',
        emoji: '🚀',
        badge: 'Sistema 2',
        tipo: 'Ativo / Motor de Aceleração',
        subtitulo: 'Capacidade máxima de gerar caixa no curto e médio prazo',
        descricao: 'Aceleração agressiva de receitas por meio de habilidades de alto valor, foco exclusivo em Big Money (R$ 100k+) e Good Money (R$ 10k+), cortando distrações para irrigar e alimentar a Árvore da Fortuna.',
        meta: 'Multiplicar aportes mensais e acelerar a conquista do patrimônio alvo.',
        cor: '#06B6D4',
      },
    ],
    quatroPilares: [
      {
        numero: 1,
        nome: 'Rendimentos',
        emoji: '💵',
        conceito: 'A Torneira de Entrada',
        descricao: 'Rendimentos ativos (trabalho de alto impacto, negócios) + rendimentos passivos (dividendos, juros). Aumentar a capacidade de gerar riqueza.',
        focoAcao: 'Focar em Big Money e novas fontes de receita.',
        cor: '#06B6D4',
      },
      {
        numero: 2,
        nome: 'Poupança',
        emoji: '🛡️',
        conceito: 'A Retenção de Capital',
        descricao: 'Não importa quanto você ganha se você gasta tudo. A taxa de poupança determina a velocidade com que seu exército de soldados é convocado.',
        focoAcao: 'Viver abaixo das possibilidades sem abrir mão do que é essencial.',
        cor: '#F5C542',
      },
      {
        numero: 3,
        nome: 'Investimentos',
        emoji: '📈',
        conceito: 'A Multiplicação Exponencial',
        descricao: 'Colocar o dinheiro para render com consistência a uma taxa alvo de 13% ao ano. Os juros compostos transformam cada real num soldado fiel.',
        focoAcao: 'Aporte mensal religioso e diversificação inteligente.',
        cor: '#10B981',
      },
      {
        numero: 4,
        nome: 'Simplificação',
        emoji: '✨',
        conceito: 'A Otimização da Liberdade',
        descricao: 'Um estilo de vida consciente e livre de desperdícios fúteis. Quanto menor e mais inteligente for o seu custo de vida, menor é o patrimônio necessário para ser 100% livre.',
        focoAcao: 'Reduzir custos supérfluos diminui a meta de liberdade imediatamente.',
        cor: '#8B5CF6',
      },
    ],
  };
}

// ── Framework de Decisão Financeira (@gurisonhador) ──

export async function getDecisaoFinanceira(owner) {
  const modelo = await getModeloDinheiro(owner);
  const taxaJuros = (modelo.taxaLiberdadePct || 13.0) / 100.0;
  const taxaInflacao = 0.045; // 4.5% a.a. media de inflacao

  // Gera pontos da curva de projecao de 0 a 20 anos para 1 real
  const anosProjecao = [0, 1, 2, 3, 5, 7, 10, 15, 20];
  const curva = anosProjecao.map((ano) => {
    const valorJurosCompostos = Math.round(Math.pow(1 + taxaJuros, ano) * 100) / 100;
    const valorInflacao = Math.round(Math.pow(1 + taxaInflacao, ano) * 100) / 100;
    return {
      ano,
      jurosCompostos: valorJurosCompostos,
      inflacao: valorInflacao,
      diferencaReal: Math.round((valorJurosCompostos - valorInflacao) * 100) / 100,
    };
  });

  return {
    titulo: 'Framework de Decisão Financeira',
    autor: '@gurisonhador',
    emoji: '🧠💰',
    regraLongoPrazo: {
      texto: 'Pensar em longo prazo: A cada 1 real economize R$ 0,30',
      taxaPoupancaPct: 30.0,
      valorEconomiaPorReal: 0.30,
    },
    citacaoMagna: 'Para lidar com R$ 1 milhão você precisa aprender a gerenciar R$ 1',
    resumoInflacao: {
      titulo: 'Efeito dos Juros Compostos vs. Inflação',
      lema: 'Seu dinheiro deve superar a inflação',
      observacao: 'A inflação não cresce exponencialmente',
      taxaJurosUtilizada: modelo.taxaLiberdadePct || 13.0,
      taxaInflacaoMedia: 4.5,
      curvaProjecao: curva,
    },
    categorias: [
      {
        id: 'preciso',
        nome: 'Preciso',
        rotulo: 'Necessidades Básicas / Essenciais',
        emoji: '🟢',
        cor: '#10B981',
        descricao: 'Alimentação saudável, moradia, contas básicas, saúde, sobrevivência e ferramentas do ofício.',
        impactoTempo: 'Sobrevivência e fundação do presente',
        regra: 'Pagar com qualidade e sem desperdícios.',
      },
      {
        id: 'amo',
        nome: 'Amo',
        rotulo: 'O que eu quero fazer sem me importar com dinheiro',
        emoji: '💖',
        cor: '#EC4899',
        descricao: 'Paixões verdadeiras, vocação de vida, momentos inesquecíveis com pessoas amadas, evolução espiritual e mental.',
        impactoTempo: 'Significado profundo e infinito',
        regra: 'O verdadeiro destino e recompensa da sua liberdade financeira.',
      },
      {
        id: 'gosto',
        nome: 'Gosto',
        rotulo: 'Me traz alegria no médio prazo apenas (até 6 meses)',
        emoji: '🟡',
        cor: '#F5C542',
        descricao: 'Confortos, viagens de lazer, roupas novas, gadgets, hobbies sazonais e itens de bem-estar.',
        impactoTempo: 'Alegria temporária de até 6 meses',
        regra: 'Planejar com antecedência e moderação, sem comprometer a taxa de 30%.',
      },
      {
        id: 'quero',
        nome: 'Quero',
        rotulo: 'Satisfação temporária',
        emoji: '⚪',
        cor: '#94A3B8',
        descricao: 'Compras por impulso, delivery por ansiedade, futilidades de status, dopamina rápida de minutos ou horas.',
        impactoTempo: 'Satisfação fugaz (dias ou horas)',
        regra: 'Eliminar imediatamente ou aplicar a regra de resfriamento de 72 horas.',
      },
    ],
    combinacoesDeOuro: [
      {
        tipo: 'mais_comum',
        tag: '+COMUM',
        titulo: 'PRECISO E GOSTO',
        emoji: '🌟',
        cor: '#06B6D4',
        descricao: 'O equilíbrio saudável e sustentável da sua rotina diária.',
        exemplo: 'Comer refeições saudáveis e gostosas, morar num lugar aconchegante, ter um ambiente de trabalho confortável.',
      },
      {
        tipo: 'mais_significativo',
        tag: '+SIGNIFICATIVO',
        titulo: 'PRECISO E AMO',
        emoji: '❤️',
        cor: '#EF4444',
        descricao: 'O ápice da realização humana e o direcionamento supremo do seu dinheiro.',
        exemplo: 'Investir na sua missão de vida, educar seus filhos, criar negócios que transformam vidas e comprar sua liberdade de tempo.',
      },
    ],
  };
}
