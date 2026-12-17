import { requireOwner } from './alinhamento_routes.js';
import { alinhamentoMutations } from './alinhamento_routes.js';
import { alinhamentoPilarMutations } from './alinhamento_pilar_routes.js';
import { alinhamentoIdentidadeMutations } from './alinhamento_identidade_routes.js';
import { alinhamentoMetasPlannerMutations } from './alinhamento_metas_planner_routes.js';
import { alinhamentoTiposMetaMutations } from './alinhamento_tipos_meta_routes.js';
import { alinhamentoAcaoMutations } from './alinhamento_acao_routes.js';
import { alinhamentoValoresMutations } from './alinhamento_valores_routes.js';
import { alinhamentoProjetoMutations } from './alinhamento_projeto_routes.js';
import { cerebroMutations } from './cerebro_routes.js';
import { cerebroAcervoMutations } from './cerebro_acervo_routes.js';
import { cerebroConhecimentoMutations } from './cerebro_conhecimento_routes.js';
import { memoryQueries, memoryMutations } from './triforce_memory_routes.js';
import { mentorStorage, mentorBudget, mentorService } from '../mentor/runtime.js';
import { buildHolisticSnapshot } from '../mentor/context.js';
import { alinhamentoPool } from '../db_alinhamento.js';
import { cerebroPool } from '../db_cerebro.js';
import { financeiroPool } from '../db_financeiro.js';
import { pool } from '../db.js';
import { barberPool } from '../db_barber.js';
import { grillPool } from '../db_grill.js';
import { autoPool } from '../db_auto.js';
import { financeiroQueries, financeiroMutations } from './financeiro_routes.js';
import { businessDataProjection, dataService } from '../infrastructure/data/runtime.js';
import { createInfraActions } from '../mentor/infra-actions.js';
import { infraRoute } from '../mentor/infra-context.js';

const owned = operation => async (req, args = {}) => {
    const owner = await requireOwner(req); await mentorStorage.ready(); return operation(owner, args, req);
};

const infraActions = createInfraActions(alinhamentoPool);

