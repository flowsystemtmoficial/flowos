// ============================================================
// alinhamento_identidade_routes.js — Alinhamento APP: ID Pessoal
// Identidade que conecta visões (vision board / grandes sonhos), metas,
// conquistas/marcos, habilidades e tarefas, com XP e nível do avatar.
// Tabelas aln_identities, aln_identity_items, aln_goals, aln_achievements,
// aln_skills, aln_tasks (schema criado em alinhamento_routes.js).
// ============================================================
import { alertaRetomada } from './habitos_fluidos.js';
import crypto from 'crypto';
import { alinhamentoPool } from '../db_alinhamento.js';
import { cerebroPool } from '../db_cerebro.js';
import { toConvex, JWT_SECRET } from './convex_emu_core.js';

export function gerarWidgetKey(owner) {
  return crypto
    .createHmac('sha256', String(JWT_SECRET))
    .update(`triforce_widget_v1:${String(owner).toLowerCase().trim()}`)
    .digest('hex')
    .slice(0, 32);
}

export function validarWidgetKey(owner, key) {
  if (!owner || !key || String(key).trim().length < 16) return false;
  const k = String(key).trim().toLowerCase();
  const emailNorm = String(owner).toLowerCase().trim();
  for (const secret of [String(JWT_SECRET)]) {
    const full = crypto
      .createHmac('sha256', secret)
      .update(`triforce_widget_v1:${emailNorm}`)
      .digest('hex');
    if (full.startsWith(k)) return true;
  }
  return false;
}

async function buscarCapaLivroAuto(titulo, autor) {
  const q = [titulo, autor].filter(Boolean).join(' ').trim();
  if (!q) return null;
  try {
    const ctrl = new AbortController();
    const timer = setTimeout(() => ctrl.abort(), 3500);
    const res = await fetch(
      `https://www.googleapis.com/books/v1/volumes?q=${encodeURIComponent(q)}&maxResults=3`,
      { signal: ctrl.signal }
    );
    clearTimeout(timer);
    if (res.ok) {
      const data = await res.json();
      for (const item of data?.items || []) {
        const links = item?.volumeInfo?.imageLinks;
        const raw = links?.thumbnail || links?.smallThumbnail;
        if (raw) return String(raw).replace(/^http:\/\//i, 'https://').replace('&edge=curl', '');
      }
    }
  } catch (_) {}
  try {
    const ctrl = new AbortController();
    const timer = setTimeout(() => ctrl.abort(), 3500);
    const res = await fetch(
      `https://openlibrary.org/search.json?q=${encodeURIComponent(q)}&limit=3`,
      { signal: ctrl.signal }
    );
    clearTimeout(timer);
    if (res.ok) {
      const data = await res.json();
      for (const doc of data?.docs || []) {
        if (doc?.cover_i) {
          return `https://covers.openlibrary.org/b/id/${doc.cover_i}-L.jpg`;
        }
      }
    }
  } catch (_) {}
  return null;
}
import { todayStr, httpError, requireOwner, fileUrl, optionalDate } from './alinhamento_routes.js';

const IDENTITY_COLS = 'id, titulo, descricao, icone, capa_storage_id, created_at, updated_at';

// Seções de texto/imagem da página do ID Pessoal (momento = imagem).
const SECOES_ID = [
  'traco', 'motivacao', 'filosofia_vida', 'principio', 'rotina', 'filosofia_performance', 'dor', 'momento',
  // 5 Pilares da ID Pessoal Poderosa: desejos de reconhecimento, crenças e modelos mentais.
  'reconhecimento', 'crenca_forte', 'crenca_limitante', 'modelo_mental',
];

// ── XP e nível do avatar ──────────────────────────────────────────────────────
// Premia alinhamento, não volume: batalhas vitais valem muito mais que tarefas comuns,
// execução que serve a uma visão ganha bônus e constância (sequência) é recompensada.
export const XP = {
  tarefa: 2, // tarefa comum vencida (única ou dia de uma diária)
  tarefaVital: 15, // batalha vital vencida
  bonusAlinhamento: 0.5, // +50% quando a execução serve a uma visão (tarefas e metas)
  sequenciaDia: 3, // por dia de batalha vital diária a partir do 3º dia seguido
  sequenciaInicio: 3,
  semanaPerfeita: 50, // a cada 7 dias seguidos de uma batalha vital diária
  hora: 2, // por hora gasta em tarefas
  meta: 100, // por meta atingida
  conquista: 30,
  marco: 150,
  horaEstudo: 5, // por hora de estudo em habilidades
  habilidadeDominada: 100,
};

// XP de conhecimento de uma habilidade: horas (prática + materiais), domínio e materiais concluídos.
const XP_MATERIAL = { livro: 40, curso: 60, pesquisa: 10, midia: 5 };
export function xpHabilidade(h) {
  const m = h.mat || {};
  const horas = (Number(h.horas) || 0) + (m.horas_materiais || 0);
  return (
    Math.floor(horas * XP.horaEstudo) +
    (h.status === 'dominada' ? XP.habilidadeDominada : 0) +
    (m.livros_lidos || 0) * XP_MATERIAL.livro +
    (m.cursos_concluidos || 0) * XP_MATERIAL.curso +
    (m.pesquisas_concluidas || 0) * XP_MATERIAL.pesquisa +
    (m.midias_consumidas || 0) * XP_MATERIAL.midia
  );
}

function statusXpConhecimento(xp) {
  if (xp >= 1500) return '🧠 Mestre';
  if (xp >= 700) return '🎯 Especialista';
  if (xp >= 300) return '🛠️ Praticante';
  if (xp >= 100) return '📘 Aprendiz';
  return '🌱 Iniciante';
}

// Indicadores de uma habilidade (consumo de materiais + conhecimento).
function statsHabilidade(h) {
  const m = h.mat || {};
  const total = (m.livros || 0) + (m.cursos || 0) + (m.pesquisas || 0) + (m.midias || 0);
  const concluidos =
    (m.livros_lidos || 0) + (m.cursos_concluidos || 0) + (m.pesquisas_concluidas || 0) + (m.midias_consumidas || 0);
  const progressoConsumo = total ? Math.round((concluidos / total) * 100) : null;
  let statusConsumo = '⚪ Sem materiais';
  if (total && concluidos === total) statusConsumo = '✅ Tudo consumido';
  else if (total && progressoConsumo >= 75) statusConsumo = '🔥 Reta final';
  else if (total && (concluidos || m.consumindo)) statusConsumo = '📖 Consumindo';
  else if (total) statusConsumo = '📥 Na fila';
  const xp = xpHabilidade(h);
  return {
    totalLivros: m.livros || 0,
    livrosLidos: m.livros_lidos || 0,
    totalCursos: m.cursos || 0,
    cursosConcluidos: m.cursos_concluidos || 0,
    totalPesquisas: m.pesquisas || 0,
    pesquisasConcluidas: m.pesquisas_concluidas || 0,
    totalMidia: m.midias || 0,
    midiaConsumida: m.midias_consumidas || 0,
    consumindo: m.consumindo || 0,
    totalExperts: m.experts || 0,
    totalInspiracoes: m.inspiracoes || 0,
    totalTopicos: m.topicos || 0,
    totalMateriais: total,
    materiaisConcluidos: concluidos,
    progressoConsumo,
    statusConsumo,
    horasTotal: Math.round(((Number(h.horas) || 0) + (m.horas_materiais || 0)) * 10) / 10,
    xpConhecimento: xp,
    statusXp: statusXpConhecimento(xp),
  };
}

// Dificuldade da conquista multiplica o XP base (conquista 30 · marco 150).
const MULT_DIFICULDADE = { facil: 0.7, media: 1, dificil: 1.7, epica: 2.7 };
export function xpDaConquista(c) {
  const base = c.tipo === 'marco' ? XP.marco : XP.conquista;
  return Math.round(base * (MULT_DIFICULDADE[c.dificuldade] || 1));
}

// XP de uma execução (sem sequência): base vital/comum + bônus se serve a uma visão.
function xpExecucao(vital, servindoVisao) {
  const base = vital ? XP.tarefaVital : XP.tarefa;
  return base + (servindoVisao ? Math.round(base * XP.bonusAlinhamento) : 0);
}

// XP de sequência de um dia vencido, dado o tamanho da sequência naquele dia.
function xpSequencia(diasSeguidos) {
  let xp = diasSeguidos >= XP.sequenciaInicio ? XP.sequenciaDia : 0;
  if (diasSeguidos > 0 && diasSeguidos % 7 === 0) xp += XP.semanaPerfeita;
  return xp;
}

// Custo para passar do nível N para o N+1: 100 × N.
function nivelDoXp(total) {
  let nivel = 1;
  let resto = total;
  while (resto >= 100 * nivel) {
    resto -= 100 * nivel;
    nivel += 1;
  }
  return { nivel, xpNoNivel: resto, xpProximoNivel: 100 * nivel, xpRestante: 100 * nivel - resto };
}

function statusAvatar(nivel) {
  if (nivel >= 35) return '👑 Lenda';
  if (nivel >= 20) return '🧙 Mestre';
  if (nivel >= 10) return '⚔️ Guerreiro';
  if (nivel >= 5) return '🛡️ Aprendiz';
  return '🌱 Iniciante';
}

// ── Tarefas Vitais: listas de valores ─────────────────────────────────────────
export const TIPOS_TAREFA = ['tarefa', 'conteudo', 'reuniao', 'sprint', 'consultoria', 'estudo', 'operacional', 'pessoal'];
export const STATUS_TAREFA = ['a_fazer', 'em_andamento', 'aguardando', 'feito', 'cancelado'];
export const RECORRENCIAS = ['nenhuma', 'diaria', 'semanal', 'quinzenal', 'mensal', 'trimestral', 'anual'];
export const TIPOS_CONTEUDO = ['video', 'short', 'reels', 'post', 'carrossel', 'story', 'live', 'artigo', 'podcast', 'newsletter'];
export const STATUS_CONTEUDO = ['ideia', 'roteiro', 'gravacao', 'edicao', 'agendado', 'publicado'];
// Os 6 elementos da simplicidade de um hábito (Hábitos & Rotina).
export const SIMPLICIDADE_CHAVES = ['tempo', 'dinheiro', 'fisico', 'cognitivo', 'social', 'rotina'];
// Métricas aceitas em kpis (números ≥ 0).
export const KPI_CHAVES = [
  'views', 'alcance', 'impressoes', 'likes', 'comentarios', 'compartilhamentos', 'salvamentos', 'seguidores',
  'inscritos', 'horasExibicao', 'ctr', 'retencao', 'cliquesLink',
];

// ── Registros ligados a um ID (CRUD genérico) ─────────────────────────────────
// type: text | int | num | bool | date | enum | ref (UUID de outra tabela do dono)
const REGISTROS = {
  meta: {
    table: 'aln_goals',
    fields: {
      visionId: { col: 'vision_id', type: 'ref' },
      pillarId: { col: 'pillar_id', type: 'ref' },
      titulo: { col: 'titulo', type: 'text', required: true },
      progresso: { col: 'progresso', type: 'int', min: 0, max: 100, def: 0 }, // manual (sem alvo nem ciclos menores)
      dataAlvo: { col: 'data_alvo', type: 'date' },
      atingidaEm: { col: 'atingida_em', type: 'date' },
      parentId: { col: 'parent_id', type: 'ref' }, // ciclo maior
      alvo: { col: 'alvo', type: 'num', min: 0 },
      atual: { col: 'atual', type: 'num', min: 0, def: 0 },
      unidade: { col: 'unidade', type: 'text' },
      prioridade: { col: 'prioridade', type: 'enum', values: ['alta', 'media', 'baixa'] },
      ciclo: { col: 'ciclo', type: 'enum', values: ['anual', 'semestral', 'trimestral', 'mensal', 'semanal'] },
      revisao: { col: 'revisao', type: 'text' }, // revisão de performance
      projectId: { col: 'project_id', type: 'ref' },
      foco: { col: 'foco', type: 'bool', def: false }, // meta crucialmente importante (máx. 3)
      cicloId: { col: 'ciclo_id', type: 'ref' }, // ciclo de 12 semanas
      audaciosa: { col: 'audaciosa', type: 'bool', def: false }, // 🚀 meta audaciosa (BHAG, 10x)
      orcamento: { col: 'orcamento', type: 'num', min: 0 }, // dinheiro planejado
      investido: { col: 'investido', type: 'num', min: 0 }, // dinheiro já investido
    },
  },
  conquista: {
    table: 'aln_achievements',
    fields: {
      visionId: { col: 'vision_id', type: 'ref' },
      titulo: { col: 'titulo', type: 'text', required: true },
      tipo: { col: 'tipo', type: 'enum', values: ['conquista', 'marco'], def: 'conquista' },
      oQueFuncionou: { col: 'o_que_funcionou', type: 'text' },
      categoria: { col: 'categoria', type: 'text' },
      dificuldade: { col: 'dificuldade', type: 'enum', values: ['facil', 'media', 'dificil', 'epica'] },
      goalId: { col: 'goal_id', type: 'ref' }, // projeto / plano (meta)
      projectId: { col: 'project_id', type: 'ref' },
      link: { col: 'link', type: 'text', pattern: /^https?:\/\/\S+$/i },
      inicio: { col: 'inicio', type: 'date' },
      data: { col: 'data', type: 'date', defToday: true },
    },
  },
  habilidade: {
    table: 'aln_skills',
    fields: {
      visionId: { col: 'vision_id', type: 'ref' },
      pillarId: { col: 'pillar_id', type: 'ref' },
      nome: { col: 'nome', type: 'text', required: true },
      status: { col: 'status', type: 'enum', values: ['ativa', 'pausada', 'dominada'], def: 'ativa' },
      horas: { col: 'horas', type: 'num', min: 0, def: 0 }, // horas de prática fora dos materiais
      proposito: { col: 'proposito', type: 'text' },
      importancia: { col: 'importancia', type: 'enum', values: ['alta', 'media', 'baixa'] },
      inicio: { col: 'inicio', type: 'date' },
      goalId: { col: 'goal_id', type: 'ref' }, // meta que esta habilidade capacita (processo vital)
      // 🛠️ técnica × 💛 comportamental. Entra como tipoHabilidade: "tipo" já é o tipo do registro (addRegistro).
      tipoHabilidade: { col: 'tipo', type: 'enum', values: ['hard', 'soft'] },
      projectId: { col: 'project_id', type: 'ref' }, // projeto que exige esta habilidade
    },
  },
  tarefa: {
    table: 'aln_tasks',
    fields: {
      visionId: { col: 'vision_id', type: 'ref' },
      pillarId: { col: 'pillar_id', type: 'ref' },
      pillarIds: { col: 'pillar_ids', type: 'text' },
      livroId: { col: 'livro_id', type: 'ref' },
      titulo: { col: 'titulo', type: 'text', required: true },
      vital: { col: 'vital', type: 'bool', def: false },
      diaria: { col: 'diaria', type: 'bool', def: false },
      dataPrevista: { col: 'data_prevista', type: 'date' },
      feitaEm: { col: 'feita_em', type: 'date' },
      minutos: { col: 'minutos', type: 'int', min: 0, def: 0 }, // tempo ideal (hábito) ou gasto (única)
      // Hábito (diaria = true)
      ativo: { col: 'ativo', type: 'bool', def: true },
      mauHabito: { col: 'mau_habito', type: 'bool', def: false },
      comoEvitar: { col: 'como_evitar', type: 'text' },
      gatilhoRecaida: { col: 'gatilho_recaida', type: 'text' },
      nivelConsciencia: { col: 'nivel_consciencia', type: 'int', min: 1, max: 4 },
      cenarioIdeal: { col: 'cenario_ideal', type: 'text' },
      cenarioReduzido: { col: 'cenario_reduzido', type: 'text' },
      cenarioMinimo: { col: 'cenario_minimo', type: 'text' },
      respostaRapida: { col: 'resposta_rapida', type: 'text' },
      substituicao: { col: 'substituicao', type: 'text' },
      consequencia: { col: 'consequencia', type: 'text' },
      revisaoFuncionou: { col: 'revisao_funcionou', type: 'text' },
      revisaoMelhorar: { col: 'revisao_melhorar', type: 'text' },
      diasFixos: { col: 'dias_fixos', type: 'text', pattern: /^[0-6](,[0-6])*$/ }, // 0 = segunda … 6 = domingo
      bloco: { col: 'bloco', type: 'enum', values: ['manha', 'tarde', 'noite', 'qualquer'] },
      horario: { col: 'horario', type: 'text', pattern: /^([01]\d|2[0-3]):[0-5]\d$/ },
      frequenciaSemanal: { col: 'frequencia_semanal', type: 'int', min: 1, max: 7 },
      versaoMini: { col: 'versao_mini', type: 'int', min: 0 },
      unidadeHabito: { col: 'unidade_habito', type: 'text' },
      qtdIdeal: { col: 'qtd_ideal', type: 'num', min: 0 },
      qtdMini: { col: 'qtd_mini', type: 'num', min: 0 },
      goalId: { col: 'goal_id', type: 'ref' }, // plano de ação de uma meta
      projectId: { col: 'project_id', type: 'ref' }, // tarefa de um projeto
      // Tarefas Vitais (única): agenda, tempo, recorrência, conexões e conteúdo.
      evento: { col: 'evento', type: 'bool', def: false },
      dataInicio: { col: 'data_inicio', type: 'date' },
      dataFim: { col: 'data_fim', type: 'date' },
      tempoEsperado: { col: 'tempo_esperado', type: 'int', min: 0 },
      tipoTarefa: { col: 'tipo_tarefa', type: 'enum', values: TIPOS_TAREFA },
      prioridade: { col: 'prioridade', type: 'enum', values: ['alta', 'media', 'baixa'] },
      status: { col: 'status', type: 'enum', values: STATUS_TAREFA },
      recorrencia: { col: 'recorrencia', type: 'enum', values: RECORRENCIAS },
      recorrenciaIntervalo: { col: 'recorrencia_intervalo', type: 'int', min: 1, max: 365 },
      habitId: { col: 'habit_id', type: 'ref' },
      top3: { col: 'top3', type: 'bool', def: false }, // Vital 3: as 3 tarefas que decidem o dia (máx. 3 abertas)
      materialId: { col: 'material_id', type: 'ref' }, // livro/curso da habilidade
      tipoConteudo: { col: 'tipo_conteudo', type: 'enum', values: TIPOS_CONTEUDO },
      statusConteudo: { col: 'status_conteudo', type: 'enum', values: STATUS_CONTEUDO },
      notaRapida: { col: 'nota_rapida', type: 'text' },
      imagens: { col: 'imagens', type: 'ids' }, // storageIds das imagens anexadas (máx. 20)
      temaId: { col: 'tema_id', type: 'ref' },
      canalId: { col: 'canal_id', type: 'ref' },
      clienteId: { col: 'cliente_id', type: 'ref' },
      consultoriaId: { col: 'consultoria_id', type: 'ref' },
      linkConteudo: { col: 'link_conteudo', type: 'text', pattern: /^https?:\/\/\S+$/i },
      kpis: { col: 'kpis', type: 'json' }, // métricas do conteúdo (YouTube / Instagram)
      responsavel: { col: 'responsavel', type: 'text' },
      reuniaoId: { col: 'reuniao_id', type: 'ref' }, // reunião ou sprint de um projeto
      batalhaId: { col: 'batalha_id', type: 'ref' }, // batalha vital do projeto que esta tarefa executa
      // Anti-procrastinação: primeiro passo de 5 min, adiamentos (contados no backend) e o que trava.
      primeiroPasso: { col: 'primeiro_passo', type: 'text' },
      adiamentos: { col: 'adiamentos', type: 'int', min: 0, def: 0 },
      trava: { col: 'trava', type: 'enum', values: ['clareza', 'tamanho', 'medo', 'energia', 'capacidade', 'outro'] },
      skillId: { col: 'skill_id', type: 'ref' }, // habilidade que a tarefa/hábito exercita (ou que destrava a trava "não me sinto capaz")
      energia: { col: 'energia', type: 'enum', values: ['alta', 'media', 'baixa'] }, // energia que a tarefa exige
      // Hábitos & Rotina: Fogg (motivação + habilidade + gatilho) e os 4 estágios (estímulo → desejo → resposta → recompensa).
      gatilho: { col: 'gatilho', type: 'text' }, // "Depois de ___" (estímulo)
      desejo: { col: 'desejo', type: 'text' }, // estado interno buscado
      recompensa: { col: 'recompensa', type: 'text' }, // o que satisfaz logo depois
      motivacao: { col: 'motivacao', type: 'int', min: 1, max: 5 },
      // 6 elementos da simplicidade: 1 = muito simples … 5 = muito difícil.
      simplicidade: { col: 'simplicidade', type: 'json', keys: SIMPLICIDADE_CHAVES, min: 1, max: 5 },
      ritualId: { col: 'ritual_id', type: 'ref' }, // rotina de pré-performance antes de executar
    },
  },
  item: {
    table: 'aln_identity_items',
    fields: {
      secao: { col: 'secao', type: 'enum', values: SECOES_ID, required: true, immutable: true },
      texto: { col: 'texto', type: 'text' },
      storageId: { col: 'storage_id', type: 'text' },
      extra: { col: 'extra', type: 'text' }, // crença limitante → a nova crença que a substitui
    },
  },
};

// DATE → texto e NUMERIC → float no SELECT (sem conversão de fuso / string numérica).
function selectCols(spec) {
  const cols = Object.values(spec.fields).map(({ col, type }) => {
    if (type === 'date') return `${col}::text AS ${col}`;
    if (type === 'num') return `${col}::float8 AS ${col}`;
    return col;
  });
  return ['id', 'identity_id', ...cols, 'created_at'].join(', ');
}

function getSpec(tipo) {
  const spec = REGISTROS[tipo];
  if (!spec) throw httpError('Tipo de registro inválido.');
  return spec;
}

function normalizeRegistro(tipo, spec, args, current = null) {
  const out = {};
  for (const [key, f] of Object.entries(spec.fields)) {
    if (current && f.immutable) continue;
    const raw = args[key] !== undefined ? args[key] : current?.[f.col];
    let v;
    switch (f.type) {
      case 'text':
        v = String(raw ?? '').trim() || null;
        if (v && f.pattern && !f.pattern.test(v)) throw httpError(`Valor inválido em "${key}".`);
        break;
      case 'ref':
        v = raw || null;
        break;
      case 'int':
      case 'num': {
        if (raw === null || raw === undefined || raw === '') {
          v = f.def ?? null;
          break;
        }
        v = Number(raw);
        if (!Number.isFinite(v)) throw httpError(`Valor inválido em "${key}".`);
        if (f.min !== undefined) v = Math.max(f.min, v);
        if (f.max !== undefined) v = Math.min(f.max, v);
        if (f.type === 'int') v = Math.round(v);
        break;
      }
      case 'bool':
        v = raw === null || raw === undefined ? f.def : !!raw;
        break;
      case 'date':
        v = optionalDate(raw, key);
        if (!v && f.defToday && !current) v = todayStr();
        break;
      case 'enum':
        v = raw || f.def || null;
        if (v !== null && !f.values.includes(v)) throw httpError(`Valor inválido em "${key}".`);
        break;
      case 'ids': {
        // Lista de storageIds (texto), sem repetição. Guardada como JSON (coluna JSONB).
        const lista = typeof raw === 'string' ? JSON.parse(raw || 'null') : raw;
        const ids = Array.isArray(lista) ? [...new Set(lista.map((x) => String(x || '').trim()).filter(Boolean))] : [];
        if (ids.length > 20) throw httpError('Máximo de 20 imagens por tarefa.');
        v = ids.length ? JSON.stringify(ids) : null;
        break;
      }
      case 'json': {
        // Só chaves conhecidas e numéricas; vazio = null. Guardado como texto JSON (coluna JSONB).
        const obj = typeof raw === 'string' ? JSON.parse(raw || 'null') : raw;
        const limpo = {};
        for (const k of f.keys || KPI_CHAVES) {
          let n = Number(obj?.[k]);
          if (obj?.[k] === null || obj?.[k] === undefined || obj?.[k] === '' || !Number.isFinite(n) || n < 0) continue;
          if (f.min !== undefined) n = Math.max(f.min, n);
          if (f.max !== undefined) n = Math.min(f.max, Math.round(n));
          limpo[k] = n;
        }
        v = Object.keys(limpo).length ? JSON.stringify(limpo) : null;
        break;
      }
    }
    if (f.required && (v === null || v === undefined)) throw httpError(`Preencha "${key}".`);
    out[f.col] = v;
  }
  if (tipo === 'item') {
    const secao = current?.secao ?? out.secao;
    const storageId = out.storage_id !== undefined ? out.storage_id : current?.storage_id;
    if (secao === 'momento' && !storageId) throw httpError('Envie uma imagem.');
    if (secao !== 'momento' && !out.texto) throw httpError('Escreva o item.');
  }
  return out;
}

export function registroOut(req, row) {
  return { ...toConvex(row), ...(row.storage_id !== undefined ? { url: fileUrl(req, row.storage_id) } : {}) };
}

async function loadIdentity(owner, id) {
  if (!id) throw httpError('ID Pessoal não informado.');
  const res = await alinhamentoPool.query(
    `SELECT ${IDENTITY_COLS} FROM aln_identities WHERE id = $1 AND owner_email = $2 LIMIT 1`,
    [id, owner]
  );
  if (!res.rows[0]) throw httpError('ID Pessoal não encontrado.', 404);
  return res.rows[0];
}

async function assertPillarRef(owner, id) {
  const res = await alinhamentoPool.query('SELECT id FROM aln_pillars WHERE id = $1 AND owner_email = $2', [id, owner]);
  if (!res.rows[0]) throw httpError('Pilar não encontrado.', 404);
}

// Visão do dono (só o necessário para ligar registros a ela).
async function loadVisionRef(owner, id) {
  const res = await alinhamentoPool.query(
    'SELECT id, identity_id, pillar_id FROM aln_visions WHERE id = $1 AND owner_email = $2 LIMIT 1',
    [id, owner]
  );
  if (!res.rows[0]) throw httpError('Visão não encontrada.', 404);
  return res.rows[0];
}

// Carrega metas/conquistas/habilidades/tarefas do dono, opcionalmente de um ID ou de uma visão.
export async function loadRegistros(owner, { identityId = null, visionId = null, pillarId = null } = {}) {
  const out = {};
  await Promise.all(
    ['meta', 'conquista', 'habilidade', 'tarefa'].map(async (tipo) => {
      const spec = REGISTROS[tipo];
      if (pillarId && tipo === 'conquista') {
        out[tipo] = [];
        return;
      }
      const params = [owner];
      let filter = '';
      if (identityId) {
        params.push(identityId);
        filter = 'AND identity_id = $2';
      } else if (visionId) {
        params.push(visionId);
        filter = 'AND vision_id = $2';
      } else if (pillarId) {
        params.push(pillarId);
        filter = tipo === 'tarefa'
          ? "AND (pillar_id = $2 OR $2::text = ANY(string_to_array(COALESCE(pillar_ids, ''), ',')))"
          : 'AND pillar_id = $2';
      }
      const res = await alinhamentoPool.query(
        `SELECT ${selectCols(spec)} FROM ${spec.table} WHERE owner_email = $1 ${filter} ORDER BY created_at ASC`,
        params
      );
      out[tipo] = res.rows;
    })
  );
  // Materiais de cada habilidade (contagens e horas) para XP de conhecimento e consumo.
  if (out.habilidade.length) {
    const mat = await alinhamentoPool.query(
      `SELECT skill_id,
              COUNT(*) FILTER (WHERE tipo = 'livro')::int AS livros,
              COUNT(*) FILTER (WHERE tipo = 'livro' AND status = 'concluido')::int AS livros_lidos,
              COUNT(*) FILTER (WHERE tipo = 'curso')::int AS cursos,
              COUNT(*) FILTER (WHERE tipo = 'curso' AND status = 'concluido')::int AS cursos_concluidos,
              COUNT(*) FILTER (WHERE tipo = 'pesquisa')::int AS pesquisas,
              COUNT(*) FILTER (WHERE tipo = 'pesquisa' AND status = 'concluido')::int AS pesquisas_concluidas,
              COUNT(*) FILTER (WHERE tipo = 'midia')::int AS midias,
              COUNT(*) FILTER (WHERE tipo = 'midia' AND status = 'concluido')::int AS midias_consumidas,
              COUNT(*) FILTER (WHERE tipo IN ('livro','curso','pesquisa','midia') AND status = 'consumindo')::int AS consumindo,
              COUNT(*) FILTER (WHERE tipo = 'expert')::int AS experts,
              COUNT(*) FILTER (WHERE tipo = 'inspiracao')::int AS inspiracoes,
              COUNT(*) FILTER (WHERE tipo = 'topico')::int AS topicos,
              COALESCE(SUM(horas), 0)::float8 AS horas_materiais
         FROM aln_skill_items WHERE owner_email = $1 GROUP BY skill_id`,
      [owner]
    );
    const porSkill = new Map(mat.rows.map((r) => [r.skill_id, r]));
    for (const h of out.habilidade) h.mat = porSkill.get(h.id) || null;
  }
  const params = [owner];
  let filter = '';
  if (identityId) {
    params.push(identityId);
    filter = 'AND t.identity_id = $2';
  } else if (visionId) {
    params.push(visionId);
    filter = 'AND t.vision_id = $2';
  } else if (pillarId) {
    params.push(pillarId);
    filter = 'AND t.pillar_id = $2';
  }
  const ck = await alinhamentoPool.query(
    `SELECT c.task_id, c.dia::text AS dia, c.minutos, c.mini, c.qtd_feita::float8 AS qtd_feita, t.identity_id, t.vision_id, t.pillar_id, t.vital, t.titulo,
            t.dias_fixos
       FROM aln_task_checkins c JOIN aln_tasks t ON t.id = c.task_id
      WHERE c.owner_email = $1 ${filter}`,
    params
  );
  out.checkin = ck.rows;
  return out;
}

// Pilares a que um registro (tarefa/hábito) serve: o próprio (pillar_id), os extras (pillar_ids) ou,
// sem nenhum, o pilar da meta. `pilarDaMeta` = Map(goal_id → pillar_id); aceita também `goal_pillar` já resolvido na query.
export function pilaresDoRegistro(t, pilarDaMeta = null) {
  const ids = new Set(String(t?.pillar_ids || '').split(',').map((i) => i.trim()).filter(Boolean));
  if (t?.pillar_id) ids.add(t.pillar_id);
  if (!ids.size) {
    const daMeta = (t?.goal_id && pilarDaMeta?.get(t.goal_id)) || t?.goal_pillar;
    if (daMeta) ids.add(daMeta);
  }
  return ids;
}

// Vital só vale como vital quando serve a algo: hábito, batalha, projeto, meta, visão, ID, pilar ou Vital 3.
// Tarefa "vital" solta vale XP de tarefa comum (evita inflar o XP marcando tudo como vital).
export function vitalEfetiva(t) {
  if (!t?.vital) return false;
  return !!(
    t.diaria || t.batalha_id || t.project_id || t.goal_id || t.vision_id || t.identity_id || t.pillar_id || t.top3
  );
}

// 🎁 Bônus surpresa (Octógono: imprevisibilidade): ~1 em cada 7 execuções vale XP em dobro.
// Determinístico pela chave (o usuário não sabe qual será — e o XP não muda a cada leitura).
export function surpresa(chave) {
  let h = 0;
  for (const ch of String(chave)) h = (h * 31 + ch.charCodeAt(0)) >>> 0;
  return h % 7 === 3;
}

// Execuções = tarefas únicas concluídas + cada dia vencido de uma tarefa diária.
export function execucoes(tarefa = [], checkin = []) {
  return [
    ...tarefa
      .filter((t) => !t.diaria && t.feita_em)
      .map((t) => ({ titulo: t.titulo, surpresa: surpresa(t.id), vital: vitalEfetiva(t), dia: t.feita_em, minutos: t.minutos || 0, visao: !!t.vision_id })),
    ...checkin.map((c) => ({
      titulo: c.titulo,
      surpresa: surpresa(`${c.task_id}:${c.dia}`),
      vital: c.vital,
      dia: c.dia,
      minutos: c.minutos || 0,
      visao: !!c.vision_id,
    })),
  ];
}

// ── Agenda do hábito ──────────────────────────────────────────────────────────

// Dia da semana com segunda = 0 … domingo = 6.
export function diaSemana(str) {
  const [y, m, d] = str.split('-').map(Number);
  return (new Date(Date.UTC(y, m - 1, d)).getUTCDay() + 6) % 7;
}

// Dias fixos do hábito (Set de 0–6) ou null = todos os dias.
function diasFixos(t) {
  if (!t?.dias_fixos) return null;
  const set = new Set(String(t.dias_fixos).split(',').filter((x) => x !== '').map(Number));
  return set.size ? set : null;
}

// O hábito está programado para o dia? (sem dias fixos = todo dia)
function programado(t, dia) {
  const set = diasFixos(t);
  return !set || set.has(diaSemana(dia));
}

function proximoProgramado(t, dia) {
  let d = addDaysStr(dia, 1);
  for (let i = 0; i < 7 && !programado(t, d); i++) d = addDaysStr(d, 1);
  return d;
}

// Quantas execuções eram esperadas na janela [desde, ate]: dias fixos, frequência semanal ou todos os dias.
export function esperadosNaJanela(t, desde, ate) {
  const total = Math.round((Date.parse(ate) - Date.parse(desde)) / 86400000) + 1;
  const set = diasFixos(t);
  if (set) {
    let n = 0;
    for (let d = desde; d <= ate; d = addDaysStr(d, 1)) if (set.has(diaSemana(d))) n += 1;
    return n;
  }
  if (t.frequencia_semanal) return Math.max(1, Math.round((t.frequencia_semanal * total) / 7));
  return total;
}

// Sequência de dias programados vencidos terminando em `ate` (dias fora da agenda são pulados).
function sequenciaAte(set, ate, t) {
  let n = 0;
  let d = ate;
  for (let i = 0; i < 730; i++) {
    if (t && !programado(t, d)) {
      d = addDaysStr(d, -1);
      continue;
    }
    if (!set.has(d)) break;
    n += 1;
    d = addDaysStr(d, -1);
  }
  return n;
}

// Sequência atual: conta de hoje (ou do último dia programado antes de hoje, se hoje ainda não).
export function sequenciaDias(dias, today, t = null) {
  const set = new Set(dias);
  return set.has(today) ? sequenciaAte(set, today, t) : sequenciaAte(set, addDaysStr(today, -1), t);
}

// XP de sequência acumulado: percorre os check-ins de cada batalha vital diária na ordem da agenda.
function xpSequenciaTotal(checkin = []) {
  let total = 0;
  for (const dias of porChave(checkin.filter((c) => c.vital), 'task_id').values()) {
    const t = dias[0];
    const ordenados = dias.map((c) => c.dia).sort();
    let seguidos = 0;
    let anterior = null;
    for (const dia of ordenados) {
      seguidos = anterior && proximoProgramado(t, anterior) === dia ? seguidos + 1 : 1;
      total += xpSequencia(seguidos);
      anterior = dia;
    }
  }
  return total;
}

// ── Capacidade e carga da rotina ──────────────────────────────────────────────
const BLOCOS_CAP = ['manha', 'tarde', 'noite'];
const BLOCO_LABEL = { manha: 'manhã', tarde: 'tarde', noite: 'noite', qualquer: 'qualquer horário' };
const DIA_LABEL = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];