const executeMentorActions = async (req, owner, actions = [], { infraKey = null } = {}) => {
    const results = [];
    for (const act of actions) {
        const t = String(act?.type || '').trim();
        const p = act?.payload || {};
        try {
            if (t.startsWith('infra_')) {
                // Só o Jarvis travado numa infra executa ações dela (infraKey vem do servidor, já validado).
                if (!infraKey) continue;
                if (t === 'infra_criar_tarefa' && p.titulo) {
                    const tag = `#${infraKey.replace(/-/g, '')}`;
                    const titulo = String(p.titulo).trim();
                    await alinhamentoMutations['alinhamento:addRegistro'](req, { tipo: 'tarefa', data: { titulo: titulo.includes(tag) ? titulo : `${titulo} ${tag}`, diaria: false, vital: Boolean(p.vital), top3: false, prioridade: p.prioridade || 'media', dataPrevista: p.dataPrevista || null, horario: null, tempoEsperado: Number(p.tempoEsperado) || null, primeiroPasso: p.primeiroPasso || null } });
                    results.push({ type: t, label: `✅ Tarefa da infra criada: ${titulo}`, route: `${infraRoute(infraKey)}/tarefas`, title: titulo });
                    continue;
                }
                const done = await infraActions.run(owner, infraKey, t, p);
                if (done) results.push(done);
                continue;
            }
            if (t === 'criar_livro' && p.titulo) {
                const titulo = String(p.titulo).trim();
                const existing = (await cerebroPool.query(
                    'SELECT id FROM cer_livros WHERE owner_email = $1 AND LOWER(titulo) = LOWER($2) LIMIT 1',
                    [owner, titulo]
                ).catch(() => ({ rows: [] }))).rows[0];
                if (!existing) {
                    const validStatus = ['quero_ler', 'lendo', 'pausado', 'lido', 'abandonado'];
                    const status = validStatus.includes(p.status) ? p.status : 'quero_ler';
                    await cerebroMutations['cerebro:createLivro'](req, {
                        titulo,
                        autor: p.autor ? String(p.autor).trim() : null,
                        camadaAprendizado: p.camadaAprendizado || p.categoria || 'Estratégia',
                        status,
                        favorito: Boolean(p.favorito),
                        totalPaginas: Number(p.totalPaginas) || null,
                        paginasLidas: Number(p.paginasLidas) || 0,
                        topicos: Array.isArray(p.topicos) ? p.topicos : [],
                        habilidades: Array.isArray(p.habilidades) ? p.habilidades : [],
                    });
                }
                results.push({ type: t, label: `📚 Livro na Biblioteca: ${titulo}`, route: '/cerebro/biblioteca', title: titulo });
            } else if (t === 'criar_tarefa' && p.titulo) {
                await alinhamentoMutations['alinhamento:addRegistro'](req, { tipo: 'tarefa', identityId: p.identityId || null, data: { titulo: String(p.titulo), diaria: false, vital: Boolean(p.vital), top3: Boolean(p.top3), prioridade: p.prioridade || 'alta', dataPrevista: p.dataPrevista || null, horario: p.horario || null, tempoEsperado: Number(p.tempoEsperado) || null, primeiroPasso: p.primeiroPasso || null, pillarId: p.pillarId || null, goalId: p.goalId || null, projectId: p.projectId || null } });
                results.push({ type: t, label: `✅ Tarefa criada: ${p.titulo}`, route: '/alinhamento/tarefas', title: p.titulo });
            } else if (t === 'concluir_tarefa' && p.taskId) {
                await alinhamentoMutations['alinhamento:marcarHoje'](req, { taskId: p.taskId, feito: true, modo: p.mini ? 'mini' : undefined });
                results.push({ type: t, label: '⚔️ Batalha marcada como concluída hoje', route: '/alinhamento/acao' });
            } else if (t === 'criar_habito' && p.titulo) {
                const un = p.unidadeHabito || 'min';
                const porTempo = un === 'min';
                const ideal = Number(p.qtdIdeal ?? p.minutos ?? 15) || 15;
                const mini = p.qtdMini != null ? Number(p.qtdMini) : (p.versaoMini != null ? Number(p.versaoMini) : null);
                await alinhamentoMutations['alinhamento:addRegistro'](req, { tipo: 'tarefa', identityId: p.identityId || null, data: { titulo: String(p.titulo), diaria: true, ativo: true, vital: Boolean(p.vital), mauHabito: Boolean(p.mauHabito), unidadeHabito: un, qtdIdeal: ideal, qtdMini: mini, minutos: porTempo ? Math.round(ideal) : 0, versaoMini: mini != null ? Math.round(mini) : null, bloco: p.bloco || 'manha', horario: p.horario || null, diasFixos: p.diasFixos || null, frequenciaSemanal: Number(p.frequenciaSemanal) || 7, gatilho: p.gatilho || null, desejo: p.desejo || null, recompensa: p.recompensa || null, pillarId: p.pillarId || null, goalId: p.goalId || null } });
                results.push({ type: t, label: `💪 Hábito criado: ${p.titulo} (${ideal} ${un})`, route: '/alinhamento/habitos', title: p.titulo });
            } else if (t === 'criar_meta_anual' && p.titulo) {
                const created = await alinhamentoMetasPlannerMutations['alinhamento:criarMetaAnual'](req, { titulo: p.titulo, unidade: p.unidade || '', realista: p.realista ?? 100, dificil: p.dificil ?? 150, audacioso: p.audacioso ?? 200, dataAlvo: p.dataAlvo || '2027-12-31', categoriaId: p.pillarId || p.categoriaId || null });
                if (created?.id && p.tipoMeta) {
                    await alinhamentoTiposMetaMutations['alinhamento:configurarTipoMeta'](req, { id: created.id, tipo: p.tipoMeta, fonte: p.fonte || 'manual', apoiaId: p.apoiaId || null }).catch(() => { });
                }
                results.push({ type: t, label: `🎯 Meta anual criada: ${p.titulo}`, route: '/alinhamento/metas-planner', title: p.titulo });
            } else if (t === 'registrar_avanco_meta' && p.id) {
                await alinhamentoMetasPlannerMutations['alinhamento:registrarAvancoMeta'](req, { id: p.id, valor: p.valor ?? 1 });
                results.push({ type: t, label: `📈 Avanço registrado na meta (+${p.valor ?? 1})`, route: '/alinhamento/metas-planner' });
            } else if (t === 'criar_pilar' && (p.titulo || p.nome)) {
                await alinhamentoPilarMutations['alinhamento:createPilar'](req, { titulo: p.titulo || p.nome, icone: p.icone || '🏛️', motivacao: p.motivacao || null, porque: p.porque || null, metaSemanalMin: p.metaSemanalMin || null });
                results.push({ type: t, label: `🏛️ Pilar criado: ${p.titulo || p.nome}`, route: '/alinhamento/pilares', title: p.titulo || p.nome });
            } else if (t === 'criar_identidade' && p.titulo) {
                await alinhamentoIdentidadeMutations['alinhamento:createIdentidade'](req, { titulo: p.titulo, icone: p.icone || '🧬', descricao: p.descricao || null });
                results.push({ type: t, label: `🧬 ID Pessoal criado: ${p.titulo}`, route: '/alinhamento/ids', title: p.titulo });
            } else if (t === 'criar_visao' && p.titulo) {
                await alinhamentoMutations['alinhamento:addRegistro'](req, { tipo: 'visao', identityId: p.identityId || null, data: { titulo: p.titulo, icone: p.icone || '✨', tipo: p.tipo || 'sonho', descricao: p.descricao || null, pillarId: p.pillarId || null, ativa: true } });
                results.push({ type: t, label: `✨ Visão/Sonho criado: ${p.titulo}`, route: '/alinhamento/visoes', title: p.titulo });
            } else if (t === 'criar_projeto' && p.titulo) {
                await alinhamentoProjetoMutations['alinhamento:salvarProjeto'](req, { titulo: p.titulo, icone: p.icone || '🚀', descricao: p.descricao || null, foco: Boolean(p.foco), pillarId: p.pillarId || null, goalId: p.goalId || null });
                results.push({ type: t, label: `🚀 Plano de Ação criado: ${p.titulo}`, route: '/alinhamento/planner', title: p.titulo });
            } else if (t === 'salvar_governantes') {
                await alinhamentoValoresMutations['alinhamento:salvarGovernantes'](req, p);
                results.push({ type: t, label: '🧭 Ideias Governantes atualizadas', route: '/alinhamento/governantes' });
            } else if (t === 'criar_valor' && p.nome) {
                await alinhamentoValoresMutations['alinhamento:salvarValor'](req, { nome: p.nome, porque: p.porque || null, grupo: p.grupo || 'liberdade', icone: p.icone || '💎', topo: Boolean(p.topo) });
                results.push({ type: t, label: `💎 Valor cadastrado: ${p.nome}`, route: '/alinhamento/governantes', title: p.nome });
            } else if (t === 'criar_traco' && p.nome) {
                await alinhamentoValoresMutations['alinhamento:salvarTraco'](req, { nome: p.nome, descricao: p.descricao || null });
                results.push({ type: t, label: `🧬 Traço de Caráter criado: ${p.nome}`, route: '/alinhamento/governantes', title: p.nome });
            } else if (t === 'criar_motivacao' && p.frase) {
                await alinhamentoValoresMutations['alinhamento:salvarMotivacao'](req, { frase: p.frase, palavraChave: p.palavraChave || null });
                results.push({ type: t, label: `⚔️ Motivação Central criada`, route: '/alinhamento/governantes', title: p.frase });
            } else if (t === 'criar_dharma' && p.decisao) {
                await alinhamentoValoresMutations['alinhamento:salvarDharma'](req, { decisao: p.decisao, reacao: p.reacao || null, sentimento: p.sentimento || null, resultado: p.resultado || null });
                results.push({ type: t, label: `☯️ Decisão adicionada ao Dharma Code`, route: '/alinhamento/governantes' });
            } else if (t === 'checkin_matinal') {
                await alinhamentoAcaoMutations['alinhamento:salvarExecucaoDia'](req, p);
                results.push({ type: t, label: '☀️ Check-in Matinal salvo no Dia de Hoje', route: '/alinhamento/dia' });
            } else if (t === 'criar_habilidade' && p.nome) {
                await alinhamentoMutations['alinhamento:addRegistro'](req, { tipo: 'habilidade', data: { nome: p.nome, tipoHabilidade: p.tipoHabilidade || 'hard', importancia: p.importancia || 'alta', proposito: p.proposito || null, pillarId: p.pillarId || null, goalId: p.goalId || null, status: 'ativa' } });
                results.push({ type: t, label: `🧠 Habilidade criada: ${p.nome}`, route: '/alinhamento/habilidades', title: p.nome });
            } else if (t === 'criar_nota_cerebro' && (p.texto || p.titulo)) {
                await cerebroAcervoMutations['cerebro:salvarInsight'](req, { titulo: p.titulo || 'Nota do Mentor Supremo', texto: p.texto || p.titulo, topicos: Array.isArray(p.tags) ? p.tags : ['insight'] });
                results.push({ type: t, label: `📝 Nota salva no Segundo Cérebro: ${p.titulo || 'Insight'}`, route: '/alinhamento/cerebro' });
            } else if (t === 'salvar_fonte' && (p.nome || p.id)) {
                const saved = await cerebroConhecimentoMutations['cerebro:salvarFonte'](req, p);
                results.push({ type: t, label: `✨ Fonte salva: ${p.nome || 'Atualizada'}`, route: `/cerebro/fontes/${saved.id}`, title: p.nome });
            } else if (t === 'revisar_fonte' && p.id) {
                await cerebroConhecimentoMutations['cerebro:revisarFonte'](req, p);
                results.push({ type: t, label: '🟢 Revisão da fonte registrada', route: `/cerebro/fontes/${p.id}` });
            } else if (t === 'excluir_fonte' && p.id) {
                await cerebroConhecimentoMutations['cerebro:excluirFonte'](req, p);
                results.push({ type: t, label: '🗑️ Fonte excluída', route: '/cerebro/fontes' });
            } else if (t === 'sincronizar_youtube_fonte' && p.fonteId) {
                await cerebroConhecimentoMutations['cerebro:sincronizarYoutubeFonte'](req, p);
                results.push({ type: t, label: '🔄 Canal do YouTube sincronizado', route: `/cerebro/fontes/${p.fonteId}` });
            } else if (t === 'marcar_video_fonte_visto' && (p.id || p.fonteId)) {
                await cerebroConhecimentoMutations['cerebro:marcarVideoVisto'](req, p);
                results.push({ type: t, label: p.todos ? '✅ Vídeos marcados como vistos' : '✅ Status do vídeo atualizado', route: p.fonteId ? `/cerebro/fontes/${p.fonteId}` : '/cerebro/fontes' });
            } else if (t === 'salvar_notas_video_fonte' && p.id) {
                await cerebroConhecimentoMutations['cerebro:salvarNotasVideo'](req, p);
                results.push({ type: t, label: '📝 Anotações do vídeo salvas', route: '/cerebro/fontes' });
            } else if (t === 'sugerir_melhoria_app' && (p.titulo || p.descricao)) {
                const appName = String(p.app || 'Triforce').trim().slice(0, 60);
                const titulo = String(p.titulo || `Melhoria para ${appName}`).trim().slice(0, 200);
                const texto = [p.descricao || p.titulo, p.impacto ? `\nImpacto esperado: ${p.impacto}` : ''].filter(Boolean).join('\n');
                await cerebroAcervoMutations['cerebro:salvarInsight'](req, {
                    titulo: `[${appName}] ${titulo}`,
                    texto,
                    categoria: appName,
                    tipo: 'melhoria',
                    status: 'novo',
                    kpi: p.impacto ? String(p.impacto).slice(0, 500) : null,
                    topicos: ['melhoria', appName.toLowerCase().replace(/\s+/g, '-')],
                });
                results.push({ type: t, label: `💡 Melhoria registrada (${appName}): ${titulo}`, route: '/alinhamento/cerebro', title: titulo });
            } else if (t === 'criar_saida' && p.descricao && p.valorMensal != null) {
                const today = new Intl.DateTimeFormat('sv-SE', { timeZone: 'America/Sao_Paulo' }).format(new Date());
                let categoriaId = p.categoriaId || null;
                let subcategoriaId = p.subcategoriaId || null;
                if (!categoriaId && p.categoria) {
                    const cat = (await financeiroPool.query('SELECT id FROM fin_categorias WHERE owner_email=$1 AND LOWER(nome)=LOWER($2) LIMIT 1', [owner, String(p.categoria).trim()]).catch(() => ({ rows: [] }))).rows[0];
                    if (cat) categoriaId = cat.id;
                }
                if (!subcategoriaId && p.subcategoria) {
                    const sub = (await financeiroPool.query('SELECT id FROM fin_subcategorias WHERE owner_email=$1 AND LOWER(nome)=LOWER($2) LIMIT 1', [owner, String(p.subcategoria).trim()]).catch(() => ({ rows: [] }))).rows[0];
                    if (sub) subcategoriaId = sub.id;
                }
                await financeiroMutations['financeiro:createSaida'](req, {
                    descricao: String(p.descricao).trim(),
                    valorMensal: Number(p.valorMensal),
                    categoria: p.categoria || 'Outros',
                    categoriaId,
                    subcategoria: p.subcategoria || null,
                    subcategoriaId,
                    dataVencimento: /^\d{4}-\d{2}-\d{2}$/.test(String(p.dataVencimento || '')) ? p.dataVencimento : today,
                    recorrencia: p.recorrencia || 'unica',
                    parcelado: Boolean(p.parcelado),
                    totalParcelas: p.parcelado ? (Number(p.totalParcelas) || 1) : null,
                    formaPagamento: p.formaPagamento || 'pix',
                    lifestyleAtual: p.lifestyleAtual || 'essencial',
                    pagoEsteMes: Boolean(p.pagoEsteMes),
                    pagoEm: p.pagoEm || today,
                    observacoes: p.observacoes || null,
                });
                results.push({ type: t, label: `💸 Saída registrada: ${p.descricao} (R$ ${Number(p.valorMensal).toFixed(2)})`, route: '/alinhamento/contas-saidas', title: p.descricao });
            } else if (t === 'pagar_saida' && p.id) {
                await financeiroMutations['financeiro:registrarPagamento'](req, {
                    id: p.id,
                    valor: p.valor != null ? Number(p.valor) : null,
                    pagoEm: p.pagoEm || null,
                    contaId: p.contaId || null,
                    contaNome: p.contaNome || null,
                    formaPagamento: p.formaPagamento || null,
                    observacao: p.observacao || 'Pago via Mentor Supremo Triforce',
                });
                results.push({ type: t, label: `✅ Pagamento registrado na saída`, route: '/alinhamento/contas-saidas' });
            } else if (t === 'criar_entrada' && p.descricao && p.valor != null) {
                const today = new Intl.DateTimeFormat('sv-SE', { timeZone: 'America/Sao_Paulo' }).format(new Date());
                await financeiroMutations['financeiro:createEntrada'](req, {
                    descricao: String(p.descricao).trim(),
                    valor: Number(p.valor),
                    categoria: p.categoria || 'Outros',
                    subcategoria: p.subcategoria || null,
                    data: /^\d{4}-\d{2}-\d{2}$/.test(String(p.data || '')) ? p.data : today,
                    recebido: p.recebido !== false,
                    recorrencia: p.recorrencia || 'unica',
                    formaPagamento: p.formaPagamento || 'pix',
                    observacoes: p.observacoes || null,
                });
                results.push({ type: t, label: `💰 Entrada registrada: ${p.descricao} (R$ ${Number(p.valor).toFixed(2)})`, route: '/alinhamento/entradas', title: p.descricao });
            } else if (t === 'criar_planejamento' && p.desejoPrincipal) {
                await financeiroMutations['financeiro:savePlanejamento'](req, {
                    desejoPrincipal: String(p.desejoPrincipal).trim(),
                    valor: Number(p.valor) || 0,
                    totalEconomizado: Number(p.totalEconomizado) || 0,
                    investimento: Number(p.investimento) || 0,
                    totalParcelas: Number(p.totalParcelas) || 1,
                    prioridade: p.prioridade || 'media',
                    tipo: p.tipo || 'compra',
                    expectativa: p.expectativa || null,
                    objetivo: p.objetivo || null,
                    observacoes: p.observacoes || null,
                });
                results.push({ type: t, label: `🎯 Planejamento criado: ${p.desejoPrincipal}`, route: '/alinhamento/planejamento', title: p.desejoPrincipal });
            } else if (t === 'ajustar_saldo_conta' && p.id && p.saldo != null) {
                await financeiroMutations['financeiro:ajustarSaldoConta'](req, { id: p.id, saldo: Number(p.saldo) });
                results.push({ type: t, label: `🏦 Saldo da conta ajustado para R$ ${Number(p.saldo).toFixed(2)}`, route: '/alinhamento/contas' });
            } else if (t === 'aportar_planejamento' && p.id && p.valor != null) {
                await financeiroMutations['financeiro:adicionarAportePlanejamento'](req, { id: p.id, valor: Number(p.valor) });
                results.push({ type: t, label: `🎯 Aporte de R$ ${Number(p.valor).toFixed(2)} adicionado ao planejamento`, route: '/alinhamento/planejamento' });
            } else if (t === 'criar_investimento' && p.descricao && p.valor != null) {
                const today = new Intl.DateTimeFormat('sv-SE', { timeZone: 'America/Sao_Paulo' }).format(new Date());
                await financeiroMutations['financeiro:createInvestimento'](req, {
                    descricao: String(p.descricao).trim(),
                    valor: Number(p.valor),
                    categoria: p.categoria || 'Investimentos',
                    subcategoria: p.subcategoria || 'Meta',
                    instituicao: p.instituicao || null,
                    recorrencia: p.recorrencia || 'unica',
                    data: /^\d{4}-\d{2}-\d{2}$/.test(String(p.data || '')) ? p.data : today,
                    observacoes: p.observacoes || null,
                });
                results.push({ type: t, label: `📈 Investimento registrado: ${p.descricao} (R$ ${Number(p.valor).toFixed(2)})`, route: '/alinhamento/investimentos', title: p.descricao });
            } else if (t === 'editar_saida' && p.id) {
                await financeiroMutations['financeiro:updateSaida'](req, p);
                results.push({ type: t, label: `✏️ Saída atualizada`, route: '/alinhamento/contas-saidas' });
            } else if (t === 'concluir_habito' && (p.taskId || p.id)) {
                await alinhamentoMutations['alinhamento:marcarHoje'](req, { taskId: p.taskId || p.id, feito: p.feito !== false, modo: p.mini ? 'mini' : undefined });
                results.push({ type: t, label: `💪 Hábito marcado hoje`, route: '/alinhamento/habitos' });
            } else if (t === 'salvar_memoria' && (p.title || p.body)) {
                const validCats = ['contexto', 'regra_negocio', 'decisao', 'preferencia', 'aprendizado', 'estrategia', 'tecnico'];
                const catMap = { meta: 'estrategia', negocio: 'regra_negocio', tecnologia: 'tecnico' };
                const rawCat = String(p.category || 'contexto').toLowerCase().trim();
                const category = validCats.includes(rawCat) ? rawCat : (catMap[rawCat] || 'contexto');
                const validScopes = ['geral', 'business', 'financeiro', 'metas', 'execucao', 'conhecimento', 'bemestar', 'revisao'];
                const rawScope = String(p.scope || 'geral').toLowerCase().trim();
                const scope = validScopes.includes(rawScope) ? rawScope : 'geral';
                const validPrio = ['critical', 'high', 'normal', 'low'];
                const rawPrio = String(p.priority || 'high').toLowerCase().trim();
                const priority = validPrio.includes(rawPrio) ? rawPrio : 'high';
                const title = String(p.title || 'Memória Estratégica').trim().slice(0, 160);
                const body = String(p.body || p.title).trim().slice(0, 6000);
                const tags = Array.isArray(p.tags) ? p.tags.map(x => String(x).trim().slice(0, 40)).filter(Boolean).slice(0, 10) : ['mentor-autonomo'];
                const existing = (await alinhamentoPool.query(
                    'SELECT id, revision FROM tri_memory_entries WHERE owner_email = $1 AND LOWER(title) = LOWER($2) LIMIT 1',
                    [owner, title]
                ).catch(() => ({ rows: [] }))).rows[0];
                await memoryMutations['ai:triforceMemorySave'](req, {
                    ...(existing ? { id: existing.id, revision: Number(existing.revision) || 0 } : { revision: 0 }),
                    title,
                    body,
                    category,
                    scope,
                    priority,
                    tags,
                    source: 'Guardado autonomamente pelo Mentor Supremo Triforce',
                    use_in_mentor: true,
                });
                results.push({ type: t, label: `🧠 Memória guardada: ${title}`, route: '/alinhamento/memoria', title });
            } else if (t === 'criar_biosite' && p.title) {
                const title = String(p.title).trim().toUpperCase().slice(0, 160);
                const rawSlug = String(p.slug || p.title).normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/[^a-z0-9-]+/g, '-').replace(/^-+|-+$/g, '').slice(0, 80);
                const slug = rawSlug || `bio-${Date.now()}`;
                const theme = {
                    bg: p.bgHex || '#09090B',
                    accent: p.accentHex || '#8B5CF6',
                    cardStyle: 'glass',
                    ...(p.storyBody ? { storyEnabled: true, storyEyebrow: 'CONHEÇA NOSSA HISTÓRIA', storyTitle: p.storyTitle || title, storyBody: String(p.storyBody) } : {}),
                };
                const blocks = [];
                if (p.whatsapp) {
                    const digits = String(p.whatsapp).replace(/\D/g, '');
                    const wa = digits.startsWith('55') ? digits : `55${digits}`;
                    if (digits) blocks.push({ id: `b_${Date.now()}_wa`, type: 'whatsapp', title: 'WhatsApp', value: digits, url: `https://wa.me/${wa}`, enabled: true });
                }
                if (p.instagram) {
                    const clean = String(p.instagram).replace('@', '').trim();
                    if (clean) blocks.push({ id: `b_${Date.now()}_ig`, type: 'instagram', title: `@${clean}`, value: clean, url: `https://instagram.com/${clean}`, enabled: true });
                }
                await pool.query(
                    `INSERT INTO bioflow_sites (owner_email, slug, title, subtitle, bio, template, theme_json, blocks_json, active)
                     VALUES ($1, $2, $3, $4, $5, $6, $7, $8, TRUE)`,
                    [owner, slug, title, p.subtitle || null, p.bio || null, p.template || 'comercio', JSON.stringify(theme), JSON.stringify(blocks)]
                );
                results.push({ type: t, label: `🌐 BioSite criado: ${title} (/bio/${slug})`, route: '/alinhamento/operacao/plataformas/bioflow', title });
            } else if (t === 'atualizar_historia_biosite' && (p.siteId || p.slug) && (p.storyBody || p.storyTitle)) {
                const where = p.siteId ? 'id = $1' : 'slug = $1';
                const val = p.siteId || String(p.slug).toLowerCase().trim();
                const found = (await pool.query(`SELECT id, title, theme_json FROM bioflow_sites WHERE ${where} LIMIT 1`, [val])).rows[0];
                if (found) {
                    const theme = { ...(found.theme_json || {}) };
                    theme.storyEnabled = p.storyEnabled !== false;
                    if (p.storyEyebrow) theme.storyEyebrow = String(p.storyEyebrow);
                    if (p.storyTitle) theme.storyTitle = String(p.storyTitle);
                    if (p.storyBody) theme.storyBody = String(p.storyBody);
                    if (p.storyQuote) theme.storyQuote = String(p.storyQuote);
                    if (p.storyFoundingYear) theme.storyFoundingYear = String(p.storyFoundingYear);
                    if (p.storyFounderName) theme.storyFounderName = String(p.storyFounderName);
                    if (Array.isArray(p.storyMilestones)) theme.storyMilestones = p.storyMilestones;
                    await pool.query('UPDATE bioflow_sites SET theme_json = $2, updated_at = NOW() WHERE id = $1', [found.id, JSON.stringify(theme)]);
                    results.push({ type: t, label: `📖 História atualizada no BioSite: ${found.title}`, route: '/alinhamento/operacao/plataformas/bioflow', title: found.title });
                }
            } else if (t === 'adicionar_bloco_biosite' && (p.siteId || p.slug) && p.title) {
                const where = p.siteId ? 'id = $1' : 'slug = $1';
                const val = p.siteId || String(p.slug).toLowerCase().trim();
                const found = (await pool.query(`SELECT id, title, blocks_json FROM bioflow_sites WHERE ${where} LIMIT 1`, [val])).rows[0];
                if (found) {
                    const blocks = Array.isArray(found.blocks_json) ? [...found.blocks_json] : [];
                    blocks.push({
                        id: `b_${Date.now()}`,
                        type: p.type || 'link',
                        title: String(p.title).trim(),
                        ...(p.subtitle ? { subtitle: String(p.subtitle).trim() } : {}),
                        ...(p.value ? { value: String(p.value).trim() } : {}),
                        ...(p.url ? { url: String(p.url).trim() } : {}),
                        enabled: true,
                    });
                    await pool.query('UPDATE bioflow_sites SET blocks_json = $2, updated_at = NOW() WHERE id = $1', [found.id, JSON.stringify(blocks)]);
                    results.push({ type: t, label: `🔗 Bloco "${p.title}" adicionado em ${found.title}`, route: '/alinhamento/operacao/plataformas/bioflow', title: p.title });
                }
            } else if (t === 'gerar_plaquinhas_bioflow') {
                const qty = Math.max(1, Math.min(20, Number(p.quantity) || 1));
                const prefix = String(p.prefix || 'BF').toUpperCase().replace(/[^A-Z0-9]/g, '').slice(0, 6) || 'BF';
                const createdCodes = [];
                for (let i = 0; i < qty; i++) {
                    const rand = Math.random().toString(36).substring(2, 7).toUpperCase();
                    const code = `${prefix}${rand}`;
                    await pool.query(
                        `INSERT INTO bioflow_tags (code, label, owner_email, site_id, status)
                         VALUES ($1, $2, $3, $4, $5) ON CONFLICT (code) DO NOTHING`,
                        [code, p.label || null, owner, p.siteId || null, p.siteId ? 'active' : 'stock']
                    );
                    createdCodes.push(code);
                }
                results.push({ type: t, label: `📡 ${createdCodes.length} plaquinha(s) NFC gerada(s): ${createdCodes.join(', ')}`, route: '/alinhamento/operacao/plataformas/bioflow/plaquinhas' });
            } else if (t === 'criar_cliente_sentinela' && p.name && p.email) {
                const email = String(p.email).trim().toLowerCase();
                const doc = String(p.document || `TEMP-${Date.now()}`).trim();
                await pool.query(
                    `INSERT INTO gt_clients (id, name, document, email, phone, status, notes, created_at, updated_at)
                     VALUES (uuid_generate_v4(), $1, $2, $3, $4, 'active', $5, NOW(), NOW())`,
                    [String(p.name).trim(), doc, email, String(p.phone || ''), String(p.notes || 'Criado via Jarvis')]
                );
                results.push({ type: t, label: `🛰️ Cliente Sentinela criado: ${p.name}`, route: '/alinhamento/operacao/plataformas/sentinela/clientes', title: p.name });
            } else if (t === 'bloquear_veiculo_sentinela' && (p.plate || p.vehicleId)) {
                const where = p.vehicleId ? 'id = $1' : 'UPPER(plate) = UPPER($1)';
                const val = p.vehicleId || String(p.plate).trim();
                const blocked = p.blocked !== false;
                const upd = await pool.query(
                    `UPDATE vehicles SET status = $2 WHERE ${where} RETURNING plate`,
                    [val, blocked ? 'blocked' : 'active']
                );
                if (upd.rows[0]) {
                    results.push({ type: t, label: `🚗 Veículo ${upd.rows[0].plate} marcado como ${blocked ? 'bloqueado' : 'ativo'}`, route: '/alinhamento/operacao/plataformas/sentinela/veiculos' });
                }
            } else if (t === 'criar_servico_agenda' && p.name) {
                const org = p.organizationId
                    ? { id: p.organizationId }
                    : (await barberPool.query('SELECT id FROM organizations ORDER BY created_at ASC LIMIT 1')).rows[0];
                if (org?.id) {
                    await barberPool.query(
                        `INSERT INTO services (id, organization_id, name, description, price_cents, duration_minutes, active, assigned_barbers, created_at)
                         VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, true, $6, NOW())`,
                        [org.id, String(p.name).trim(), p.description || null, Number(p.priceCents) || 0, Number(p.durationMinutes) || 30, []]
                    );
                    results.push({ type: t, label: `✂️ Serviço Agenda OS criado: ${p.name}`, route: '/alinhamento/operacao/plataformas/agendaos', title: p.name });
                }
            } else if (t === 'criar_item_cardapio_grillflow' && p.nome) {
                const org = p.organizationSlug
                    ? { slug: p.organizationSlug }
                    : (await grillPool.query('SELECT slug FROM organizations ORDER BY created_at ASC LIMIT 1')).rows[0];
                if (org?.slug) {
                    await grillPool.query(
                        `INSERT INTO grill_menu_items (id, organization_slug, nome, descricao, preco, categoria, ativo, estoque_atual, estoque_minimo, custo, created_at, updated_at)
                         VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, true, 0, 0, 0, NOW(), NOW())`,
                        [org.slug, String(p.nome).trim(), p.descricao || null, Number(p.preco) || 0, String(p.categoria || 'Geral').trim()]
                    );
                    results.push({ type: t, label: `🔥 Item GrillFlow criado: ${p.nome}`, route: '/alinhamento/operacao/plataformas/grillflow', title: p.nome });
                }
            } else if (t === 'criar_cliente_autoflow' && p.name) {
                const ag = p.agencyId
                    ? { id: p.agencyId }
                    : (await autoPool.query('SELECT id FROM auto_agencies ORDER BY created_at ASC LIMIT 1')).rows[0];
                if (ag?.id) {
                    await autoPool.query(
                        `INSERT INTO auto_clients (agency_id, name, email, phone, cpf, notes) VALUES ($1,$2,$3,$4,$5,$6)`,
                        [ag.id, String(p.name).trim(), p.email || null, p.phone || null, p.cpf || null, p.notes || 'Criado via Jarvis']
                    );
                    results.push({ type: t, label: `🚘 Cliente AutoFlow criado: ${p.name}`, route: '/alinhamento/operacao/plataformas/autoflow', title: p.name });
                }
            } else if (t === 'criar_imovel_corretorlink' && p.title) {
                const ag = p.agencyId
                    ? { id: p.agencyId }
                    : (await pool.query('SELECT id FROM cl_agencies ORDER BY created_at ASC LIMIT 1')).rows[0];
                const slug = String(p.title).normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/[^a-z0-9-]+/g, '-').replace(/^-+|-+$/g, '').slice(0, 120) || `imovel-${Date.now()}`;
                await pool.query(
                    `INSERT INTO cl_properties (agency_id, title, slug, purpose, property_type, status, price, area_m2, bedrooms, bathrooms, parking_spots, neighborhood, city, state, address, description, photo_urls, featured)
                     VALUES ($1,$2,$3,$4,$5,'available',$6,0,$7,1,1,$8,$9,'','','',$10,FALSE)`,
                    [ag?.id || null, String(p.title).trim(), slug, p.purpose || 'sale', p.propertyType || 'apartment', Number(p.price) || 0, Number(p.bedrooms) || 0, p.neighborhood || '', p.city || '', JSON.stringify([])]
                );
                results.push({ type: t, label: `🏠 Imóvel CorretorLink criado: ${p.title}`, route: '/alinhamento/operacao/plataformas/corretorlink', title: p.title });
            }
        } catch (err) {
            console.error('[MentorSupremo] Falha ao executar ação', t, err?.message);
        }
    }
    return results;
};