function fmtMinutos(min) {
  const h = Math.floor(min / 60);
  const m = Math.round(min % 60);
  if (!h) return `${m}min`;
  return m ? `${h}h${String(m).padStart(2, '0')}` : `${h}h`;
}

// Carga planejada (tempo ideal) de cada dia/bloco x capacidade disponível por bloco.
// Hábitos por frequência (sem dias fixos) entram como carga flexível semanal.
function cargaRotina(habitosAtivos, capacidade) {
  const porDia = Array.from({ length: 7 }, (_, dow) => ({
    dow,
    total: 0,
    totalMini: 0,
    porBloco: { manha: 0, tarde: 0, noite: 0, qualquer: 0 },
  }));
  let flexSemanalMin = 0;
  for (const h of habitosAtivos) {
    const un = (h.unidade_habito || 'min').toLowerCase();
    const porTempo = un === 'min' || un === 'h';
    const ideal = porTempo ? (un === 'h' ? Math.round((Number(h.qtd_ideal) || h.minutos || 0) * 60) : (h.minutos || 0)) : 0;
    const mini = porTempo
      ? (un === 'h'
        ? Math.round((Number(h.qtd_mini ?? h.qtd_ideal) || h.versao_mini || 0) * 60)
        : (h.versao_mini != null ? h.versao_mini : ideal))
      : 0;
    const set = diasFixos(h);
    const bloco = h.bloco || 'qualquer';
    if (!set && h.frequencia_semanal && h.frequencia_semanal < 7) {
      flexSemanalMin += ideal * h.frequencia_semanal;
      continue;
    }
    for (let dow = 0; dow < 7; dow++) {
      if (set && !set.has(dow)) continue;
      porDia[dow].porBloco[bloco] += ideal;
      porDia[dow].total += ideal;
      porDia[dow].totalMini += mini;
    }
  }

  const cap = capacidade || null;
  const capDia = cap ? BLOCOS_CAP.reduce((a, b) => a + (Number(cap[b]) || 0), 0) : 0;
  const flexDia = flexSemanalMin / 7;
  const alertas = [];
  if (capDia > 0) {
    // Excesso por bloco, agrupando os dias em que acontece.
    for (const b of BLOCOS_CAP) {
      const limite = Number(cap[b]) || 0;
      if (!limite) continue;
      const dias = porDia.filter((d) => d.porBloco[b] > limite);
      if (!dias.length) continue;
      const pico = Math.max(...dias.map((d) => d.porBloco[b]));
      alertas.push({
        severidade: 'media',
        mensagem: `${BLOCO_LABEL[b][0].toUpperCase()}${BLOCO_LABEL[b].slice(1)} acima da capacidade em ${dias
          .map((d) => DIA_LABEL[d.dow])
          .join(', ')} (até ${fmtMinutos(pico)} para ${fmtMinutos(limite)}). Use versões mini ou mova hábitos de bloco.`,
      });
    }
    // Excesso no dia inteiro (inclui hábitos sem bloco e a média dos flexíveis).
    const lotados = porDia.filter((d) => d.total + flexDia > capDia);
    if (lotados.length) {
      const pior = lotados.reduce((a, b) => (a.total > b.total ? a : b));
      const cabeComMini = pior.totalMini + flexDia <= capDia;
      alertas.push({
        severidade: 'alta',
        mensagem: `Rotina acima do tempo disponível em ${lotados.length} dia(s) — pior: ${DIA_LABEL[pior.dow]} com ${fmtMinutos(
          pior.total + flexDia
        )} para ${fmtMinutos(capDia)}.${cabeComMini ? ' Com as versões mini, cabe.' : ' Nem com as versões mini cabe: desative ou redistribua hábitos.'}`,
      });
    }
  }
  const totalSemanalMin = porDia.reduce((a, d) => a + d.total, 0) + flexSemanalMin;
  return {
    porDia,
    flexSemanalMin,
    totalSemanalMin,
    capacidade: cap,
    capacidadeDiaMin: capDia || null,
    capacidadeSemanalMin: capDia ? capDia * 7 : null,
    usoPct: capDia ? Math.round((totalSemanalMin / (capDia * 7)) * 100) : null,
    alertas,
  };
}

function checkinVenceuDia(row, ck) {
  if (!ck) return false;
  if (ck.qtd_feita == null) return true;
  const un = row.unidade_habito || 'min';
  if (un === 'min') return true;
  const ideal = Number(row.qtd_ideal ?? row.minutos ?? 0) || 0;
  const mini = Number(row.qtd_mini ?? row.versao_mini ?? 0) || ideal;
  const limiar = mini > 0 ? mini : ideal;
  return limiar <= 0 || Number(ck.qtd_feita) >= limiar - 0.001;
}

// Indicadores de um hábito (tarefa diária) a partir dos check-ins.
function statsHabito(row, cks, today) {
  const cksVencidos = cks.filter((c) => checkinVenceuDia(row, c));
  const dias = cksVencidos.map((c) => c.dia).sort();
  const set = new Set(dias);
  const desde = addDaysStr(today, -6);
  const feitosSemana = dias.filter((d) => d >= desde && d <= today).length;
  const esperados = esperadosNaJanela(row, desde, today);
  const qualidadePct = esperados ? Math.min(100, Math.round((feitosSemana / esperados) * 100)) : null;
  const praticaMin = cksVencidos.reduce((acc, c) => acc + (c.minutos || 0), 0);
  const mediaMin = cksVencidos.length ? Math.round(praticaMin / cksVencidos.length) : null;
  const minis = cksVencidos.filter((c) => c.mini).length;

  // Semana corrente (segunda → hoje) para hábitos por frequência.
  const segunda = addDaysStr(today, -diaSemana(today));
  const feitosNaSemanaAtual = dias.filter((d) => d >= segunda && d <= today).length;
  const feitoHoje = set.has(today);

  let programadoHoje = row.ativo !== false && programado(row, today);
  if (programadoHoje && !diasFixos(row) && row.frequencia_semanal && row.frequencia_semanal < 7) {
    programadoHoje = feitoHoje || feitosNaSemanaAtual < row.frequencia_semanal;
  }

  // Próxima vez: hoje se programado e pendente; senão o próximo dia da agenda.
  let proxima = null;
  if (row.ativo !== false) {
    if (programadoHoje && !feitoHoje) proxima = today;
    else if (!diasFixos(row) && row.frequencia_semanal && row.frequencia_semanal < 7 &&
      feitosNaSemanaAtual >= row.frequencia_semanal) proxima = addDaysStr(segunda, 7);
    else proxima = proximoProgramado(row, today);
  }

  // Status de tempo/meta: média praticada x meta ideal.
  const un = row.unidade_habito || 'min';
  const porTempo = un === 'min';
  const ideal = porTempo ? (row.minutos || 0) : (Number(row.qtd_ideal) || row.minutos || 0);
  const miniVal = porTempo ? (row.versao_mini || 0) : (Number(row.qtd_mini) || row.versao_mini || 0);
  let statusTempo = '⚪ Sem registros';
  if (cks.length && ideal > 0) {
    if (!porTempo) {
      statusTempo = cks.every((c) => c.mini) ? '🟡 Na versão mini' : '🟢 Na meta ideal';
    } else if (mediaMin != null) {
      if (mediaMin >= ideal) statusTempo = '🟢 No tempo ideal';
      else if (miniVal && mediaMin <= miniVal) statusTempo = '🟡 Na versão mini';
      else statusTempo = '🟠 Abaixo do ideal';
    }
  } else if (mediaMin != null && porTempo) statusTempo = `⏱️ ${mediaMin} min em média`;

  return {
    ultimaVez: dias.length ? dias[dias.length - 1] : null,
    proxima,
    programadoHoje,
    praticaMin,
    mediaMin,
    execucoesTotal: cks.length,
    minis,
    feitosSemana,
    esperadosSemana: esperados,
    feitosNaSemanaAtual,
    qualidadePct,
    statusTempo,
  };
}

// Tarefa para o app: + feitaHoje / sequência / dias vencidos na semana.
export function tarefaOut(req, row, checkinsPorTarefa, today) {
  const cks = checkinsPorTarefa.get(row.id) || [];
  const cksVencidos = row.diaria ? cks.filter((c) => checkinVenceuDia(row, c)) : cks;
  const dias = cksVencidos.map((c) => c.dia);
  const desde = addDaysStr(today, -6);
  const ckHoje = cks.find((c) => c.dia === today);
  const venceuHoje = row.diaria ? checkinVenceuDia(row, ckHoje) : row.feita_em === today;
  const idealVal = Number(row.qtd_ideal ?? row.minutos ?? 0) || 0;
  const miniVal = Number(row.qtd_mini ?? row.versao_mini ?? 0) || 0;
  const qtdHoje = ckHoje
    ? (ckHoje.qtd_feita != null
        ? Number(ckHoje.qtd_feita)
        : (ckHoje.mini ? miniVal : idealVal))
    : 0;
  return {
    ...registroOut(req, row),
    mauHabito: !!row.mau_habito,
    comoEvitar: row.como_evitar || null,
    gatilhoRecaida: row.gatilho_recaida || null,
    feitaHoje: venceuHoje,
    miniHoje: venceuHoje && !!ckHoje?.mini,
    qtdHoje,
    alertaRetomada: alertaRetomada(row, dias, today),
    sequencia: row.diaria ? sequenciaDias(dias, today, row) : 0,
    diasSemana: row.diaria ? dias.filter((d) => d >= desde && d <= today).length : 0,
    xpPrevisto: xpPrevisto(row, dias, today),
    habito: row.diaria ? statsHabito(row, cks, today) : null,
    imagensUrls: (Array.isArray(row.imagens) ? row.imagens : []).map((id) => fileUrl(req, id)).filter(Boolean),
    ...(row.diaria ? {} : statsTarefaUnica(row, today)),
  };
}

// ── Tarefas Vitais (únicas): prazo, tempo, recorrência, XP e performance do conteúdo ──

const MESES_RECORRENCIA = { mensal: 1, trimestral: 3, anual: 12 };
const DIAS_RECORRENCIA = { diaria: 1, semanal: 7, quinzenal: 14 };

function addMesesStr(str, meses) {
  const [y, m, d] = str.split('-').map(Number);
  const alvo = new Date(Date.UTC(y, m - 1 + meses, 1));
  const ultimo = new Date(Date.UTC(alvo.getUTCFullYear(), alvo.getUTCMonth() + 1, 0)).getUTCDate();
  alvo.setUTCDate(Math.min(d, ultimo));
  return alvo.toISOString().slice(0, 10);
}

// Data seguinte da recorrência (a cada N dias/semanas/meses…).
export function proximaData(dia, recorrencia, intervalo) {
  if (!dia || !recorrencia || recorrencia === 'nenhuma') return null;
  const n = Math.max(1, Number(intervalo) || 1);
  if (DIAS_RECORRENCIA[recorrencia]) return addDaysStr(dia, DIAS_RECORRENCIA[recorrencia] * n);
  if (MESES_RECORRENCIA[recorrencia]) return addMesesStr(dia, MESES_RECORRENCIA[recorrencia] * n);
  return null;
}

// Data-base da tarefa (prazo → início → fim → conclusão).
const baseTarefa = (t) => t.data_prevista || t.data_inicio || t.data_fim || t.feita_em || null;

export function fmtHMin(min) {
  const m = Math.max(0, Math.round(Number(min) || 0));
  return `${Math.floor(m / 60)}:${String(m % 60).padStart(2, '0')}`;
}

// Performance do conteúdo: taxa de engajamento sobre alcance (ou views).
export function performanceKpis(k) {
  if (!k) return null;
  const base = Number(k.alcance) || Number(k.views) || Number(k.impressoes) || 0;
  const interacoes =
    (Number(k.likes) || 0) + (Number(k.comentarios) || 0) + (Number(k.compartilhamentos) || 0) + (Number(k.salvamentos) || 0);
  if (!base) return null;
  const taxa = Math.round((interacoes / base) * 1000) / 10;
  let nivel = '🔴 Baixa';
  if (taxa >= 8) nivel = '🚀 Excelente';
  else if (taxa >= 4) nivel = '🟢 Boa';
  else if (taxa >= 1.5) nivel = '🟡 Média';
  return { engajamento: taxa, nivel };
}

function statsTarefaUnica(t, today) {
  const status = t.feita_em ? 'feito' : t.status || 'a_fazer';
  const prazo = t.data_prevista || t.data_fim || null;
  const diasRestantes = prazo && !t.feita_em ? Math.round((Date.parse(prazo) - Date.parse(today)) / 86400000) : null;
  let statusDeadline = '⚪ Sem prazo';
  if (status === 'cancelado') statusDeadline = '✖️ Cancelada';
  else if (t.feita_em) {
    statusDeadline = prazo && t.feita_em > prazo ? '✅ Feita com atraso' : '✅ Feita no prazo';
  } else if (diasRestantes != null) {
    if (diasRestantes < 0) statusDeadline = `🔴 Atrasada há ${-diasRestantes} dia(s)`;
    else if (diasRestantes === 0) statusDeadline = '🟠 Vence hoje';
    else if (diasRestantes <= 3) statusDeadline = `🟡 Faltam ${diasRestantes} dia(s)`;
    else statusDeadline = `🟢 Faltam ${diasRestantes} dias`;
  }
  const gasto = t.minutos || 0;
  const esperado = t.tempo_esperado || 0;
  let statusTempo = null;
  if (gasto && esperado) {
    if (gasto <= esperado) statusTempo = '🟢 Dentro do esperado';
    else if (gasto <= esperado * 1.3) statusTempo = '🟡 Um pouco acima';
    else statusTempo = '🔴 Bem acima do esperado';
  }
  const xpBase = xpExecucao(vitalEfetiva(t), !!t.vision_id);
  const bonusSurpresa = !!t.feita_em && surpresa(t.id);
  return {
    statusEfetivo: status,
    prazo,
    diasRestantes,
    statusDeadline,
    atrasada: diasRestantes != null && diasRestantes < 0 && status !== 'cancelado',
    tempoGastoMin: gasto,
    tempoGastoH: Math.round((gasto / 60) * 100) / 100,
    tempoGastoHMin: fmtHMin(gasto),
    statusTempo,
    proximaRecorrencia: proximaData(baseTarefa(t), t.recorrencia, t.recorrencia_intervalo),
    xpGanho: t.feita_em ? xpBase * (bonusSurpresa ? 2 : 1) : 0,
    surpresa: bonusSurpresa,
    xpTarefa: xpBase,
    performance: performanceKpis(t.kpis),
    vitalValida: !t.vital || vitalEfetiva(t),
  };
}

// Valida referências da tarefa que mudaram (cadastros, hábito, material, reunião) e regras de status/Vital 3.
async function prepararTarefa(owner, data, current, args) {
  if (data.diaria) return;
  const today = todayStr();
  const mudou = (col) => col in data && data[col] && data[col] !== (current?.[col] ?? null);
  const checar = async (col, sql, msg) => {
    if (!mudou(col)) return;
    const r = await alinhamentoPool.query(sql, [data[col], owner]);
    if (!r.rows[0]) throw httpError(msg, 404);
  };
  for (const [col, tipo] of [['tema_id', 'tema'], ['canal_id', 'canal'], ['cliente_id', 'cliente'], ['consultoria_id', 'consultoria']]) {
    await checar(col, `SELECT id FROM aln_cadastros WHERE id = $1 AND owner_email = $2 AND tipo = '${tipo}'`, 'Cadastro não encontrado.');
  }
  await checar('habit_id', 'SELECT id FROM aln_tasks WHERE id = $1 AND owner_email = $2 AND diaria', 'Hábito não encontrado.');
  await checar('material_id', 'SELECT id FROM aln_skill_items WHERE id = $1 AND owner_email = $2', 'Material não encontrado.');
  await checar(
    'reuniao_id',
    `SELECT id FROM aln_project_items WHERE id = $1 AND owner_email = $2 AND tipo IN ('reuniao','sprint')`,
    'Reunião/sprint não encontrada.'
  );
  // Adiou o prazo de uma tarefa aberta: conta o adiamento (sinal de procrastinação).
  if (current && !current.feita_em && current.data_prevista && data.data_prevista && data.data_prevista > current.data_prevista) {
    data.adiamentos = (Number(current.adiamentos) || 0) + 1;
  } else if (current && args.adiamentos === undefined) {
    data.adiamentos = Number(current.adiamentos) || 0;
  }
  // Mudou de projeto sem escolher outra batalha: sai da batalha antiga.
  if (data.batalha_id && !mudou('batalha_id') && 'project_id' in data && data.project_id !== (current?.project_id ?? null)) {
    data.batalha_id = null;
  }
  // Batalha do projeto: valida, herda o projeto (e a visão dele) e nasce vital.
  if (mudou('batalha_id')) {
    const b = await alinhamentoPool.query(
      `SELECT i.id, i.project_id, p.vision_id FROM aln_project_items i JOIN aln_projects p ON p.id = i.project_id
        WHERE i.id = $1 AND i.owner_email = $2 AND i.tipo = 'batalha'`,
      [data.batalha_id, owner]
    );
    if (!b.rows[0]) throw httpError('Batalha não encontrada.', 404);
    data.project_id = b.rows[0].project_id;
    if ('vision_id' in data && !data.vision_id && b.rows[0].vision_id) data.vision_id = b.rows[0].vision_id;
    if (!current && args.vital === undefined) data.vital = true;
  }
  if (data.data_inicio && data.data_fim && data.data_fim < data.data_inicio) {
    throw httpError('A data fim não pode ser antes da data de início.');
  }

  // Feito? ⇔ status "feito" (quem mudou manda).
  const statusMudou = args.status !== undefined && data.status !== (current?.status ?? null);
  const feitaMudou = args.feitaEm !== undefined && data.feita_em !== (current?.feita_em ?? null);
  if (statusMudou) {
    if (data.status === 'feito' && !data.feita_em) data.feita_em = today;
    if (data.status !== 'feito' && data.feita_em && !feitaMudou) data.feita_em = null;
  } else if (feitaMudou) {
    if (data.feita_em) data.status = 'feito';
    else if (data.status === 'feito') data.status = 'a_fazer';
  }
  if (!current && !data.status) data.status = data.feita_em ? 'feito' : 'a_fazer';

  // Vital 3: no máximo 3 tarefas abertas marcadas.
  const aberta = !data.feita_em && data.status !== 'cancelado';
  if (data.top3 && aberta && !current?.top3) {
    const r = await alinhamentoPool.query(
      `SELECT COUNT(*)::int AS n FROM aln_tasks
        WHERE owner_email = $1 AND top3 AND feita_em IS NULL AND NOT diaria AND COALESCE(status, '') <> 'cancelado'
          AND id IS DISTINCT FROM $2`,
      [owner, current?.id || null]
    );
    if (r.rows[0].n >= 3) throw httpError('Vital 3 cheio: conclua ou desmarque uma das 3 tarefas vitais do momento.');
  }
}

// Concluiu uma tarefa recorrente: cria a próxima ocorrência (uma única vez).
async function gerarRecorrencia(owner, taskId) {
  const r = await alinhamentoPool.query(
    `SELECT *, data_prevista::text AS data_prevista, data_inicio::text AS data_inicio, data_fim::text AS data_fim,
            feita_em::text AS feita_em
       FROM aln_tasks WHERE id = $1 AND owner_email = $2`,
    [taskId, owner]
  );
  const t = r.rows[0];
  if (!t || t.diaria || !t.feita_em || t.proxima_id || !t.recorrencia || t.recorrencia === 'nenhuma') return null;
  const base = baseTarefa(t);
  const prox = proximaData(base, t.recorrencia, t.recorrencia_intervalo);
  if (!prox) return null;
  const delta = Math.round((Date.parse(prox) - Date.parse(base)) / 86400000);
  const mover = (d) => (d ? addDaysStr(d, delta) : null);
  const skip = new Set([
    'id', 'created_at', 'feita_em', 'minutos', 'status', 'top3', 'kpis', 'imagens', 'link_conteudo', 'proxima_id',
    'data_prevista', 'data_inicio', 'data_fim', 'status_conteudo',
  ]);
  const cols = Object.keys(t).filter((c) => !skip.has(c));
  const extra = {
    data_prevista: t.data_prevista ? mover(t.data_prevista) : !t.data_inicio && !t.data_fim ? prox : null,
    data_inicio: mover(t.data_inicio),
    data_fim: mover(t.data_fim),
    status: 'a_fazer',
    status_conteudo: t.tipo_conteudo ? 'ideia' : null,
  };
  const todas = [...cols, ...Object.keys(extra)];
  const valores = [...cols.map((c) => t[c]), ...Object.values(extra)];
  const ins = await alinhamentoPool.query(
    `INSERT INTO aln_tasks (${todas.join(', ')}) VALUES (${todas.map((_, i) => `$${i + 1}`).join(', ')}) RETURNING id`,
    valores
  );
  await alinhamentoPool.query('UPDATE aln_tasks SET proxima_id = $1 WHERE id = $2', [ins.rows[0].id, t.id]);
  return ins.rows[0].id;
}

// Quanto XP a tarefa rende ao ser vencida hoje (mostrado na tela Hoje).
function xpPrevisto(row, dias, today) {
  let xp = xpExecucao(vitalEfetiva(row), !!row.vision_id);
  if (row.diaria && row.vital) {
    // Sequência que termina no último dia programado antes de hoje + o dia de hoje.
    const seguidos = sequenciaAte(new Set(dias), addDaysStr(today, -1), row);
    xp += xpSequencia(seguidos + 1);
  }
  return xp;
}

export function porChave(rows, key) {
  const map = new Map();
  for (const r of rows) {
    if (!map.has(r[key])) map.set(r[key], []);
    map.get(r[key]).push(r);
  }
  return map;
}

// ── Metas: hierarquia de ciclos e progresso ───────────────────────────────────
// Progresso: atingida = 100 · com alvo = (atual + soma dos ciclos menores) / alvo ·
// sem alvo com ciclos menores = média deles · sem nada = progresso manual.
export function calcularMetas(rows) {
  const byId = new Map(rows.map((r) => [r.id, r]));
  const filhos = porChave(rows.filter((r) => r.parent_id), 'parent_id');
  const memo = new Map();
  const visitar = (id, pilha) => {
    if (memo.has(id)) return memo.get(id);
    const g = byId.get(id);
    if (!g || pilha.has(id)) return { valorTotal: 0, progresso: 0 };
    pilha.add(id);
    const fs = (filhos.get(id) || []).map((f) => visitar(f.id, pilha));
    pilha.delete(id);
    const somaFilhos = fs.reduce((a, f) => a + f.valorTotal, 0);
    const valorTotal = (Number(g.atual) || 0) + somaFilhos;
    const mediaFilhos = fs.length ? Math.round(fs.reduce((a, f) => a + f.progresso, 0) / fs.length) : null;
    let progresso;
    if (g.atingida_em) progresso = 100;
    else if (Number(g.alvo) > 0) progresso = Math.min(100, Math.round((valorTotal / Number(g.alvo)) * 100));
    else if (fs.length) progresso = mediaFilhos;
    else progresso = g.progresso || 0;
    const r = { valorTotal, somaFilhos, mediaFilhos, progresso, ciclosMenores: fs.length };
    memo.set(id, r);
    return r;
  };
  for (const r of rows) visitar(r.id, new Set());
  return memo;
}