const extras = async (req, owner, args) => {
    const records = [];
    const mes = args.question?.match(/\b20\d{2}-(?:0[1-9]|1[0-2])\b/)?.[0] || new Intl.DateTimeFormat('sv-SE', { timeZone: 'America/Sao_Paulo' }).format(new Date()).slice(0, 7);
    try {
        const saidas = await financeiroQueries['financeiro:listSaidas'](req, { mes });
        const entradas = await financeiroQueries['financeiro:listEntradas'](req, { mes });
        records.push({ source: 'financeiro:resumo', label: 'Resumo financeiro calculado', route: '/alinhamento/planner-financeiro', data: { mes, saidas: saidas.resumo, entradas: { totalMes: entradas.totalMes, totalRecebido: entradas.totalRecebido, totalPrevisto: entradas.totalPrevisto } } });

        const qFin = (sql, params) => financeiroPool.query(sql, params).then(r => r.rows).catch(() => []);
        const [contasAgg, histPag, histEnt, catMes, proxMeses, patAgg, invAgg, rendAgg, planAgg] = await Promise.all([
            qFin(`SELECT id, nome, tipo, COALESCE(saldo_atual,0)::float8 AS saldo, COALESCE(limite_credito,0)::float8 AS limite, COALESCE(investido,0)::float8 AS investido, ativa FROM fin_contas WHERE owner_email=$1 ORDER BY ativa DESC, nome`, [owner]),
            qFin(`SELECT to_char(competencia, 'YYYY-MM') AS mes, COALESCE(SUM(valor),0)::float8 AS total_pago, COUNT(*)::int AS qtd FROM fin_expense_payments WHERE owner_email=$1 AND competencia >= (date_trunc('month', CURRENT_DATE) - INTERVAL '3 months')::date GROUP BY 1 ORDER BY 1 DESC`, [owner]),
            qFin(`SELECT to_char(data, 'YYYY-MM') AS mes, COALESCE(SUM(valor),0)::float8 AS total_entradas, COALESCE(SUM(CASE WHEN recebido THEN valor ELSE 0 END),0)::float8 AS recebido FROM fin_incomes WHERE owner_email=$1 AND data >= (date_trunc('month', CURRENT_DATE) - INTERVAL '3 months')::date GROUP BY 1 ORDER BY 1 DESC`, [owner]),
            qFin(`SELECT categoria, COALESCE(subcategoria,'Geral') AS subcategoria, COALESCE(lifestyle_atual,'essencial') AS lifestyle, COALESCE(SUM(valor_mensal),0)::float8 AS total, COUNT(*)::int AS qtd FROM fin_expenses WHERE owner_email=$1 AND to_char(COALESCE(proximo_vencimento, data_vencimento), 'YYYY-MM') = $2 GROUP BY 1,2,3 ORDER BY total DESC`, [owner, mes]),
            qFin(`SELECT to_char(m, 'YYYY-MM') AS mes, COALESCE(SUM(e.valor_mensal),0)::float8 AS previsto_comprometido FROM generate_series(date_trunc('month', CURRENT_DATE) + INTERVAL '1 month', date_trunc('month', CURRENT_DATE) + INTERVAL '3 months', INTERVAL '1 month') m LEFT JOIN fin_expenses e ON e.owner_email=$1 AND (e.recorrencia='mensal' OR (e.parcelado=TRUE AND to_char(COALESCE(e.proximo_vencimento, e.data_vencimento), 'YYYY-MM') >= to_char(m, 'YYYY-MM'))) GROUP BY 1 ORDER BY 1`, [owner]),
            qFin(`SELECT COALESCE(SUM(valor),0)::float8 AS total_ativos, COUNT(*)::int AS qtd FROM fin_ativos_caixa WHERE owner_email=$1 AND COALESCE(ativo,TRUE)=TRUE`, [owner]),
            qFin(`SELECT COALESCE(SUM(valor_atual),0)::float8 AS total_investido, COUNT(*)::int AS qtd FROM fin_investments WHERE owner_email=$1`, [owner]),
            qFin(`SELECT COALESCE(SUM(valor_mensal),0)::float8 AS renda_passiva_mensal, COUNT(*)::int AS qtd FROM fin_rendimentos_ativos WHERE owner_email=$1`, [owner]),
            qFin(`SELECT COALESCE(SUM(valor),0)::float8 AS total_planejado, COALESCE(SUM(total_economizado),0)::float8 AS total_economizado, COUNT(*) FILTER (WHERE COALESCE(concluido,FALSE)=FALSE)::int AS em_andamento FROM fin_planejamentos WHERE owner_email=$1`, [owner]),
        ]);
        const saldoTotalContas = Math.round(contasAgg.filter(c => c.ativa !== false).reduce((s, c) => s + c.saldo, 0) * 100) / 100;
        records.push({
            source: 'financeiro:analytics',
            label: 'Analytics Financeiro Multi-Mês (Contas, Categorias, Histórico e Projeção)',
            route: '/alinhamento/relatorios',
            data: {
                mesReferencia: mes,
                saldoTotalContas,
                contas: contasAgg,
                historicoUltimos3Meses: { pagamentos: histPag, entradas: histEnt },
                gastosPorCategoriaMes: catMes,
                projecaoProximos3Meses: proxMeses,
                patrimonio: patAgg[0] || null,
                investimentos: invAgg[0] || null,
                rendimentosAtivos: rendAgg[0] || null,
                planejamentos: planAgg[0] || null,
            },
        });
    } catch { }
    try {
        const connections = await businessDataProjection(owner);
        records.push({ source: 'business:fontes', label: 'Conexões das infraestruturas', route: '/alinhamento/business', data: connections });
        for (const connection of connections.filter(row => ['ready', 'syncing', 'stale'].includes(row.state)).slice(0, 3)) {
            const overview = await dataService.overview(owner, { infrastructure_id: connection.infrastructure_id });
            if (!overview.connection?.authorized) continue;
            records.push({ source: `business:memoria:${connection.id}`, label: `Memória de ${connection.organization_name}`, route: '/alinhamento/business', data: { ct: connection.organization_name, last_sync_at: connection.last_sync_at, counts: overview.counts, memory: overview.memory.slice(0, 5).map(({ title, content, evidence }) => ({ title, content, evidence })) } });
        }
    } catch { }
    try {
        const qSafe = (p, sql, params = []) => p.query(sql, params).then(r => r.rows[0] || {}).catch(() => ({}));
        const [bioAgg, sentInv, grillToday, autoDue, clLeads] = await Promise.all([
            qSafe(pool, "SELECT COUNT(*)::int AS sites, COALESCE(SUM(views_count),0)::int AS views, COALESCE(SUM(clicks_count),0)::int AS clicks FROM bioflow_sites WHERE active=TRUE"),
            qSafe(pool, "SELECT COUNT(*) FILTER (WHERE status='overdue')::int AS faturas_vencidas, COALESCE(SUM(amount) FILTER (WHERE status='overdue'),0)::float8 AS valor_vencido FROM gt_invoices"),
            qSafe(grillPool, "SELECT COUNT(*)::int AS vendas_hoje, COALESCE(SUM(total),0)::float8 AS receita_hoje FROM grill_sales WHERE status='closed' AND created_at::date=CURRENT_DATE"),
            qSafe(autoPool, "SELECT COUNT(*) FILTER (WHERE status='pending' AND due_date<CURRENT_DATE)::int AS parcelas_vencidas FROM auto_vehicle_installments"),
            qSafe(pool, "SELECT COUNT(*)::int AS leads_7d FROM cl_property_leads WHERE created_at>=NOW()-INTERVAL '7 days'"),
        ]);
        records.push({
            source: 'plataformas:briefing_rapido',
            label: 'Pulso Executivo Multi-App (BioFlow, Sentinela, GrillFlow, AutoFlow, CorretorLink)',
            route: '/alinhamento/operacao/plataformas/bioflow',
            data: { bioflow: bioAgg, sentinela: sentInv, grillflowHoje: grillToday, autoflow: autoDue, corretorLink: clLeads },
        });
    } catch { }
    return records;
};