// Grava o progresso calculado (para sonhos, pilares, XP e coerência usarem o mesmo número).
export async function recalcularMetas(owner) {
  const res = await alinhamentoPool.query(
    `SELECT id, parent_id, progresso, alvo::float8 AS alvo, atual::float8 AS atual, atingida_em::text AS atingida_em
       FROM aln_goals WHERE owner_email = $1`,
    [owner]
  );
  const calc = calcularMetas(res.rows);
  const mudou = res.rows.filter((r) => calc.get(r.id).progresso !== r.progresso);
  if (!mudou.length) return;
  await alinhamentoPool.query(
    `UPDATE aln_goals g SET progresso = v.p
       FROM (SELECT unnest($1::uuid[]) AS id, unnest($2::int[]) AS p) v
      WHERE g.id = v.id`,
    [mudou.map((r) => r.id), mudou.map((r) => calc.get(r.id).progresso)]
  );
}

// Disciplina do foco: no máximo 3 metas crucialmente importantes ativas ao mesmo tempo.
const MAX_FOCO = 3;
async function assertFocoDisponivel(owner, selfId = null) {
  const res = await alinhamentoPool.query(
    `SELECT COUNT(*)::int AS n FROM aln_goals
      WHERE owner_email = $1 AND foco AND atingida_em IS NULL AND progresso < 100 AND id IS DISTINCT FROM $2`,
    [owner, selfId]
  );
  if (res.rows[0].n >= MAX_FOCO) {
    throw httpError(`Você já tem ${MAX_FOCO} metas em foco. Tire uma do foco antes — foco demais é foco nenhum.`);
  }
}

// Registra um avanço da meta (para medir o ritmo real).
async function logAvanco(owner, goalId, delta) {
  await alinhamentoPool.query(
    'INSERT INTO aln_goal_progress (goal_id, owner_email, dia, delta) VALUES ($1, $2, $3, $4)',
    [goalId, owner, todayStr(), delta]
  );
}

// O ciclo maior precisa ser meta do dono e não pode ser a própria meta nem uma descendente.
async function assertParentMeta(owner, parentId, selfId = null) {
  if (!parentId) return null;
  const res = await alinhamentoPool.query('SELECT id, parent_id FROM aln_goals WHERE owner_email = $1', [owner]);
  const pais = new Map(res.rows.map((r) => [r.id, r.parent_id]));
  if (!pais.has(parentId)) throw httpError('Meta do ciclo maior não encontrada.', 404);
  for (let p = parentId, i = 0; p && i < 50; p = pais.get(p), i++) {
    if (p === selfId) throw httpError('Uma meta não pode estar dentro dela mesma.');
  }
  const pai = await alinhamentoPool.query(
    'SELECT id, identity_id, vision_id, pillar_id FROM aln_goals WHERE id = $1',
    [parentId]
  );
  return pai.rows[0];
}

// Meta para o app: progresso calculado, ciclos, prazo, meta diária e conexões.
function metaOut(req, row, calc, byId, today, nomes) {
  const c = calc.get(row.id) || { valorTotal: 0, somaFilhos: 0, mediaFilhos: null, progresso: row.progresso, ciclosMenores: 0 };
  const pai = row.parent_id ? byId.get(row.parent_id) : null;
  const atingida = !!row.atingida_em || c.progresso >= 100;
  const diasRestantes = row.data_alvo ? Math.round((Date.parse(row.data_alvo) - Date.parse(today)) / 86400000) : null;
  const alvo = Number(row.alvo) || null;
  const falta = alvo ? Math.max(0, alvo - c.valorTotal) : null;
  const metaDiaria =
    alvo && !atingida && diasRestantes != null && diasRestantes >= 0
      ? Math.round((falta / Math.max(1, diasRestantes)) * 100) / 100
      : null;

  let deadline = 'Sem prazo';
  if (atingida) deadline = row.atingida_em ? `Atingida em ${row.atingida_em.split('-').reverse().join('/')}` : 'Atingida';
  else if (diasRestantes != null) {
    if (diasRestantes < 0) deadline = `Atrasada há ${-diasRestantes} dia(s)`;
    else if (diasRestantes === 0) deadline = 'Vence hoje';
    else if (diasRestantes === 1) deadline = 'Vence amanhã';
    else deadline = `Faltam ${diasRestantes} dias`;
  }

  let status = '🚀 Em andamento';
  if (atingida) status = '🏆 Atingida';
  else if (diasRestantes != null && diasRestantes < 0) status = '⚠️ Atrasada';
  else if (c.progresso === 0) status = '🌱 Não iniciada';
  else if (c.progresso >= 75) status = '🔥 Reta final';

  const ano = Number((row.data_alvo || row.atingida_em || today).slice(0, 4));

  // ── Processos vitais: hábitos e habilidades ligados à meta ──
  const proc = nomes.processos.get(row.id) || [];
  const comPct = proc.filter((p) => p.pct != null);
  const aderenciaProcessos = comPct.length ? Math.round(comPct.reduce((a, p) => a + p.pct, 0) / comPct.length) : null;
  let statusProcessos = '⚪ Sem processos';
  if (aderenciaProcessos != null) {
    if (aderenciaProcessos >= 80) statusProcessos = '🟢 Processos em dia';
    else if (aderenciaProcessos >= 50) statusProcessos = '🟡 Processos irregulares';
    else statusProcessos = '🔴 Processos abandonados';
  } else if (proc.length) statusProcessos = '📚 Só habilidades (sem hábitos)';

  // ── Ritmo real x necessário e previsão de conclusão (metas com alvo) ──
  let ritmoDiario = null;
  let dataPrevista = null;
  let atrasoPrevistoDias = null;
  let statusRitmo = null;
  if (alvo && !atingida) {
    const ids = [row.id, ...nomes.descendentes(row.id)];
    const desde = addDaysStr(today, -13);
    const logs = ids.flatMap((id) => nomes.logs.get(id) || []);
    const recentes = logs.filter((l) => l.dia >= desde);
    if (recentes.length) {
      ritmoDiario = recentes.reduce((a, l) => a + Number(l.delta), 0) / 14;
    } else if (c.valorTotal > 0) {
      // Sem histórico recente: média desde a criação da meta.
      const inicio = (row.created_at instanceof Date ? row.created_at.toISOString() : String(row.created_at)).slice(0, 10);
      ritmoDiario = c.valorTotal / Math.max(1, Math.round((Date.parse(today) - Date.parse(inicio)) / 86400000) + 1);
    } else ritmoDiario = 0;
    ritmoDiario = Math.max(0, Math.round(ritmoDiario * 100) / 100);
    if (ritmoDiario > 0 && falta > 0) {
      dataPrevista = addDaysStr(today, Math.ceil(falta / ritmoDiario));
      if (row.data_alvo) atrasoPrevistoDias = Math.round((Date.parse(dataPrevista) - Date.parse(row.data_alvo)) / 86400000);
    }
    if (ritmoDiario === 0) statusRitmo = '🔴 Parado';
    else if (atrasoPrevistoDias != null && atrasoPrevistoDias > 0) statusRitmo = '🐢 Fora do ritmo';
    else statusRitmo = '🟢 No ritmo';
  }

  // Diagnóstico: o resultado está atrasando por causa de qual processo?
  let diagnostico = null;
  if (!atingida && (statusRitmo === '🐢 Fora do ritmo' || statusRitmo === '🔴 Parado' || status === '⚠️ Atrasada')) {
    if (!proc.length) diagnostico = 'Nenhum processo conectado: defina o hábito ou a batalha que move esta meta.';
    else if (aderenciaProcessos != null && aderenciaProcessos < 80) {
      const pior = [...comPct].sort((a, b) => a.pct - b.pct)[0];
      diagnostico = `Atrasando porque os processos estão em ${aderenciaProcessos}% — o mais fraco é "${pior.titulo}" (${pior.pct}%).`;
    } else diagnostico = 'Processos em dia, mas insuficientes: aumente a dose ou adicione um novo processo.';
  }
  const proximo = (nomes.proximosPassos.get(row.id) || [])[0] || null;

  return {
    ...registroOut(req, row),
    calc: {
      processos: proc,
      aderenciaProcessos,
      statusProcessos,
      ritmoDiario,
      dataPrevista,
      atrasoPrevistoDias,
      statusRitmo,
      diagnostico,
      proximoPasso: proximo,
      conquistaRegistrada: nomes.conquistas.has(row.id),
      progresso: c.progresso,
      valorTotal: c.valorTotal,
      somaCiclosMenores: c.somaFilhos,
      mediaCiclosMenores: c.mediaFilhos,
      ciclosMenores: c.ciclosMenores,
      progressoCicloMaior: pai ? (calc.get(pai.id)?.progresso ?? null) : null,
      cicloMaiorTitulo: pai?.titulo || null,
      atingida,
      diasRestantes,
      falta,
      metaDiaria,
      deadline,
      status,
      ano,
      planos: nomes.planos.get(row.id)?.total || 0,
      planosFeitos: nomes.planos.get(row.id)?.feitos || 0,
      pilarTitulo: nomes.pilares.get(row.pillar_id)?.titulo || null,
      pilarIcone: nomes.pilares.get(row.pillar_id)?.icone || null,
      identidadeTitulo: nomes.ids.get(row.identity_id)?.titulo || null,
      identidadeIcone: nomes.ids.get(row.identity_id)?.icone || null,
      sonhoTitulo: nomes.visoes.get(row.vision_id)?.titulo || null,
      sonhoIcone: nomes.visoes.get(row.vision_id)?.icone || null,
    },
  };
}

// Tudo que as telas de metas precisam: metas do dono com cálculo + nomes das conexões.
export async function painelMetas(req, owner, today) {
  const [registros, logRes, pilRes, idRes, visRes] = await Promise.all([
    loadRegistros(owner),
    alinhamentoPool.query(
      'SELECT goal_id, dia::text AS dia, delta::float8 AS delta FROM aln_goal_progress WHERE owner_email = $1',
      [owner]
    ),
    alinhamentoPool.query('SELECT id, titulo, icone FROM aln_pillars WHERE owner_email = $1 ORDER BY ordem', [owner]),
    alinhamentoPool.query('SELECT id, titulo, icone FROM aln_identities WHERE owner_email = $1 ORDER BY created_at', [
      owner,
    ]),
    alinhamentoPool.query(
      `SELECT id, titulo, icone, tipo FROM aln_visions WHERE owner_email = $1 ORDER BY created_at`,
      [owner]
    ),
  ]);
  const metas = registros.meta;
  const calc = calcularMetas(metas);
  const byId = new Map(metas.map((m) => [m.id, m]));
  const planos = new Map();
  for (const t of registros.tarefa.filter((t) => t.goal_id && !t.diaria)) {
    const p = planos.get(t.goal_id) || { total: 0, feitos: 0 };
    p.total += 1;
    if (t.feita_em) p.feitos += 1;
    planos.set(t.goal_id, p);
  }
  // Processos vitais por meta: hábitos (aderência da semana) e habilidades (consumo de materiais).
  const ck = porChave(registros.checkin, 'task_id');
  const processos = new Map();
  const add = (goalId, p) => processos.set(goalId, [...(processos.get(goalId) || []), p]);
  for (const t of registros.tarefa.filter((t) => t.goal_id && t.diaria && t.ativo !== false)) {
    const s = statsHabito(t, ck.get(t.id) || [], today);
    add(t.goal_id, { id: t.id, tipo: 'habito', titulo: t.titulo, vital: t.vital, pct: s.qualidadePct, programadoHoje: s.programadoHoje, feitoHoje: (ck.get(t.id) || []).some((x) => x.dia === today) });
  }
  for (const h of registros.habilidade.filter((h) => h.goal_id && h.status !== 'pausada')) {
    add(h.goal_id, { id: h.id, tipo: 'habilidade', titulo: h.nome, vital: false, pct: null, consumo: statsHabilidade(h).progressoConsumo });
  }
  // Próximo passo: primeiro plano de ação pendente (tarefa única) da meta.
  const proximosPassos = porChave(
    registros.tarefa.filter((t) => t.goal_id && !t.diaria && !t.feita_em).map((t) => ({ goal_id: t.goal_id, titulo: t.titulo })),
    'goal_id'
  );
  const filhosDe = porChave(metas.filter((m) => m.parent_id), 'parent_id');
  const descendentes = (id, vistos = new Set()) => {
    const out = [];
    for (const f of filhosDe.get(id) || []) {
      if (vistos.has(f.id)) continue;
      vistos.add(f.id);
      out.push(f.id, ...descendentes(f.id, vistos));
    }
    return out;
  };
  const nomes = {
    planos,
    processos,
    proximosPassos: new Map([...proximosPassos.entries()].map(([k, v]) => [k, v.map((x) => x.titulo)])),
    descendentes,
    logs: porChave(logRes.rows, 'goal_id'),
    conquistas: new Set(registros.conquista.filter((c) => c.goal_id).map((c) => c.goal_id)),
    pilares: new Map(pilRes.rows.map((r) => [r.id, r])),
    ids: new Map(idRes.rows.map((r) => [r.id, r])),
    visoes: new Map(visRes.rows.map((r) => [r.id, r])),
  };
  return {
    metas: metas.map((m) => metaOut(req, m, calc, byId, today, nomes)),
    registros,
    opcoes: {
      pilares: pilRes.rows.map(toConvex),
      identidades: idRes.rows.map(toConvex),
      sonhos: visRes.rows.filter((v) => v.tipo === 'grande_sonho').map(toConvex),
    },
  };
}

// ── Habilidades Valiosas ──────────────────────────────────────────────────────
const TIPOS_SKILL_ITEM = ['livro', 'curso', 'pesquisa', 'midia', 'expert', 'inspiracao', 'topico'];
const STATUS_SKILL_ITEM = ['quero', 'consumindo', 'concluido'];

function normalizeSkillItem(args, current = null) {
  const pick = (k, col = k) => (args[k] !== undefined ? args[k] : current?.[col]);
  const tipo = current?.tipo || args.tipo;
  if (!TIPOS_SKILL_ITEM.includes(tipo)) throw httpError('Tipo de item inválido.');
  const titulo = String(pick('titulo') || '').trim();
  if (!titulo) throw httpError('Dê um nome ao item.');
  const texto = (k) => String(pick(k) ?? '').trim() || null;
  const link = texto('link');
  if (link && !/^https?:\/\/\S+$/i.test(link)) throw httpError('Link inválido (use http:// ou https://).');
  let status = pick('status') || 'quero';
  if (!STATUS_SKILL_ITEM.includes(status)) throw httpError('Status inválido.');
  let progresso = Math.min(100, Math.max(0, Math.round(Number(pick('progresso')) || 0)));
  // Voltou de concluído para quero/consumindo sem informar %: recomeça do zero.
  if (args.status !== undefined && args.status !== 'concluido' && args.progresso === undefined && progresso === 100) {
    progresso = 0;
  }
  if (status === 'concluido') progresso = 100;
  else if (progresso === 100) status = 'concluido';
  else if (progresso > 0 && status === 'quero') status = 'consumindo';
  return {
    tipo,
    titulo: titulo.slice(0, 255),
    autor: texto('autor'),
    link,
    status,
    progresso,
    horas: Math.max(0, Number(pick('horas')) || 0),
    notas: texto('notas'),
    aplicacao: texto('aplicacao'),
  };
}

async function painelHabilidades(req, owner) {
  const [registros, pilRes, idRes, visRes] = await Promise.all([
    loadRegistros(owner),
    alinhamentoPool.query('SELECT id, titulo, icone FROM aln_pillars WHERE owner_email = $1 ORDER BY ordem', [owner]),
    alinhamentoPool.query('SELECT id, titulo, icone FROM aln_identities WHERE owner_email = $1 ORDER BY created_at', [
      owner,
    ]),
    alinhamentoPool.query('SELECT id, titulo, icone, tipo FROM aln_visions WHERE owner_email = $1 ORDER BY created_at', [
      owner,
    ]),
  ]);
  const pilares = new Map(pilRes.rows.map((r) => [r.id, r]));
  const ids = new Map(idRes.rows.map((r) => [r.id, r]));
  const visoes = new Map(visRes.rows.map((r) => [r.id, r]));
  const habilidades = registros.habilidade.map((h) => {
    const { mat, ...row } = h;
    return {
      ...registroOut(req, row),
      stats: statsHabilidade(h),
      pilarTitulo: pilares.get(h.pillar_id)?.titulo || null,
      pilarIcone: pilares.get(h.pillar_id)?.icone || null,
      identidadeTitulo: ids.get(h.identity_id)?.titulo || null,
      identidadeIcone: ids.get(h.identity_id)?.icone || null,
      visaoTitulo: visoes.get(h.vision_id)?.titulo || null,
      visaoIcone: visoes.get(h.vision_id)?.icone || null,
    };
  });
  return {
    habilidades,
    opcoes: {
      pilares: pilRes.rows.map(toConvex),
      identidades: idRes.rows.map(toConvex),
      sonhos: visRes.rows.filter((v) => v.tipo === 'grande_sonho').map(toConvex),
    },
  };
}

// ── Estatísticas do ID (itens 8–32 da especificação) ──────────────────────────
export function computeStats({ meta = [], conquista = [], habilidade = [], tarefa = [], checkin = [] }, today) {
  const atingida = (g) => !!g.atingida_em || g.progresso >= 100;
  const metasAtingidas = meta.filter(atingida).length;
  const mediaProgressoMetas = meta.length
    ? Math.round(meta.reduce((acc, g) => acc + (atingida(g) ? 100 : g.progresso), 0) / meta.length)
    : null;

  const totalConquistas = conquista.filter((c) => c.tipo !== 'marco').length;
  const totalMarcos = conquista.filter((c) => c.tipo === 'marco').length;

  // Diárias não "atrasam": cada dia é uma nova batalha (contam via check-ins).
  const unicas = tarefa.filter((t) => !t.diaria);
  const pendentes = unicas.filter((t) => !t.feita_em);
  const atrasadas = pendentes.filter((t) => t.data_prevista && t.data_prevista < today);
  const feitas = execucoes(tarefa, checkin);
  const tempoGastoMin =
    unicas.reduce((acc, t) => acc + (t.minutos || 0), 0) + checkin.reduce((acc, c) => acc + (c.minutos || 0), 0);
  const tempoGastoHoras = Math.round((tempoGastoMin / 60) * 10) / 10;
  const ultima = [...feitas].sort((a, b) => (a.dia < b.dia ? 1 : -1))[0];

  const habilidadesAtivas = habilidade.filter((h) => h.status === 'ativa').length;
  const dominadas = habilidade.filter((h) => h.status === 'dominada').length;

  const xpTarefas = feitas.filter((e) => !e.vital).length * XP.tarefa;
  const xpTarefasVitais = feitas.filter((e) => e.vital).length * XP.tarefaVital;
  const xpTempo = Math.floor((tempoGastoMin / 60) * XP.hora);
  const xpMetas = metasAtingidas * XP.meta;
  const xpConquistas = conquista
    .filter((c) => c.tipo !== 'marco')
    .reduce((acc, c) => acc + xpDaConquista(c), 0);
  const xpMarcos = conquista.filter((c) => c.tipo === 'marco').reduce((acc, c) => acc + xpDaConquista(c), 0);
  // XP de conhecimento: horas, domínio e materiais concluídos (ver xpHabilidade).
  const xpConhecimento = habilidade.reduce((acc, h) => acc + xpHabilidade(h), 0);
  const xpSequencias = xpSequenciaTotal(checkin);
  // Bônus de alinhamento: o que foi vencido/atingido servindo a uma visão vale +50%.
  const xpAlinhamento =
    feitas.filter((e) => e.visao).reduce((acc, e) => acc + xpExecucao(e.vital, true) - xpExecucao(e.vital, false), 0) +
    meta.filter((g) => atingida(g) && g.vision_id).length * Math.round(XP.meta * XP.bonusAlinhamento);
  const xpSurpresa = feitas.filter((e) => e.surpresa).reduce((acc, e) => acc + xpExecucao(e.vital, e.visao), 0);
  const xpTotal =
    xpTarefas + xpTarefasVitais + xpTempo + xpMetas + xpConquistas + xpMarcos + xpConhecimento + xpSequencias + xpAlinhamento +
    xpSurpresa;
  const nivel = nivelDoXp(xpTotal);

  let statusMetas = '⚪ Sem metas';
  if (meta.length && metasAtingidas === meta.length) statusMetas = '🏆 Todas atingidas';
  else if (meta.length) statusMetas = `🔥 Em progresso (${metasAtingidas}/${meta.length})`;

  const statusConquistas = totalConquistas + totalMarcos
    ? `🏅 ${totalConquistas} conquista(s) · ${totalMarcos} marco(s)`
    : '⚪ Nenhuma ainda';

  let statusConhecimento = '⚪ Sem habilidades';
  if (habilidadesAtivas) statusConhecimento = `📚 Aprendendo (${habilidadesAtivas} ativa(s))`;
  else if (dominadas) statusConhecimento = `🎓 ${dominadas} dominada(s)`;
  else if (habilidade.length) statusConhecimento = '⏸️ Em pausa';

  let statusTarefas = '⚪ Sem tarefas';
  if (atrasadas.length) statusTarefas = `⚠️ ${atrasadas.length} atrasada(s)`;
  else if (pendentes.length) statusTarefas = `⏳ ${pendentes.length} pendente(s)`;
  else if (feitas.length) statusTarefas = '✅ Em dia';

  return {
    totalMetas: meta.length,
    metasAtingidas,
    mediaProgressoMetas,
    totalConquistas,
    totalMarcos,
    tempoGastoMin,
    tempoGastoHoras,
    totalTarefas: tarefa.length,
    tarefasFeitas: feitas.length,
    tarefasAtrasadas: atrasadas.length,
    totalHabilidades: habilidade.length,
    habilidadesAtivas,
    ultimaTarefaVencida: ultima ? { titulo: ultima.titulo, feitaEm: ultima.dia } : null,
    statusMetas,
    statusConquistas,
    statusConhecimento,
    statusTarefas,
    xpConhecimento,
    xpTarefas,
    xpTarefasVitais,
    xpTempo,
    xpMetas,
    xpConquistas,
    xpMarcos,
    xpSequencia: xpSequencias,
    xpAlinhamento,
    xpSurpresa,
    xpTotal,
    ...nivel,
    statusAvatar: statusAvatar(nivel.nivel),
  };
}

// ── Índice de Coerência (0–100) ───────────────────────────────────────────────
// Mede se a execução do ID está ligada à direção (visões) e acontecendo de fato.
const META_SEMANAL_VITAIS = 5; // batalhas vitais vencidas por semana para ritmo pleno

export function addDaysStr(str, days) {
  const [y, m, d] = str.split('-').map(Number);
  return new Date(Date.UTC(y, m - 1, d + days)).toISOString().slice(0, 10);
}

// Semana revisada por padrão: segunda/terça revisam a semana anterior; demais dias, a atual.
export function semanaPadrao(today) {
  const [y, m, d] = today.split('-').map(Number);
  const dow = (new Date(Date.UTC(y, m - 1, d)).getUTCDay() + 6) % 7; // segunda = 0
  const segunda = addDaysStr(today, -dow);
  return dow <= 1 ? addDaysStr(segunda, -7) : segunda;
}

// Janela em que a tela Hoje lembra da revisão: sexta a terça.
function janelaRevisao(today) {
  const [y, m, d] = today.split('-').map(Number);
  const dow = new Date(Date.UTC(y, m - 1, d)).getUTCDay(); // domingo = 0
  return dow === 5 || dow === 6 || dow === 0 || dow === 1 || dow === 2;
}

function isoDate(v) {
  if (!v) return null;
  return v instanceof Date ? v.toISOString().slice(0, 10) : String(v).slice(0, 10);
}

// Números da semana [inicio, fim] de um ID.
export function resumoSemana({ meta = [], conquista = [], tarefa = [], checkin = [] }, inicio, fim) {
  const dentro = (dia) => !!dia && dia >= inicio && dia <= fim;
  const ex = execucoes(tarefa, checkin).filter((e) => dentro(e.dia));
  const vitais = ex.filter((e) => e.vital);
  return {
    vitaisVencidas: vitais.length,
    tarefasVencidas: ex.length - vitais.length,
    diasComBatalha: new Set(vitais.map((e) => e.dia)).size,
    minutos: ex.reduce((acc, e) => acc + (e.minutos || 0), 0),
    metasAtingidas: meta.filter((g) => dentro(g.atingida_em)).length,
    conquistas: conquista.filter((c) => c.tipo !== 'marco' && dentro(c.data)).length,
    marcos: conquista.filter((c) => c.tipo === 'marco' && dentro(c.data)).length,
  };
}

const REVIEW_COLS = `id, identity_id, semana::text AS semana, vitoria, desalinhamento, foco, nota, foco_task_id,
  ajuste, pillar_foco_id, ansiedade, estresse, procrastinacao,
  snapshot, created_at, updated_at`;

function nivelCoerencia(indice) {
  if (indice >= 80) return '🟢 Alinhado';
  if (indice >= 50) return '🟡 Em ajuste';
  return '🔴 Desalinhado';
}

// visoes: visões conectadas ao ID ({ id, titulo, tipo, ativa, data_conquista })
// secoes: contagem de itens da página do ID por seção ({ traco: 2, principio: 1, ... })
// extras: { criadoEm: 'YYYY-MM-DD', ultimaRevisao: 'YYYY-MM-DD' | null }
function computeCoerencia({ meta = [], tarefa = [], checkin = [] }, visoes = [], secoes = {}, today, extras = {}) {
  const alertas = [];
  const alerta = (severidade, mensagem) => alertas.push({ severidade, mensagem });

  // 1. Direção — o ID sabe para onde vai.
  const ativas = visoes.filter((v) => v.ativa !== false && !v.data_conquista);
  const direcao = ativas.length ? 20 : 0;
  if (!visoes.length) alerta('alta', 'Nenhuma visão conectada: esta identidade ainda não tem direção.');
  else if (!ativas.length) alerta('media', 'Todas as visões conectadas estão conquistadas ou pausadas — defina a próxima.');

  // 2. Visões com execução — cada visão ativa tem resultado (meta) e processo (batalha vital).
  let comExecucao = 0;
  for (const v of ativas) {
    const temMeta = meta.some((g) => g.vision_id === v.id);
    const temVital = tarefa.some((t) => t.vision_id === v.id && t.vital);
    if (temMeta && temVital) comExecucao += 1;
    else if (!temMeta && !temVital) alerta('alta', `"${v.titulo}" não tem metas nem batalhas vitais.`);
    else if (!temMeta) alerta('media', `"${v.titulo}" não tem nenhuma meta (resultado) definida.`);
    else alerta('media', `"${v.titulo}" não tem nenhuma batalha vital (processo).`);
  }
  const execucao = ativas.length ? Math.round((comExecucao / ativas.length) * 25) : 0;

  // 3. Ritmo — batalhas vitais vencidas nos últimos 7 dias.
  const desde = addDaysStr(today, -6);
  const vitaisSemana = execucoes(tarefa, checkin).filter((e) => e.vital && e.dia >= desde && e.dia <= today).length;
  const ritmo = Math.round((Math.min(vitaisSemana, META_SEMANAL_VITAIS) / META_SEMANAL_VITAIS) * 30);
  if (!vitaisSemana) alerta('alta', 'Nenhuma batalha vital vencida nos últimos 7 dias.');

  // 4. Em dia — pendências sem atraso.
  const pendentes = tarefa.filter((t) => !t.diaria && !t.feita_em);
  const atrasadas = pendentes.filter((t) => t.data_prevista && t.data_prevista < today);
  let emDia = 0;
  if (pendentes.length) emDia = Math.round((1 - atrasadas.length / pendentes.length) * 15);
  else if (tarefa.length) emDia = 15;
  if (atrasadas.length) alerta('media', `${atrasadas.length} tarefa(s) atrasada(s).`);

  // 5. Identidade definida — caráter e princípios escritos.
  const temTracos = (secoes.traco || 0) > 0;
  const temPrincipios = (secoes.motivacao || 0) + (secoes.filosofia_vida || 0) + (secoes.principio || 0) > 0;
  const identidade = (temTracos ? 5 : 0) + (temPrincipios ? 5 : 0);
  if (!temTracos) alerta('baixa', 'Defina os traços de caráter desta identidade.');
  if (!temPrincipios) alerta('baixa', 'Escreva ao menos um princípio guia (motivação, filosofia ou princípio).');

  // Metas soltas: não servem a nenhuma visão.
  const soltas = meta.filter((g) => !g.vision_id && !g.atingida_em && g.progresso < 100).length;
  if (soltas && ativas.length) alerta('baixa', `${soltas} meta(s) não servem a nenhuma visão.`);

  // Revisão semanal: recalibrar a cada 1–2 semanas (só para IDs com mais de 7 dias).
  const limiteRevisao = addDaysStr(semanaPadrao(today), -7);
  if (extras.criadoEm && extras.criadoEm <= addDaysStr(today, -7) && !(extras.ultimaRevisao >= limiteRevisao)) {
    alerta('baixa', 'Sem revisão semanal há mais de 2 semanas — reserve 10 minutos para recalibrar.');
  }

  const indice = direcao + execucao + ritmo + emDia + identidade;
  const ordem = { alta: 0, media: 1, baixa: 2 };
  alertas.sort((a, b) => ordem[a.severidade] - ordem[b.severidade]);

  return {
    indice,
    nivel: nivelCoerencia(indice),
    componentes: [
      {
        chave: 'direcao', label: 'Direção', pontos: direcao, max: 20,
        detalhe: `${ativas.length} visão(ões) ativa(s) conectada(s)`,
      },
      {
        chave: 'execucao', label: 'Visões com execução', pontos: execucao, max: 25,
        detalhe: `${comExecucao}/${ativas.length} com meta e batalha vital`,
      },
      {
        chave: 'ritmo', label: 'Ritmo semanal', pontos: ritmo, max: 30,
        detalhe: `${vitaisSemana}/${META_SEMANAL_VITAIS} batalhas vitais em 7 dias`,
      },
      {
        chave: 'em_dia', label: 'Em dia', pontos: emDia, max: 15,
        detalhe: pendentes.length ? `${atrasadas.length}/${pendentes.length} pendentes atrasadas` : 'Sem pendências',
      },
      {
        chave: 'identidade', label: 'Identidade definida', pontos: identidade, max: 10,
        detalhe: [temTracos ? 'traços ✓' : 'sem traços', temPrincipios ? 'princípios ✓' : 'sem princípios'].join(' · '),
      },
    ],
    alertas,
  };
}

function groupBy(rows) {
  const map = new Map();
  for (const r of rows) {
    if (!map.has(r.identity_id)) map.set(r.identity_id, []);
    map.get(r.identity_id).push(r);
  }
  return map;
}

function identityOut(req, row) {
  return { ...toConvex(row), capaUrl: fileUrl(req, row.capa_storage_id) };
}

function normalizeIdentity(args, current = null) {
  const pick = (key, fallback) => (args[key] !== undefined ? args[key] : fallback);
  const titulo = String(pick('titulo', current?.titulo) || '').trim();
  if (!titulo) throw httpError('Dê um nome ao seu ID Pessoal.');
  return {
    titulo,
    descricao: String(pick('descricao', current?.descricao) || '').trim() || null,
    icone: String(pick('icone', current?.icone) || '').trim().slice(0, 16) || null,
    capaStorageId: pick('capaStorageId', current?.capa_storage_id) || null,
  };
}

// ── Queries ──────────────────────────────────────────────────────────────────

// Todos os IDs do dono com stats e coerência (+ dados brutos para a tela Hoje).
export async function painelIdentidades(req, owner, today) {
  const [idsRes, revRes, registros, visRes, secRes] = await Promise.all([
    alinhamentoPool.query(
      `SELECT ${IDENTITY_COLS} FROM aln_identities WHERE owner_email = $1 ORDER BY created_at ASC`,
      [owner]
    ),
    alinhamentoPool.query(
      `SELECT identity_id, MAX(semana)::text AS ultima FROM aln_reviews WHERE owner_email = $1 GROUP BY identity_id`,
      [owner]
    ),
    loadRegistros(owner),
    alinhamentoPool.query(
      `SELECT id, identity_id, titulo, tipo, ativa, data_conquista::text AS data_conquista
         FROM aln_visions WHERE owner_email = $1`,
      [owner]
    ),
    alinhamentoPool.query(
      `SELECT identity_id, secao, COUNT(*)::int AS n FROM aln_identity_items
        WHERE owner_email = $1 GROUP BY identity_id, secao`,
      [owner]
    ),
  ]);
  const grupos = Object.fromEntries(Object.entries(registros).map(([k, rows]) => [k, groupBy(rows)]));
  const visoes = groupBy(visRes.rows.filter((v) => v.identity_id));
  const ultimaRevisao = new Map(revRes.rows.map((r) => [r.identity_id, r.ultima]));
  const secoes = new Map();
  for (const r of secRes.rows) {
    if (!secoes.has(r.identity_id)) secoes.set(r.identity_id, {});
    secoes.get(r.identity_id)[r.secao] = r.n;
  }

  // Visões ativas que não servem a nenhum ID: direção sem identidade.
  const visoesSemId = visRes.rows
    .filter((v) => !v.identity_id && v.ativa !== false && !v.data_conquista)
    .map((v) => ({ _id: v.id, titulo: v.titulo, tipo: v.tipo }));

  const identidades = idsRes.rows.map((row) => {
    const vs = visoes.get(row.id) || [];
    const regs = {
      meta: grupos.meta.get(row.id),
      conquista: grupos.conquista.get(row.id),
      habilidade: grupos.habilidade.get(row.id),
      tarefa: grupos.tarefa.get(row.id),
      checkin: grupos.checkin.get(row.id),
    };
    return {
      coerencia: computeCoerencia(regs, vs, secoes.get(row.id), today, {
        criadoEm: isoDate(row.created_at),
        ultimaRevisao: ultimaRevisao.get(row.id) || null,
      }),
      revisaoPendente: (ultimaRevisao.get(row.id) || '') < semanaPadrao(today),
      ...identityOut(req, row),
      totalVisoes: vs.filter((v) => v.tipo !== 'grande_sonho').length,
      totalGrandesSonhos: vs.filter((v) => v.tipo === 'grande_sonho').length,
      stats: computeStats(regs, today),
    };
  });
  return { identidades, visoesSemId, registros, visoes: visRes.rows };
}