export const mentorQueries = {
    ...memoryQueries,
    'ai:triforceMentorStatus': owned(owner => mentorBudget.status(owner)),
    'ai:triforceMentorAnalytics': owned((owner, args) => mentorBudget.analytics(owner, args?.days)),
    'ai:triforceMentorSessions': owned(owner => mentorStorage.sessions(owner)),
    'ai:triforceMentorMessages': owned((owner, args) => mentorStorage.messages(owner, args)),
    'ai:triforceDossieSupremo': owned(async (owner, args, req) => {
        const snapshot = await buildHolisticSnapshot({ alinhamento: alinhamentoPool, cerebro: cerebroPool, financeiro: financeiroPool }, owner);
        const ext = await extras(req, owner, { question: '' });
        return { at: new Date().toISOString(), camadas: [...snapshot, ...ext] };
    }),
};
export const mentorMutations = {
    ...memoryMutations,
    'ai:triforceMentorCreate': owned((owner, args) => mentorStorage.create(owner, args)),
    'ai:triforceMentorDelete': owned((owner, args) => mentorStorage.remove(owner, args)),
};
export const mentorActions = {
    'ai:triforceMentorAsk': owned((owner, args, req) => mentorService.ask(
        owner,
        args,
        focus => extras(req, owner, { ...args, focus }),
        (actions, ctx) => executeMentorActions(req, owner, actions, ctx),
    )),
};

export const mentorStreamHandler = async (req, res) => {
    let owner;
    try {
        owner = await requireOwner(req);
        await mentorStorage.ready();
    } catch (err) {
        return res.status(err?.statusCode || 401).json({ error: err?.message || 'Não autorizado.' });
    }
    res.setHeader('Content-Type', 'text/event-stream; charset=utf-8');
    res.setHeader('Cache-Control', 'no-cache, no-transform');
    res.setHeader('Connection', 'keep-alive');
    res.flushHeaders?.();
    const send = (payload) => {
        if (!res.writableEnded) res.write(`data: ${JSON.stringify(payload)}\n\n`);
    };
    try {
        const args = req.body || {};
        const result = await mentorService.ask(
            owner,
            args,
            focus => extras(req, owner, { ...args, focus }),
            (actions, ctx) => executeMentorActions(req, owner, actions, ctx),
            (partialText) => send({ type: 'delta', text: partialText }),
        );
        send({ type: 'done', result });
    } catch (err) {
        send({ type: 'error', error: err?.message || 'Erro ao processar resposta do Jarvis.', kind: err?.kind || 'unknown', retryable: err?.retryable !== false });
    } finally {
        if (!res.writableEnded) res.end();
    }
};