export const alinhamentoIdentidadeQueries = {
  'alinhamento:listIdentidades': async (req, args) => {
    const owner = await requireOwner(req);
    const { identidades, visoesSemId } = await painelIdentidades(req, owner, todayStr());
    return { identidades, visoesSemId };
  },

  // Habilidades Valiosas: todas com consumo de materiais, XP de conhecimento e conexões.
  'alinhamento:listHabilidades': async (req, args) => {
    const owner = await requireOwner(req);
    const { habilidades, opcoes } = await painelHabilidades(req, owner);
    const soma = (f) => habilidades.reduce((a, h) => a + f(h.stats), 0);
    return {
      habilidades,
      opcoes,
      resumo: {
        total: habilidades.length,
        ativas: habilidades.filter((h) => h.status === 'ativa').length,
        dominadas: habilidades.filter((h) => h.status === 'dominada').length,
        xpConhecimento: soma((s) => s.xpConhecimento),
        totalLivros: soma((s) => s.totalLivros),
        livrosLidos: soma((s) => s.livrosLidos),
        totalCursos: soma((s) => s.totalCursos),
        cursosConcluidos: soma((s) => s.cursosConcluidos),
        totalMidia: soma((s) => s.totalMidia),
        midiaConsumida: soma((s) => s.midiaConsumida),
        totalPesquisas: soma((s) => s.totalPesquisas),
      },
    };
  },

  // Habilidade completa: indicadores + mentores, inspirações, materiais e tópicos.
  'alinhamento:getHabilidade': async (req, args) => {
    const owner = await requireOwner(req);
    const { habilidades } = await painelHabilidades(req, owner);
    const habilidade = habilidades.find((h) => h._id === args.id);
    if (!habilidade) throw httpError('Habilidade não encontrada.', 404);
    const itens = await alinhamentoPool.query(
      `SELECT id, skill_id, tipo, titulo, autor, link, status, progresso, horas::float8 AS horas, notas, aplicacao, created_at
         FROM aln_skill_items WHERE skill_id = $1 ORDER BY created_at ASC`,
      [args.id]
    );
    return { habilidade, itens: itens.rows.map(toConvex) };
  },

  // Conquistas da Jornada: linha do tempo com dias, XP, conexões e resumo.
  'alinhamento:listConquistas': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const [registros, idRes, visRes] = await Promise.all([
      loadRegistros(owner),
      alinhamentoPool.query('SELECT id, titulo, icone FROM aln_identities WHERE owner_email = $1 ORDER BY created_at', [
        owner,
      ]),
      alinhamentoPool.query('SELECT id, titulo, icone, tipo FROM aln_visions WHERE owner_email = $1 ORDER BY created_at', [
        owner,
      ]),
    ]);
    const ids = new Map(idRes.rows.map((r) => [r.id, r]));
    const visoes = new Map(visRes.rows.map((r) => [r.id, r]));
    const metas = new Map(registros.meta.map((m) => [m.id, m]));
    const dias = (a, b) => Math.round((Date.parse(b) - Date.parse(a)) / 86400000);

    const conquistas = [...registros.conquista]
      .sort((a, b) => (b.data || '').localeCompare(a.data || ''))
      .map((c) => ({
        ...registroOut(req, c),
        xp: xpDaConquista(c),
        diasJornada: c.inicio && c.data ? Math.max(0, dias(c.inicio, c.data)) : null,
        diasDesde: c.data ? Math.max(0, dias(c.data, today)) : null,
        identidadeTitulo: ids.get(c.identity_id)?.titulo || null,
        identidadeIcone: ids.get(c.identity_id)?.icone || null,
        visaoTitulo: visoes.get(c.vision_id)?.titulo || null,
        visaoIcone: visoes.get(c.vision_id)?.icone || null,
        visaoTipo: visoes.get(c.vision_id)?.tipo || null,
        metaTitulo: metas.get(c.goal_id)?.titulo || null,
      }));

    const contar = (f) => {
      const m = new Map();
      for (const c of conquistas) {
        const k = f(c);
        if (k) m.set(k, (m.get(k) || 0) + 1);
      }
      return [...m.entries()].map(([chave, total]) => ({ chave, total })).sort((a, b) => b.total - a.total);
    };
    const ano = today.slice(0, 4);
    const comJornada = conquistas.filter((c) => c.diasJornada != null);

    return {
      conquistas,
      resumo: {
        total: conquistas.length,
        conquistas: conquistas.filter((c) => c.tipo !== 'marco').length,
        marcos: conquistas.filter((c) => c.tipo === 'marco').length,
        noAno: conquistas.filter((c) => (c.data || '').startsWith(ano)).length,
        xpTotal: conquistas.reduce((a, c) => a + c.xp, 0),
        mediaDiasJornada: comJornada.length
          ? Math.round(comJornada.reduce((a, c) => a + c.diasJornada, 0) / comJornada.length)
          : null,
        porCategoria: contar((c) => c.categoria),
        porDificuldade: contar((c) => c.dificuldade),
      },
      opcoes: {
        identidades: idRes.rows.map(toConvex),
        visoes: visRes.rows.map(toConvex),
        metas: registros.meta.map((m) => ({ _id: m.id, titulo: m.titulo, icone: null })),
      },
    };
  },

  // Metas: todas as metas com progresso de ciclos, prazos e conexões + resumo.
  'alinhamento:listMetas': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const { metas, opcoes } = await painelMetas(req, owner, today);
    const ativas = metas.filter((m) => !m.calc.atingida);
    return {
      metas,
      opcoes,
      resumo: {
        total: metas.length,
        atingidas: metas.length - ativas.length,
        ativas: ativas.length,
        atrasadas: ativas.filter((m) => m.calc.diasRestantes != null && m.calc.diasRestantes < 0).length,
        progressoMedio: ativas.length
          ? Math.round(ativas.reduce((a, m) => a + m.calc.progresso, 0) / ativas.length)
          : null,
        anos: [...new Set(metas.map((m) => m.calc.ano))].sort(),
      },
    };
  },

  // Meta completa: ciclo maior, ciclos menores e planos de ação.
  'alinhamento:getMeta': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const { metas, registros } = await painelMetas(req, owner, today);
    const meta = metas.find((m) => m._id === args.id);
    if (!meta) throw httpError('Meta não encontrada.', 404);
    const ck = porChave(registros.checkin, 'task_id');
    return {
      meta,
      cicloMaior: meta.parentId ? metas.find((m) => m._id === meta.parentId) || null : null,
      ciclosMenores: metas.filter((m) => m.parentId === meta._id),
      planos: registros.tarefa
        .filter((t) => t.goal_id === meta._id && !t.diaria)
        .map((t) => tarefaOut(req, t, ck, today)),
      // Processos vitais: hábitos (diárias) e habilidades que movem esta meta.
      habitos: registros.tarefa
        .filter((t) => t.goal_id === meta._id && t.diaria)
        .map((t) => tarefaOut(req, t, ck, today)),
      habilidades: registros.habilidade
        .filter((h) => h.goal_id === meta._id)
        .map((h) => {
          const { mat, ...row } = h;
          return { ...registroOut(req, row), stats: statsHabilidade(h) };
        }),
    };
  },

  // Hábitos e Rotina: todos os hábitos (tarefas diárias) com indicadores + resumo geral.
  'alinhamento:listHabitos': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const [registros, cfgRes, pilRes, idRes, livRes] = await Promise.all([
      loadRegistros(owner),
      alinhamentoPool.query('SELECT capacidade FROM aln_user_settings WHERE owner_email = $1', [owner]),
      alinhamentoPool.query(
        'SELECT id, titulo, icone FROM aln_pillars WHERE owner_email = $1 ORDER BY ordem ASC, created_at ASC',
        [owner]
      ),
      alinhamentoPool.query('SELECT id, titulo, icone FROM aln_identities WHERE owner_email = $1 ORDER BY created_at', [
        owner,
      ]),
      cerebroPool
        .query(
          `SELECT id, titulo, autor, status, paginas_lidas, total_paginas, capa_url, conta, camada_aprendizado
             FROM cer_livros
            WHERE owner_email = $1
            ORDER BY (status = 'lendo') DESC, (status = 'quero_ler') DESC, updated_at DESC`,
          [owner]
        )
        .catch(() => ({ rows: [] })),
    ]);
    const pilares = new Map(pilRes.rows.map((p) => [p.id, p]));
    const ids = new Map(idRes.rows.map((i) => [i.id, i]));
    const livrosLista = livRes.rows.map((l) => {
      const total = Number(l.total_paginas) || 0;
      const lidas = Number(l.paginas_lidas) || 0;
      const progresso = l.status === 'lido' ? 100 : total > 0 ? Math.min(100, Math.round((lidas / total) * 100)) : 0;
      return {
        _id: l.id,
        titulo: l.titulo,
        autor: l.autor || null,
        status: l.status || 'quero_ler',
        paginasLidas: lidas,
        totalPaginas: total || null,
        capaUrl: l.capa_url || null,
        conta: l.conta || null,
        camadaAprendizado: l.camada_aprendizado || null,
        progresso,
      };
    });
    const livrosMap = new Map(livrosLista.map((l) => [l._id, l]));
    const ck = porChave(registros.checkin, 'task_id');

    const habitos = registros.tarefa
      .filter((t) => t.diaria)
      .map((t) => {
        const idsPilares = [
          ...new Set([
            ...(t.pillar_ids
              ? String(t.pillar_ids)
                  .split(',')
                  .map((s) => s.trim())
                  .filter(Boolean)
              : []),
            ...(t.pillar_id ? [t.pillar_id] : []),
          ]),
        ];
        const pilaresInfo = idsPilares
          .map((id) => pilares.get(id))
          .filter(Boolean)
          .map((p) => ({ _id: p.id, titulo: p.titulo, icone: p.icone }));
        const firstPilar = pilaresInfo[0] || (t.pillar_id ? pilares.get(t.pillar_id) : null);
        return {
          ...tarefaOut(req, t, ck, today),
          pillarIds: idsPilares,
          pilaresInfo,
          pilarTitulo: firstPilar?.titulo || null,
          pilarIcone: firstPilar?.icone || null,
          identidadeTitulo: ids.get(t.identity_id)?.titulo || null,
          identidadeIcone: ids.get(t.identity_id)?.icone || null,
          livroId: t.livro_id || null,
          livroInfo: t.livro_id ? livrosMap.get(t.livro_id) || null : null,
        };
      });
    const ativos = habitos.filter((h) => h.ativo !== false);
    const soma = (lista, f) => lista.reduce((acc, h) => acc + (f(h) || 0), 0);
    const tempoTotalMin = soma(habitos, (h) => h.habito.praticaMin);
    const execucoesTotal = soma(habitos, (h) => h.habito.execucoesTotal);
    const esperados = soma(ativos, (h) => h.habito.esperadosSemana);

    return {
      habitos,
      resumo: {
        total: habitos.length,
        ativos: ativos.length,
        tempoTotalMin,
        tempoMedioMin: execucoesTotal ? Math.round(tempoTotalMin / execucoesTotal) : null,
        qualidadePct: esperados
          ? Math.min(100, Math.round((soma(ativos, (h) => h.habito.feitosSemana) / esperados) * 100))
          : null,
        programadosHoje: ativos.filter((h) => h.habito.programadoHoje).length,
        feitosHoje: habitos.filter((h) => h.feitaHoje).length,
        idealHojeMin: soma(
          ativos.filter((h) => h.habito.programadoHoje),
          (h) => h.minutos
        ),
      },
      pilares: pilRes.rows.map(toConvex),
      identidades: idRes.rows.map(toConvex),
      livros: livrosLista,
      widgetOwner: owner,
      widgetKey: gerarWidgetKey(owner),
      carga: (() => {
        const carga = cargaRotina(
          registros.tarefa.filter((t) => t.diaria && t.ativo !== false),
          cfgRes.rows[0]?.capacidade || null
        );
        const semPilar = ativos.filter((h) => !h.pillarId).length;
        if (semPilar) {
          carga.alertas.push({
            severidade: 'baixa',
            mensagem: `${semPilar} hábito(s) ativo(s) sem pilar — eles não contam no equilíbrio de nenhuma área.`,
          });
        }
        return carga;
      })(),
    };
  },

  // Endpoint público autenticado por widgetKey para o Widget iOS (Scriptable / Atalhos no iPhone).
  'alinhamento:widgetHabitos': async (req, args) => {
    const email = String(args?.email || '').toLowerCase().trim();
    const key = String(args?.key || '').trim();
    if (!validarWidgetKey(email, key)) {
      throw httpError('Chave do widget inválida.', 401);
    }
    const today = todayStr();
    const [registros, livRes] = await Promise.all([
      loadRegistros(email),
      cerebroPool
        .query(
          `SELECT id, titulo, autor, status, paginas_lidas, total_paginas, capa_url, conta, camada_aprendizado
             FROM cer_livros
            WHERE owner_email = $1
            ORDER BY (status = 'lendo') DESC, (status = 'quero_ler') DESC, updated_at DESC`,
          [email]
        )
        .catch(() => ({ rows: [] })),
    ]);
    const livrosLista = livRes.rows.map((l) => {
      const total = Number(l.total_paginas) || 0;
      const lidas = Number(l.paginas_lidas) || 0;
      const pct = l.status === 'lido' ? 100 : total > 0 ? Math.min(100, Math.round((lidas / total) * 100)) : 0;
      return {
        id: l.id,
        titulo: l.titulo,
        autor: l.autor || null,
        status: l.status || 'quero_ler',
        paginasLidas: lidas,
        totalPaginas: total || null,
        faltamPaginas: total > 0 ? Math.max(0, total - lidas) : null,
        progresso: pct,
        capaUrl: l.capa_url ? String(l.capa_url).replace(/^http:\/\//i, 'https://') : null,
        conta: l.conta || null,
        camadaAprendizado: l.camada_aprendizado || null,
      };
    });
    const livrosMap = new Map(livrosLista.map((l) => [l.id, l]));
    const ck = porChave(registros.checkin, 'task_id');
    const habitos = registros.tarefa
      .filter((t) => t.diaria && t.ativo !== false)
      .map((t) => {
        const out = tarefaOut(req, t, ck, today);
        const un = t.unidade_habito || 'min';
        const ideal = Number(t.qtd_ideal ?? t.minutos ?? 0) || 0;
        const mini = t.qtd_mini != null ? Number(t.qtd_mini) : (t.versao_mini != null ? Number(t.versao_mini) : null);
        const fmt = (v) => (un === 'min' ? `${Math.round(v)}min` : `${v} ${un}`);
        const ehAgua =
          un === 'L' ||
          un === 'ml' ||
          /\b([aá]gua|hidrat)/i.test(t.titulo || '');
        const ehLeitura =
          !!t.livro_id ||
          un === 'pág' ||
          un === 'pag' ||
          /\b(ler|leitura|livro|books?)\b/i.test(t.titulo || '');
        const qtdHoje = Number(out.qtdHoje || 0);
        const mlHoje = un === 'L' ? Math.round(qtdHoje * 1000) : un === 'ml' ? Math.round(qtdHoje) : 0;
        const mlAlvo = un === 'L' ? Math.round(ideal * 1000) : un === 'ml' ? Math.round(ideal) : 2000;
        const livroObj = t.livro_id ? livrosMap.get(t.livro_id) || null : null;
        return {
          id: t.id,
          titulo: t.titulo,
          bloco: t.bloco || 'qualquer',
          horario: t.horario || null,
          vital: !!t.vital,
          mauHabito: !!t.mau_habito,
          unidade: un,
          ideal,
          mini,
          qtdHoje,
          ehAgua,
          ehLeitura,
          mlHoje,
          mlAlvo,
          programadoHoje: !!out.habito?.programadoHoje,
          feitaHoje: !!out.feitaHoje,
          miniHoje: !!out.miniHoje,
          sequencia: out.sequencia || 0,
          metaLabel: ehAgua && mlHoje > 0
            ? `${mlHoje}ml / ${ideal > 0 ? fmt(ideal) : '2 L'}`
            : (ideal > 0 ? fmt(ideal) : ''),
          miniLabel: mini != null && mini > 0 ? fmt(mini) : '',
          livroId: t.livro_id || null,
          livro: livroObj ? livroObj.titulo : null,
          livroInfo: livroObj,
        };
      })
      .filter((h) => h.programadoHoje || h.feitaHoje);

    const habLeitura = habitos.find((h) => h.ehLeitura) || null;
    let livroAtual =
      (habLeitura?.livroId && livrosMap.get(habLeitura.livroId)) ||
      livrosLista.find((l) => l.status === 'lendo') ||
      livrosLista.find((l) => l.status === 'quero_ler') ||
      livrosLista[0] ||
      null;

    if (livroAtual && !livroAtual.capaUrl) {
      const autoCapa = await buscarCapaLivroAuto(livroAtual.titulo, livroAtual.autor);
      if (autoCapa) {
        livroAtual.capaUrl = autoCapa;
        cerebroPool
          .query('UPDATE cer_livros SET capa_url = $1 WHERE id = $2 AND owner_email = $3', [autoCapa, livroAtual.id, email])
          .catch(() => {});
      }
    }

    const ordemBloco = { manha: 1, tarde: 2, noite: 3, qualquer: 4 };
    habitos.sort(
      (a, b) =>
        Number(a.feitaHoje) - Number(b.feitaHoje) ||
        (ordemBloco[a.bloco] || 9) - (ordemBloco[b.bloco] || 9) ||
        String(a.horario || '99:99').localeCompare(String(b.horario || '99:99'))
    );

    const feitosHoje = habitos.filter((h) => h.feitaHoje).length;
    const programadosHoje = habitos.length;
    const maiorSequencia = habitos.reduce((max, h) => Math.max(max, h.sequencia), 0);

    return {
      hoje: today,
      resumo: {
        feitosHoje,
        programadosHoje,
        pctHoje: programadosHoje > 0 ? Math.round((feitosHoje / programadosHoje) * 100) : 100,
        maiorSequencia,
      },
      habitos,
      leituraAtual: livroAtual
        ? {
            ...livroAtual,
            taskId: habLeitura?.id || null,
            tituloHabito: habLeitura?.titulo || 'Ler',
            horarioHabito: habLeitura?.horario || '05:10',
            metaLabel: habLeitura?.metaLabel || '20min',
            feitaHoje: !!habLeitura?.feitaHoje,
            sequencia: habLeitura?.sequencia || 0,
          }
        : null,
      livros: livrosLista,
    };
  },

  // Tela Hoje: batalhas do dia agrupadas por ID, frase de performance e ritmo da semana.
  'alinhamento:getHoje': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const [{ identidades, registros, visoes }, frasesRes] = await Promise.all([
      painelIdentidades(req, owner, today),
      alinhamentoPool.query(
        `SELECT i.texto, i.secao, d.titulo AS identidade
           FROM aln_identity_items i JOIN aln_identities d ON d.id = i.identity_id
          WHERE i.owner_email = $1 AND i.texto IS NOT NULL
            AND i.secao IN ('filosofia_performance', 'filosofia_vida', 'principio', 'motivacao')
          ORDER BY i.created_at ASC`,
        [owner]
      ),
    ]);

    const ckPorTarefa = porChave(registros.checkin, 'task_id');
    const tituloVisao = new Map(visoes.map((v) => [v.id, v.titulo]));

    // Entra no dia: diárias; únicas vencidas hoje; pendentes vitais ou com data até hoje.
    const doDia = (t) => {
      if (t.diaria) {
        const cks = ckPorTarefa.get(t.id) || [];
        return cks.some((c) => c.dia === today) || statsHabito(t, cks, today).programadoHoje;
      }
      if (t.feita_em) return t.feita_em === today;
      if (t.status === 'cancelado') return false;
      if (t.top3) return true;
      const quando = t.data_prevista || t.data_inicio;
      if (quando) return quando <= today;
      return t.vital;
    };
    const tarefasHoje = registros.tarefa.filter(doDia).map((t) => ({
      ...tarefaOut(req, t, ckPorTarefa, today),
      visaoTitulo: t.vision_id ? tituloVisao.get(t.vision_id) || null : null,
      atrasada: !t.diaria && !t.feita_em && !!t.data_prevista && t.data_prevista < today,
    }));
    // Pendentes primeiro; vitais antes das demais.
    tarefasHoje.sort((a, b) => Number(a.feitaHoje) - Number(b.feitaHoje) || Number(b.vital) - Number(a.vital));
    const porId = porChave(tarefasHoje, 'identityId');

    const grupos = identidades.map((i) => ({
      _id: i._id,
      titulo: i.titulo,
      icone: i.icone,
      nivel: i.stats.nivel,
      statusAvatar: i.stats.statusAvatar,
      coerencia: { indice: i.coerencia.indice, nivel: i.coerencia.nivel, alerta: i.coerencia.alertas[0]?.mensagem || null },
      tarefas: porId.get(i._id) || [],
    }));
    const semId = porId.get(null) || [];

    // Frase do dia: prioriza filosofias de performance; estável durante o dia.
    const prioridade = ['filosofia_performance', 'filosofia_vida', 'principio', 'motivacao'];
    const frases = [...frasesRes.rows].sort((a, b) => prioridade.indexOf(a.secao) - prioridade.indexOf(b.secao));
    const melhores = frases.filter((f) => f.secao === frases[0]?.secao);
    const diaNum = Math.floor(Date.parse(today) / 86400000);
    const frase = melhores.length ? melhores[diaNum % melhores.length] : null;

    const desde = addDaysStr(today, -6);
    const vitaisSemana = execucoes(registros.tarefa, registros.checkin).filter(
      (e) => e.vital && e.dia >= desde && e.dia <= today
    ).length;

    return {
      hoje: today,
      frase: frase ? { texto: frase.texto, identidade: frase.identidade } : null,
      resumo: {
        totalHoje: tarefasHoje.length,
        feitasHoje: tarefasHoje.filter((t) => t.feitaHoje).length,
        vitaisSemana,
        metaSemanal: META_SEMANAL_VITAIS * Math.max(identidades.length, 1),
      },
      identidades: grupos,
      semId,
      // Lembrete (sexta a terça) para IDs sem a revisão da semana.
      revisoesPendentes: janelaRevisao(today)
        ? identidades.filter((i) => i.revisaoPendente).map((i) => ({ _id: i._id, titulo: i.titulo, icone: i.icone }))
        : [],
    };
  },

  // Página completa do ID: registros, itens das seções e todas as visões do dono
  // (o app separa as conectadas das disponíveis para conectar).
  'alinhamento:getIdentidade': async (req, args) => {
    const owner = await requireOwner(req);
    const row = await loadIdentity(owner, args.id);
    const [registros, itensRes, visRes, revRes] = await Promise.all([
      loadRegistros(owner, { identityId: row.id }),
      alinhamentoPool.query(
        `SELECT ${selectCols(REGISTROS.item)} FROM aln_identity_items WHERE identity_id = $1 ORDER BY created_at ASC`,
        [row.id]
      ),
      alinhamentoPool.query(
        `SELECT id, titulo, tipo, icone, capa_storage_id, identity_id, ativa, data_conquista::text AS data_conquista
           FROM aln_visions WHERE owner_email = $1 ORDER BY created_at ASC`,
        [owner]
      ),
      alinhamentoPool.query(
        `SELECT ${REVIEW_COLS} FROM aln_reviews WHERE identity_id = $1 ORDER BY semana DESC LIMIT 26`,
        [row.id]
      ),
    ]);
    const today = todayStr();
    const secoes = {};
    for (const i of itensRes.rows) secoes[i.secao] = (secoes[i.secao] || 0) + 1;
    return {
      identidade: identityOut(req, row),
      stats: computeStats(registros, today),
      coerencia: computeCoerencia(
        registros,
        visRes.rows.filter((v) => v.identity_id === row.id),
        secoes,
        today,
        { criadoEm: isoDate(row.created_at), ultimaRevisao: revRes.rows[0]?.semana || null }
      ),
      revisoes: revRes.rows.map(toConvex),
      semanaRevisao: semanaPadrao(today),
      metas: registros.meta.map((r) => registroOut(req, r)),
      conquistas: registros.conquista.map((r) => registroOut(req, r)),
      habilidades: registros.habilidade.map((r) => registroOut(req, r)),
      tarefas: registros.tarefa.map((r) => tarefaOut(req, r, porChave(registros.checkin, 'task_id'), today)),
      itens: itensRes.rows.map((r) => registroOut(req, r)),
      visoes: visRes.rows.map((v) => ({ ...toConvex(v), capaUrl: fileUrl(req, v.capa_storage_id) })),
    };
  },

  // Contexto da revisão semanal: números da semana, coerência atual, foco sugerido e revisão salva.
  'alinhamento:getRevisao': async (req, args) => {
    const owner = await requireOwner(req);
    const row = await loadIdentity(owner, args.identityId);
    const today = todayStr();
    const semana = optionalDate(args.semana, 'Semana') || semanaPadrao(today);
    const fimSemana = addDaysStr(semana, 6);
    const fim = fimSemana < today ? fimSemana : today;

    const [registros, itensRes, visRes, revRes] = await Promise.all([
      loadRegistros(owner, { identityId: row.id }),
      alinhamentoPool.query('SELECT secao FROM aln_identity_items WHERE identity_id = $1', [row.id]),
      alinhamentoPool.query(
        `SELECT id, titulo, tipo, ativa, data_conquista::text AS data_conquista FROM aln_visions
          WHERE owner_email = $1 AND identity_id = $2`,
        [owner, row.id]
      ),
      alinhamentoPool.query(
        `SELECT ${REVIEW_COLS} FROM aln_reviews WHERE identity_id = $1 ORDER BY semana DESC LIMIT 2`,
        [row.id]
      ),
    ]);
    const secoes = {};
    for (const i of itensRes.rows) secoes[i.secao] = (secoes[i.secao] || 0) + 1;
    const atual = revRes.rows.find((r) => r.semana === semana) || null;
    const anterior = revRes.rows.find((r) => r.semana < semana) || null;

    return {
      identidade: { _id: row.id, titulo: row.titulo, icone: row.icone },
      semana,
      inicio: semana,
      fim,
      resumo: resumoSemana(registros, semana, fim),
      coerencia: computeCoerencia(registros, visRes.rows, secoes, today, {
        criadoEm: isoDate(row.created_at),
        ultimaRevisao: revRes.rows[0]?.semana || null,
      }),
      // Batalhas vitais em aberto: candidatas a foco da próxima semana.
      focoSugerido: registros.tarefa.filter((t) => t.vital && !t.feita_em && !t.diaria).map((t) => t.titulo).slice(0, 5),
      focoAnterior: anterior?.foco || null,
      revisao: atual ? toConvex(atual) : null,
    };
  },

  // Execução de uma visão (registros compartilhados com o ID Pessoal) + ID ao qual ela está conectada.
  'alinhamento:getVisaoExecucao': async (req, args) => {
    const owner = await requireOwner(req);
    const vision = await loadVisionRef(owner, args.visionId);
    const [registros, idRes] = await Promise.all([
      loadRegistros(owner, { visionId: vision.id }),
      vision.identity_id
        ? alinhamentoPool.query('SELECT id, titulo, icone FROM aln_identities WHERE id = $1', [vision.identity_id])
        : Promise.resolve({ rows: [] }),
    ]);
    return {
      identidade: idRes.rows[0] ? toConvex(idRes.rows[0]) : null,
      metas: registros.meta.map((r) => registroOut(req, r)),
      conquistas: registros.conquista.map((r) => registroOut(req, r)),
      habilidades: registros.habilidade.map((r) => registroOut(req, r)),
      tarefas: registros.tarefa.map((r) => tarefaOut(req, r, porChave(registros.checkin, 'task_id'), todayStr())),
    };
  },
};

// ── Mutations ────────────────────────────────────────────────────────────────

export const alinhamentoIdentidadeMutations = {
  'alinhamento:createIdentidade': async (req, args) => {
    const owner = await requireOwner(req);
    const v = normalizeIdentity(args);
    const res = await alinhamentoPool.query(
      `INSERT INTO aln_identities (owner_email, titulo, descricao, icone, capa_storage_id)
       VALUES ($1,$2,$3,$4,$5) RETURNING id`,
      [owner, v.titulo, v.descricao, v.icone, v.capaStorageId]
    );
    return { _id: res.rows[0].id };
  },

  'alinhamento:updateIdentidade': async (req, args) => {
    const owner = await requireOwner(req);
    const current = await loadIdentity(owner, args.id);
    const v = normalizeIdentity(args, current);
    await alinhamentoPool.query(
      `UPDATE aln_identities SET titulo = $1, descricao = $2, icone = $3, capa_storage_id = $4, updated_at = NOW()
       WHERE id = $5 AND owner_email = $6`,
      [v.titulo, v.descricao, v.icone, v.capaStorageId, current.id, owner]
    );
    return { _id: current.id };
  },

  'alinhamento:removeIdentidade': async (req, args) => {
    const owner = await requireOwner(req);
    const res = await alinhamentoPool.query(
      'DELETE FROM aln_identities WHERE id = $1 AND owner_email = $2 RETURNING id',
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('ID Pessoal não encontrado.', 404);
    return { success: true };
  },

  // Conecta (identityId) ou desconecta (identityId = null) uma visão do ID.
  // Ao conectar, a execução da visão (sem ID ou do ID anterior) passa a contar no novo ID.
  'alinhamento:conectarVisao': async (req, args) => {
    const owner = await requireOwner(req);
    const identityId = args.identityId || null;
    if (identityId) await loadIdentity(owner, identityId);
    const vision = await loadVisionRef(owner, args.visionId);
    await alinhamentoPool.query(
      'UPDATE aln_visions SET identity_id = $1, updated_at = NOW() WHERE id = $2 AND owner_email = $3',
      [identityId, vision.id, owner]
    );
    if (identityId) {
      await Promise.all(
        ['meta', 'conquista', 'habilidade', 'tarefa'].map((tipo) =>
          alinhamentoPool.query(
            `UPDATE ${REGISTROS[tipo].table} SET identity_id = $1
              WHERE vision_id = $2 AND owner_email = $3
                AND (identity_id IS NULL OR identity_id IS NOT DISTINCT FROM $4)`,
            [identityId, vision.id, owner, vision.identity_id]
          )
        )
      );
    }
    return { success: true };
  },

  // { tipo: meta|conquista|habilidade|tarefa|item, identityId?, visionId?, ...campos }
  // Criado numa visão: herda o ID da visão (se ela estiver conectada a um).
  'alinhamento:addRegistro': async (req, rawArgs) => {
    // Aceita campos na raiz (app) ou dentro de `data` (ações do Jarvis/Mentor).
    const args = rawArgs?.data && typeof rawArgs.data === 'object' ? { ...rawArgs.data, ...rawArgs, data: undefined } : rawArgs;
    const owner = await requireOwner(req);
    const spec = getSpec(args.tipo);
    const data = normalizeRegistro(args.tipo, spec, args);
    let identityId = args.identityId || null;
    // Ciclo menor herda as conexões do ciclo maior; plano de ação herda as da meta.
    if (data.project_id) {
      const pr = await alinhamentoPool.query('SELECT id, vision_id FROM aln_projects WHERE id = $1 AND owner_email = $2', [
        data.project_id,
        owner,
      ]);
      if (!pr.rows[0]) throw httpError('Projeto não encontrado.', 404);
      if ('vision_id' in data && !data.vision_id && pr.rows[0].vision_id) data.vision_id = pr.rows[0].vision_id;
    }
    const origemId = data.parent_id || data.goal_id || null;
    if (origemId) {
      const origem = data.parent_id
        ? await assertParentMeta(owner, data.parent_id)
        : (await alinhamentoPool.query(
          'SELECT id, identity_id, vision_id, pillar_id FROM aln_goals WHERE id = $1 AND owner_email = $2',
          [data.goal_id, owner]
        )).rows[0];
      if (!origem) throw httpError('Meta não encontrada.', 404);
      identityId = identityId || origem.identity_id;
      if ('vision_id' in data && !data.vision_id) data.vision_id = origem.vision_id;
      if ('pillar_id' in data && !data.pillar_id) data.pillar_id = origem.pillar_id;
    }
    if (data.vision_id) {
      const vision = await loadVisionRef(owner, data.vision_id);
      identityId = identityId || vision.identity_id;
      // Herda o pilar da visão (metas, habilidades e tarefas).
      if ('pillar_id' in data && !data.pillar_id && vision.pillar_id) data.pillar_id = vision.pillar_id;
    }
    if (identityId) await loadIdentity(owner, identityId);
    if (data.pillar_id) await assertPillarRef(owner, data.pillar_id);
    const habitoSolto =
      args.tipo === 'tarefa' || args.tipo === 'meta' || args.tipo === 'conquista' || args.tipo === 'habilidade';
    if (args.tipo === 'conquista' && data.inicio && data.data && data.inicio > data.data) {
      throw httpError('O início não pode ser depois do dia da conquista.');
    }
    if (!identityId && !habitoSolto && (args.tipo === 'item' || (!data.vision_id && !data.pillar_id))) {
      throw httpError('Informe o ID Pessoal, a visão ou o pilar.');
    }
    if (args.tipo === 'meta' && data.foco) await assertFocoDisponivel(owner);
    if (args.tipo === 'tarefa') await prepararTarefa(owner, data, null, args);
    const cols = Object.keys(data);
    const res = await alinhamentoPool.query(
      `INSERT INTO ${spec.table} (identity_id, owner_email, ${cols.join(', ')})
       VALUES ($1, $2, ${cols.map((_, i) => `$${i + 3}`).join(', ')})
       RETURNING ${selectCols(spec)}`,
      [identityId, owner, ...cols.map((c) => data[c])]
    );
    if (args.tipo === 'meta') {
      if (Number(data.atual) > 0) await logAvanco(owner, res.rows[0].id, Number(data.atual));
      await recalcularMetas(owner);
    }
    return registroOut(req, res.rows[0]);
  },

  // { tipo, id, ...campos parciais }
  'alinhamento:updateRegistro': async (req, args) => {
    const owner = await requireOwner(req);
    const spec = getSpec(args.tipo);
    const curRes = await alinhamentoPool.query(
      `SELECT ${selectCols(spec)} FROM ${spec.table} WHERE id = $1 AND owner_email = $2 LIMIT 1`,
      [args.id, owner]
    );
    const current = curRes.rows[0];
    if (!current) throw httpError('Registro não encontrado.', 404);
    const data = normalizeRegistro(args.tipo, spec, args, current);
    if (data.pillar_id && data.pillar_id !== current.pillar_id) await assertPillarRef(owner, data.pillar_id);
    if (args.tipo === 'meta' && data.parent_id && data.parent_id !== current.parent_id) {
      await assertParentMeta(owner, data.parent_id, current.id);
    }
    if (args.tipo === 'meta' && data.foco && !current.foco) await assertFocoDisponivel(owner, current.id);
    if (args.tipo === 'tarefa') await prepararTarefa(owner, data, current, args);
    if (args.identityId !== undefined && args.tipo !== 'item') {
      if (args.identityId) await loadIdentity(owner, args.identityId);
      data.identity_id = args.identityId || null;
    }
    // Ligou a uma visão: valida o dono e, se o registro não tem ID, herda o da visão.
    if (data.vision_id && data.vision_id !== current.vision_id) {
      const vision = await loadVisionRef(owner, data.vision_id);
      if (!current.identity_id && vision.identity_id) data.identity_id = vision.identity_id;
    }
    const cols = Object.keys(data);
    await alinhamentoPool.query(
      `UPDATE ${spec.table} SET ${cols.map((c, i) => `${c} = $${i + 1}`).join(', ')}
       WHERE id = $${cols.length + 1} AND owner_email = $${cols.length + 2}`,
      [...cols.map((c) => data[c]), current.id, owner]
    );
    if (args.tipo === 'tarefa' && data.livro_id && data.livro_id !== current.livro_id) {
      await cerebroPool
        .query(
          `UPDATE cer_livros
              SET status = CASE WHEN status = 'quero_ler' THEN 'lendo' ELSE status END,
                  data_inicio = COALESCE(data_inicio, CURRENT_DATE),
                  updated_at = NOW()
            WHERE id = $1 AND owner_email = $2`,
          [data.livro_id, owner]
        )
        .catch(() => {});
    }
    if (args.tipo === 'meta') {
      const delta = (Number(data.atual) || 0) - (Number(current.atual) || 0);
      if ('atual' in data && delta !== 0) await logAvanco(owner, current.id, delta);
      await recalcularMetas(owner);
    }
    if (args.tipo === 'tarefa' && data.feita_em && !current.feita_em) await gerarRecorrencia(owner, current.id);
    return { _id: current.id };
  },

  // { identityId, semana?, vitoria, desalinhamento, foco, nota (1–5), criarBatalha?, batalhaDiaria? }
  // Upsert por (ID, semana). Se pedido, o foco vira batalha vital (uma única vez por revisão).
  'alinhamento:salvarRevisao': async (req, args) => {
    const owner = await requireOwner(req);
    const row = await loadIdentity(owner, args.identityId);
    const today = todayStr();
    const semana = optionalDate(args.semana, 'Semana') || semanaPadrao(today);
    const texto = (v) => String(v || '').trim() || null;
    const vitoria = texto(args.vitoria);
    const desalinhamento = texto(args.desalinhamento);
    const foco = texto(args.foco);
    const ajuste = texto(args.ajuste);
    const pillarFocoId = args.pillarFocoId || null;
    if (pillarFocoId) await assertPillarRef(owner, pillarFocoId);
    const nota = args.nota == null || args.nota === '' ? null : Math.min(5, Math.max(1, Math.round(Number(args.nota))));
    // Os 3 inimigos do Triforce (1 = baixo … 5 = alto).
    const escala = (v) => (v == null || v === '' ? null : Math.min(5, Math.max(1, Math.round(Number(v)))));
    const ansiedade = escala(args.ansiedade);
    const estresse = escala(args.estresse);
    const procrastinacao = escala(args.procrastinacao);
    if (!vitoria && !desalinhamento && !foco && !nota && !ajuste && !ansiedade && !estresse && !procrastinacao) {
      throw httpError('Responda ao menos uma pergunta.');
    }

    // Foto da semana no momento da revisão (para o histórico/tendência).
    const fimSemana = addDaysStr(semana, 6);
    const fim = fimSemana < today ? fimSemana : today;
    const [registros, itensRes, visRes, prevRes] = await Promise.all([
      loadRegistros(owner, { identityId: row.id }),
      alinhamentoPool.query('SELECT secao FROM aln_identity_items WHERE identity_id = $1', [row.id]),
      alinhamentoPool.query(
        `SELECT id, titulo, tipo, ativa, data_conquista::text AS data_conquista FROM aln_visions
          WHERE owner_email = $1 AND identity_id = $2`,
        [owner, row.id]
      ),
      alinhamentoPool.query('SELECT foco_task_id FROM aln_reviews WHERE identity_id = $1 AND semana = $2', [
        row.id,
        semana,
      ]),
    ]);
    const secoes = {};
    for (const i of itensRes.rows) secoes[i.secao] = (secoes[i.secao] || 0) + 1;
    const coer = computeCoerencia(registros, visRes.rows, secoes, today, { criadoEm: isoDate(row.created_at), ultimaRevisao: semana });
    const stats = computeStats(registros, today);
    const snapshot = {
      coerencia: coer.indice,
      nivel: stats.nivel,
      xpTotal: stats.xpTotal,
      ...resumoSemana(registros, semana, fim),
    };

    let focoTaskId = prevRes.rows[0]?.foco_task_id || null;
    if (args.criarBatalha && foco && !focoTaskId) {
      const t = await alinhamentoPool.query(
        `INSERT INTO aln_tasks (identity_id, owner_email, titulo, vital, diaria) VALUES ($1, $2, $3, TRUE, $4) RETURNING id`,
        [row.id, owner, foco, !!args.batalhaDiaria]
      );
      focoTaskId = t.rows[0].id;
    }

    const res = await alinhamentoPool.query(
      `INSERT INTO aln_reviews (identity_id, owner_email, semana, vitoria, desalinhamento, foco, nota, foco_task_id, snapshot,
         ajuste, pillar_foco_id, ansiedade, estresse, procrastinacao)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14)
       ON CONFLICT (identity_id, semana) DO UPDATE SET
         vitoria = EXCLUDED.vitoria, desalinhamento = EXCLUDED.desalinhamento, foco = EXCLUDED.foco,
         nota = EXCLUDED.nota, foco_task_id = EXCLUDED.foco_task_id, snapshot = EXCLUDED.snapshot,
         ajuste = EXCLUDED.ajuste, pillar_foco_id = EXCLUDED.pillar_foco_id, ansiedade = EXCLUDED.ansiedade,
         estresse = EXCLUDED.estresse, procrastinacao = EXCLUDED.procrastinacao, updated_at = NOW()
       RETURNING ${REVIEW_COLS}`,
      [row.id, owner, semana, vitoria, desalinhamento, foco, nota, focoTaskId, JSON.stringify(snapshot), ajuste,
        pillarFocoId, ansiedade, estresse, procrastinacao]
    );
    return toConvex(res.rows[0]);
  },

  // Capacidade diária por bloco de tempo (minutos): { manha, tarde, noite }.
  'alinhamento:salvarCapacidade': async (req, args) => {
    const owner = await requireOwner(req);
    const cap = {};
    for (const b of BLOCOS_CAP) {
      const n = Math.round(Number(args[b]) || 0);
      if (n < 0 || n > 24 * 60) throw httpError('Capacidade inválida.');
      cap[b] = n;
    }
    await alinhamentoPool.query(
      `INSERT INTO aln_user_settings (owner_email, capacidade) VALUES ($1, $2)
       ON CONFLICT (owner_email) DO UPDATE SET capacidade = EXCLUDED.capacidade, updated_at = NOW()`,
      [owner, JSON.stringify(cap)]
    );
    return cap;
  },

  // Itens da habilidade: livro | curso | pesquisa | midia | expert | inspiracao | topico.
  'alinhamento:addSkillItem': async (req, args) => {
    const owner = await requireOwner(req);
    const sk = await alinhamentoPool.query('SELECT id FROM aln_skills WHERE id = $1 AND owner_email = $2', [
      args.skillId,
      owner,
    ]);
    if (!sk.rows[0]) throw httpError('Habilidade não encontrada.', 404);
    const v = normalizeSkillItem(args);
    const res = await alinhamentoPool.query(
      `INSERT INTO aln_skill_items (skill_id, owner_email, tipo, titulo, autor, link, status, progresso, horas, notas, aplicacao)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11) RETURNING id`,
      [args.skillId, owner, v.tipo, v.titulo, v.autor, v.link, v.status, v.progresso, v.horas, v.notas, v.aplicacao]
    );
    return { _id: res.rows[0].id };
  },

  'alinhamento:updateSkillItem': async (req, args) => {
    const owner = await requireOwner(req);
    const cur = await alinhamentoPool.query(
      `SELECT id, tipo, titulo, autor, link, status, progresso, horas::float8 AS horas, notas, aplicacao
         FROM aln_skill_items WHERE id = $1 AND owner_email = $2`,
      [args.id, owner]
    );
    if (!cur.rows[0]) throw httpError('Item não encontrado.', 404);
    const v = normalizeSkillItem(args, cur.rows[0]);
    await alinhamentoPool.query(
      `UPDATE aln_skill_items SET titulo = $1, autor = $2, link = $3, status = $4, progresso = $5, horas = $6,
         notas = $7, aplicacao = $8 WHERE id = $9`,
      [v.titulo, v.autor, v.link, v.status, v.progresso, v.horas, v.notas, v.aplicacao, args.id]
    );
    return { _id: args.id };
  },

  'alinhamento:removeSkillItem': async (req, args) => {
    const owner = await requireOwner(req);
    const res = await alinhamentoPool.query(
      'DELETE FROM aln_skill_items WHERE id = $1 AND owner_email = $2 RETURNING id',
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Item não encontrado.', 404);
    return { success: true };
  },

  // Check-in rápido de água (sem precisar informar taskId: localiza o hábito de água ativo automaticamente).
  'alinhamento:widgetAguaRapido': async (req, args) => {
    const email = String(args?.email || '').toLowerCase().trim();
    const key = String(args?.key || '').trim();
    if (!validarWidgetKey(email, key)) {
      throw httpError('Chave do widget inválida.', 401);
    }
    const today = todayStr();
    const res = await alinhamentoPool.query(
      `SELECT id, titulo, diaria, minutos, versao_mini, unidade_habito, qtd_ideal::float8 AS qtd_ideal, qtd_mini::float8 AS qtd_mini
         FROM aln_tasks
        WHERE owner_email = $1 AND diaria = TRUE AND COALESCE(ativo, TRUE) = TRUE
        ORDER BY created_at ASC`,
      [email]
    );
    const task =
      (args?.taskId && res.rows.find((t) => t.id === args.taskId)) ||
      res.rows.find((t) => {
        const un = t.unidade_habito || 'min';
        return un === 'L' || un === 'ml' || /\b([aá]gua|hidrat)/i.test(t.titulo || '');
      });
    if (!task) throw httpError('Nenhum hábito de água encontrado.', 404);

    const rawMl = String(args?.ml ?? '').trim().toLowerCase();
    const un = task.unidade_habito || 'L';
    const ideal = Number(task.qtd_ideal ?? task.minutos ?? 2) || 2;
    const miniVal = Number(task.qtd_mini ?? task.versao_mini ?? 0) || 0;
    const mlAlvo = un === 'L' ? Math.round(ideal * 1000) : un === 'ml' ? Math.round(ideal) : 2000;

    if (rawMl === '0' || rawMl === 'zerar' || rawMl === 'reset') {
      await alinhamentoPool.query('DELETE FROM aln_task_checkins WHERE task_id = $1 AND dia = $2', [task.id, today]);
      return {
        ok: true,
        id: task.id,
        titulo: task.titulo,
        mlHoje: 0,
        mlAlvo,
        pct: 0,
        feitaHoje: false,
        mensagem: `🔄 Água de hoje zerada (0 ml / ${mlAlvo} ml).`,
      };
    }

    const numIn = Number(rawMl.replace(',', '.').replace(/[^\d.]/g, '')) || 0;
    // Se a pessoa digitar "2" ou "0.5" querendo dizer litros, ou "200"/"300"/"500" em ml:
    const ml = numIn > 0 && numIn <= 10 ? Math.round(numIn * 1000) : Math.round(numIn);
    if (ml <= 0) {
      throw httpError('Informe a quantidade em ml (ex: 200, 300, 500).', 400);
    }

    const ckAtual = await alinhamentoPool.query(
      'SELECT mini, qtd_feita::float8 AS qtd_feita FROM aln_task_checkins WHERE task_id = $1 AND dia = $2 LIMIT 1',
      [task.id, today]
    );
    const rowAtual = ckAtual.rows[0];
    const delta = un === 'L' ? ml / 1000 : un === 'ml' ? ml : ml / 1000;
    const baseAtual = rowAtual
      ? (rowAtual.qtd_feita != null ? Number(rowAtual.qtd_feita) : (rowAtual.mini ? miniVal : ideal))
      : 0;
    const novaQtd = Math.max(0, Math.round((baseAtual + delta) * 1000) / 1000);
    const atingiuIdeal = ideal > 0 && novaQtd >= ideal - 0.001;
    const atingiuMini = !atingiuIdeal && miniVal > 0 && novaQtd >= miniVal - 0.001;
    const isMini = atingiuMini && !atingiuIdeal;

    await alinhamentoPool.query(
      `INSERT INTO aln_task_checkins (task_id, owner_email, dia, minutos, mini, qtd_feita)
       VALUES ($1, $2, $3, $4, $5, $6)
       ON CONFLICT (task_id, dia) DO UPDATE SET minutos = EXCLUDED.minutos, mini = EXCLUDED.mini, qtd_feita = EXCLUDED.qtd_feita`,
      [task.id, email, today, 0, isMini, novaQtd]
    );

    const mlTotal = un === 'L' ? Math.round(novaQtd * 1000) : Math.round(novaQtd);
    const pct = Math.min(100, Math.round((mlTotal / mlAlvo) * 100));
    const faltam = Math.max(0, mlAlvo - mlTotal);
    const mensagem =
      faltam <= 0
        ? `🏆 +${ml} ml! Meta de ${mlAlvo} ml batida hoje (${mlTotal} ml · 100%)!`
        : `💧 +${ml} ml registrados! Hoje: ${mlTotal} ml / ${mlAlvo} ml (${pct}%) · Faltam ${faltam} ml.`;

    return {
      ok: true,
      id: task.id,
      titulo: task.titulo,
      feitaHoje: atingiuIdeal || atingiuMini,
      miniHoje: isMini,
      qtdHoje: novaQtd,
      mlHoje: mlTotal,
      mlAlvo,
      pct,
      faltam,
      mensagem,
    };
  },

  // Check-in rápido de leitura / atualização de páginas do livro lendo (Scriptable / Atalhos iOS).
  'alinhamento:widgetRegistrarLeitura': async (req, args) => {
    const email = String(args?.email || '').toLowerCase().trim();
    const key = String(args?.key || '').trim();
    if (!validarWidgetKey(email, key)) {
      throw httpError('Chave do widget inválida.', 401);
    }
    const today = todayStr();
    const livroId = args?.livroId || null;
    let livro = null;
    if (livroId) {
      const r = await cerebroPool.query(
        'SELECT id, titulo, autor, status, paginas_lidas, total_paginas, capa_url, data_inicio, data_termino FROM cer_livros WHERE id = $1 AND owner_email = $2 LIMIT 1',
        [livroId, email]
      );
      livro = r.rows[0];
    }
    if (!livro) {
      const r = await cerebroPool.query(
        `SELECT id, titulo, autor, status, paginas_lidas, total_paginas, capa_url, data_inicio, data_termino
           FROM cer_livros
          WHERE owner_email = $1
          ORDER BY (status = 'lendo') DESC, (status = 'quero_ler') DESC, updated_at DESC LIMIT 1`,
        [email]
      );
      livro = r.rows[0];
    }
    if (!livro) throw httpError('Nenhum livro encontrado na sua biblioteca.', 404);

    const modo = String(args?.modo || 'add_paginas').toLowerCase();
    const total = Number(livro.total_paginas) || 0;
    const lidasAntes = Number(livro.paginas_lidas) || 0;
    let delta = 0;
    let novaPagina = lidasAntes;

    if (modo === 'set_pagina') {
      novaPagina = Math.max(0, Math.round(Number(args?.paginas ?? args?.pagina ?? 0)));
      delta = Math.max(0, novaPagina - lidasAntes);
    } else if (modo === 'concluir') {
      novaPagina = total > 0 ? total : lidasAntes;
      delta = total > 0 ? Math.max(0, total - lidasAntes) : 1;
    } else {
      delta = Math.max(0, Math.round(Number(args?.paginas ?? args?.qtd ?? 10)));
      novaPagina = lidasAntes + delta;
    }

    let novoStatus = livro.status;
    let dataTermino = livro.data_termino;
    if (total > 0 && novaPagina >= total) {
      novoStatus = 'lido';
      if (!dataTermino) dataTermino = today;
    } else if (novoStatus === 'quero_ler' || novoStatus === 'pausado') {
      novoStatus = 'lendo';
    }

    await cerebroPool.query(
      `UPDATE cer_livros
          SET paginas_lidas = $1,
              status = $2,
              data_inicio = COALESCE(data_inicio, $3),
              data_termino = $4,
              updated_at = NOW()
        WHERE id = $5 AND owner_email = $6`,
      [novaPagina, novoStatus, today, dataTermino, livro.id, email]
    );

    try {
      const habRes = await alinhamentoPool.query(
        `SELECT id, titulo, minutos, versao_mini, unidade_habito, qtd_ideal::float8 AS qtd_ideal
           FROM aln_tasks
          WHERE owner_email = $1 AND diaria = TRUE AND COALESCE(ativo, TRUE) = TRUE
            AND (livro_id = $2 OR LOWER(titulo) LIKE '%ler%' OR LOWER(titulo) LIKE '%leitura%')
          ORDER BY (livro_id = $2) DESC, created_at ASC LIMIT 1`,
        [email, livro.id]
      );
      if (habRes.rows[0]) {
        const hab = habRes.rows[0];
        const un = hab.unidade_habito || 'min';
        const habMinutos = hab.minutos || 20;
        const qtdFeita = un === 'pág' || un === 'pag' ? (delta > 0 ? delta : novaPagina) : habMinutos;
        await alinhamentoPool.query(
          `INSERT INTO aln_task_checkins (task_id, owner_email, dia, minutos, mini, qtd_feita)
           VALUES ($1, $2, $3, $4, FALSE, $5)
           ON CONFLICT (task_id, dia) DO UPDATE SET minutos = EXCLUDED.minutos, qtd_feita = EXCLUDED.qtd_feita`,
          [hab.id, email, today, habMinutos, qtdFeita]
        );
      }
    } catch (_) {}

    const pct = total > 0 ? Math.min(100, Math.round((novaPagina / total) * 100)) : 0;
    const faltam = total > 0 ? Math.max(0, total - novaPagina) : null;
    const msg =
      novoStatus === 'lido'
        ? `🏆 Parabéns! Você concluiu "${livro.titulo}" (${novaPagina}/${total} págs · 100%)!`
        : `📖 +${delta} págs registradas! Agora na pág ${novaPagina}${total > 0 ? ` de ${total} (${pct}%)` : ''}.`;

    return {
      ok: true,
      livro: {
        id: livro.id,
        titulo: livro.titulo,
        autor: livro.autor,
        capaUrl: livro.capa_url,
        paginasLidas: novaPagina,
        totalPaginas: total,
        progresso: pct,
        faltamPaginas: faltam,
        status: novoStatus,
      },
      delta,
      mensagem: msg,
    };
  },

  // Check-in rápido de hábito via Widget iOS (Scriptable / Atalhos do iPhone).
  'alinhamento:widgetCheckinHabito': async (req, args) => {
    const email = String(args?.email || '').toLowerCase().trim();
    const key = String(args?.key || '').trim();
    if (!validarWidgetKey(email, key)) {
      throw httpError('Chave do widget inválida.', 401);
    }
    const today = todayStr();
    const res = await alinhamentoPool.query(
      'SELECT id, titulo, diaria, minutos, versao_mini, unidade_habito, qtd_ideal::float8 AS qtd_ideal, qtd_mini::float8 AS qtd_mini FROM aln_tasks WHERE id = $1 AND owner_email = $2 LIMIT 1',
      [args?.taskId, email]
    );
    const task = res.rows[0];
    if (!task) throw httpError('Hábito não encontrado.', 404);
    const modo = String(args?.modo || 'completo').toLowerCase();
    const ckAtual = await alinhamentoPool.query(
      'SELECT mini, qtd_feita::float8 AS qtd_feita FROM aln_task_checkins WHERE task_id = $1 AND dia = $2 LIMIT 1',
      [task.id, today]
    );
    const rowAtual = ckAtual.rows[0];
    const jaFeito = !!rowAtual;
    if (modo === 'desfazer' || (modo === 'toggle' && jaFeito)) {
      await alinhamentoPool.query('DELETE FROM aln_task_checkins WHERE task_id = $1 AND dia = $2', [task.id, today]);
      return { ok: true, id: task.id, titulo: task.titulo, feitaHoje: false, qtdHoje: 0, mensagem: `↩️ Check-in desfeito: ${task.titulo}` };
    }

    const un = task.unidade_habito || 'min';
    const ideal = Number(task.qtd_ideal ?? task.minutos ?? 0) || 0;
    const miniVal = Number(task.qtd_mini ?? task.versao_mini ?? 0) || 0;

    if (modo === 'add_ml' || modo === 'add_qtd') {
      const ml = Number(args?.ml || 0);
      const delta = modo === 'add_ml'
        ? (un === 'L' ? ml / 1000 : un === 'ml' ? ml : ml / 1000)
        : Number(args?.valor || 0);
      const baseAtual = rowAtual
        ? (rowAtual.qtd_feita != null ? Number(rowAtual.qtd_feita) : (rowAtual.mini ? miniVal : ideal))
        : 0;
      const novaQtd = Math.max(0, Math.round((baseAtual + delta) * 1000) / 1000);
      const atingiuIdeal = ideal > 0 && novaQtd >= ideal - 0.001;
      const atingiuMini = !atingiuIdeal && miniVal > 0 && novaQtd >= miniVal - 0.001;
      const isMini = atingiuMini && !atingiuIdeal;
      await alinhamentoPool.query(
        `INSERT INTO aln_task_checkins (task_id, owner_email, dia, minutos, mini, qtd_feita)
         VALUES ($1, $2, $3, $4, $5, $6)
         ON CONFLICT (task_id, dia) DO UPDATE SET minutos = EXCLUDED.minutos, mini = EXCLUDED.mini, qtd_feita = EXCLUDED.qtd_feita`,
        [task.id, email, today, 0, isMini, novaQtd]
      );
      const mlTotal = un === 'L' ? Math.round(novaQtd * 1000) : Math.round(novaQtd);
      return {
        ok: true,
        id: task.id,
        titulo: task.titulo,
        feitaHoje: atingiuIdeal || atingiuMini,
        miniHoje: isMini,
        qtdHoje: novaQtd,
        mlHoje: mlTotal,
        mensagem: `💧 +${ml}ml registrados! Total hoje: ${mlTotal}ml`,
      };
    }

    const mini = modo === 'mini';
    const minutos = mini ? task.versao_mini || 0 : task.minutos || 0;
    const qtdFeita = un !== 'min' ? (mini ? (miniVal || ideal) : ideal) : null;
    await alinhamentoPool.query(
      `INSERT INTO aln_task_checkins (task_id, owner_email, dia, minutos, mini, qtd_feita)
       VALUES ($1, $2, $3, $4, $5, $6)
       ON CONFLICT (task_id, dia) DO UPDATE SET minutos = EXCLUDED.minutos, mini = EXCLUDED.mini, qtd_feita = EXCLUDED.qtd_feita`,
      [task.id, email, today, minutos, mini, qtdFeita]
    );
    return {
      ok: true,
      id: task.id,
      titulo: task.titulo,
      feitaHoje: true,
      miniHoje: mini,
      qtdHoje: qtdFeita ?? minutos,
      mensagem: `${mini ? '½ Versão mini' : '✅ Completo'}: ${task.titulo} marcado hoje!`,
    };
  },

  // Vence (feito = true) ou desfaz a tarefa hoje. Diária → check-in do dia; única → feita_em.
  'alinhamento:marcarHoje': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const res = await alinhamentoPool.query(
      'SELECT id, diaria, minutos, versao_mini, unidade_habito, qtd_ideal::float8 AS qtd_ideal, qtd_mini::float8 AS qtd_mini, recompensa FROM aln_tasks WHERE id = $1 AND owner_email = $2 LIMIT 1',
      [args.taskId, owner]
    );
    const task = res.rows[0];
    if (!task) throw httpError('Tarefa não encontrada.', 404);
    const feito = args.feito !== false;
    if (task.diaria) {
      if (feito) {
        const un = task.unidade_habito || 'min';
        const ideal = Number(task.qtd_ideal ?? task.minutos ?? 0) || 0;
        const miniVal = Number(task.qtd_mini ?? task.versao_mini ?? 0) || 0;
        if (args.addMl != null || args.addQtd != null) {
          const ckAtual = await alinhamentoPool.query(
            'SELECT mini, qtd_feita::float8 AS qtd_feita FROM aln_task_checkins WHERE task_id = $1 AND dia = $2 LIMIT 1',
            [task.id, today]
          );
          const rowAtual = ckAtual.rows[0];
          const ml = Number(args.addMl || 0);
          const delta = args.addMl != null
            ? (un === 'L' ? ml / 1000 : un === 'ml' ? ml : ml / 1000)
            : Number(args.addQtd || 0);
          const baseAtual = rowAtual
            ? (rowAtual.qtd_feita != null ? Number(rowAtual.qtd_feita) : (rowAtual.mini ? miniVal : ideal))
            : 0;
          const novaQtd = Math.max(0, Math.round((baseAtual + delta) * 1000) / 1000);
          const atingiuIdeal = ideal > 0 && novaQtd >= ideal - 0.001;
          const atingiuMini = !atingiuIdeal && miniVal > 0 && novaQtd >= miniVal - 0.001;
          const isMini = atingiuMini && !atingiuIdeal;
          await alinhamentoPool.query(
            `INSERT INTO aln_task_checkins (task_id, owner_email, dia, minutos, mini, qtd_feita)
             VALUES ($1, $2, $3, $4, $5, $6)
             ON CONFLICT (task_id, dia) DO UPDATE SET minutos = EXCLUDED.minutos, mini = EXCLUDED.mini, qtd_feita = EXCLUDED.qtd_feita`,
            [task.id, owner, today, 0, isMini, novaQtd]
          );
          return { success: true, qtdHoje: novaQtd, recompensa: atingiuIdeal ? (task.recompensa || null) : null };
        }
        // modo 'mini' registra a versão mínima; minutos explícitos sobrescrevem o padrão.
        const mini = args.modo === 'mini';
        const padrao = mini ? task.versao_mini || 0 : task.minutos || 0;
        const minutos = args.minutos != null ? Math.max(0, Math.round(Number(args.minutos) || 0)) : padrao;
        const qtdFeita = un !== 'min' ? (mini ? (miniVal || ideal) : ideal) : null;
        await alinhamentoPool.query(
          `INSERT INTO aln_task_checkins (task_id, owner_email, dia, minutos, mini, qtd_feita) VALUES ($1, $2, $3, $4, $5, $6)
           ON CONFLICT (task_id, dia) DO UPDATE SET minutos = EXCLUDED.minutos, mini = EXCLUDED.mini, qtd_feita = EXCLUDED.qtd_feita`,
          [task.id, owner, today, minutos, mini, qtdFeita]
        );
        // 4º estágio do hábito: a recompensa aparece logo após o check (o cérebro lembra do que satisfaz).
        if (task.recompensa) return { success: true, recompensa: task.recompensa };
      } else {
        await alinhamentoPool.query('DELETE FROM aln_task_checkins WHERE task_id = $1 AND dia = $2', [task.id, today]);
      }
    } else {
      await alinhamentoPool.query(
        `UPDATE aln_tasks SET feita_em = $1,
           status = CASE WHEN $2 THEN 'feito' WHEN status = 'feito' THEN 'a_fazer' ELSE status END WHERE id = $3`,
        [feito ? today : null, feito, task.id]
      );
      if (feito) await gerarRecorrencia(owner, task.id);
    }
    return { success: true };
  },

  'alinhamento:removeRegistro': async (req, args) => {
    const owner = await requireOwner(req);
    const spec = getSpec(args.tipo);
    const res = await alinhamentoPool.query(
      `DELETE FROM ${spec.table} WHERE id = $1 AND owner_email = $2 RETURNING id`,
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Registro não encontrado.', 404);
    if (args.tipo === 'meta') await recalcularMetas(owner);
    return { success: true };
  },
};
