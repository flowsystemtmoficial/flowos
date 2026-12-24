// Handlers das ações que o Jarvis (Mentor Supremo) pode executar. Cada tipo registra:
//   guard(p)         -> payload mínimo para executar (senão a ação é ignorada, como antes)
//   run({req,owner,p,t}) -> resultado {type,label,route,title?} ou null quando nada foi feito
// Para novas ações, adicione uma entrada aqui e o exemplo de payload em mentor/provider.js (o teste de drift confere os dois).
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
import { memoryMutations } from './triforce_memory_routes.js';
import { financeiroMutations } from './financeiro_routes.js';
import { alinhamentoPool } from '../db_alinhamento.js';
import { cerebroPool } from '../db_cerebro.js';
import { financeiroPool } from '../db_financeiro.js';
import { pool } from '../db.js';
import { barberPool } from '../db_barber.js';
import { grillPool } from '../db_grill.js';
import { autoPool } from '../db_auto.js';
import { createInstagramProfileService } from '../business/instagram-profile.js';

const todayBr = () => new Intl.DateTimeFormat('sv-SE', { timeZone: 'America/Sao_Paulo' }).format(new Date());
const isoDate = (value, fallback) => /^\d{4}-\d{2}-\d{2}$/.test(String(value || '')) ? value : fallback;
const slugify = (text, max) => String(text).normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase().replace(/[^a-z0-9-]+/g, '-').replace(/^-+|-+$/g, '').slice(0, max);
const R$ = value => `R$ ${Number(value).toFixed(2)}`;
const BIOFLOW_ROUTE = '/alinhamento/operacao/plataformas/bioflow';

const POSICIONAMENTO_TIPOS = {
    headline: 'Headline',
    promessa: 'Promessa de valor',
    bio: 'Bio',
    pitch: 'Pitch de 1 linha',
    publico: 'Público-alvo',
    diferenciacao: 'Diferenciação',
    narrativa: 'Narrativa / Tom de voz',
    nome: 'Nome e marca',
    decisao: 'Decisão de posicionamento',
};

// Bio sem alvo ou do perfil pessoal também vai para a aba do Instagram; bio de produto, não.
const ALVO_PESSOAL = /^(meu )?(perfil )?(founder[ -]?brand|instagram( pessoal)?|pessoal)?$/i;

export const mentorActionHandlers = {
    criar_livro: {
        guard: p => p.titulo,
        async run({ req, owner, p, t }) {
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
            return { type: t, label: `📚 Livro na Biblioteca: ${titulo}`, route: '/cerebro/biblioteca', title: titulo };
        },
    },
    criar_tarefa: {
        guard: p => p.titulo,
        async run({ req, p, t }) {
            await alinhamentoIdentidadeMutations['alinhamento:addRegistro'](req, { tipo: 'tarefa', identityId: p.identityId || null, data: { titulo: String(p.titulo), diaria: false, vital: Boolean(p.vital), top3: Boolean(p.top3), prioridade: p.prioridade || 'alta', dataPrevista: p.dataPrevista || null, horario: p.horario || null, tempoEsperado: Number(p.tempoEsperado) || null, primeiroPasso: p.primeiroPasso || null, pillarId: p.pillarId || null, goalId: p.goalId || null, projectId: p.projectId || null } });
            return { type: t, label: `✅ Tarefa criada: ${p.titulo}`, route: '/alinhamento/tarefas', title: p.titulo };
        },
    },
    concluir_tarefa: {
        guard: p => p.taskId,
        async run({ req, p, t }) {
            await alinhamentoIdentidadeMutations['alinhamento:marcarHoje'](req, { taskId: p.taskId, feito: true, modo: p.mini ? 'mini' : undefined });
            return { type: t, label: '⚔️ Batalha marcada como concluída hoje', route: '/alinhamento/acao' };
        },
    },
    criar_habito: {
        guard: p => p.titulo,
        async run({ req, p, t }) {
            const un = p.unidadeHabito || 'min';
            const porTempo = un === 'min';
            const ideal = Number(p.qtdIdeal ?? p.minutos ?? 15) || 15;
            const mini = p.qtdMini != null ? Number(p.qtdMini) : (p.versaoMini != null ? Number(p.versaoMini) : null);
            await alinhamentoIdentidadeMutations['alinhamento:addRegistro'](req, { tipo: 'tarefa', identityId: p.identityId || null, data: { titulo: String(p.titulo), diaria: true, ativo: true, vital: Boolean(p.vital), mauHabito: Boolean(p.mauHabito), unidadeHabito: un, qtdIdeal: ideal, qtdMini: mini, minutos: porTempo ? Math.round(ideal) : 0, versaoMini: mini != null ? Math.round(mini) : null, bloco: p.bloco || 'manha', horario: p.horario || null, diasFixos: p.diasFixos || null, frequenciaSemanal: Number(p.frequenciaSemanal) || 7, gatilho: p.gatilho || null, desejo: p.desejo || null, recompensa: p.recompensa || null, pillarId: p.pillarId || null, goalId: p.goalId || null } });
            return { type: t, label: `💪 Hábito criado: ${p.titulo} (${ideal} ${un})`, route: '/alinhamento/habitos', title: p.titulo };
        },
    },
    criar_meta_anual: {
        guard: p => p.titulo,
        async run({ req, p, t }) {
            const created = await alinhamentoMetasPlannerMutations['alinhamento:criarMetaAnual'](req, { titulo: p.titulo, unidade: p.unidade || '', realista: p.realista ?? 100, dificil: p.dificil ?? 150, audacioso: p.audacioso ?? 200, dataAlvo: p.dataAlvo || '2027-12-31', categoriaId: p.pillarId || p.categoriaId || null });
            if (created?.id && p.tipoMeta) {
                await alinhamentoTiposMetaMutations['alinhamento:configurarTipoMeta'](req, { id: created.id, tipo: p.tipoMeta, fonte: p.fonte || 'manual', apoiaId: p.apoiaId || null }).catch(() => { });
            }
            return { type: t, label: `🎯 Meta anual criada: ${p.titulo}`, route: '/alinhamento/metas-planner', title: p.titulo };
        },
    },
    registrar_avanco_meta: {
        guard: p => p.id,
        async run({ req, p, t }) {
            await alinhamentoMetasPlannerMutations['alinhamento:registrarAvancoMeta'](req, { id: p.id, valor: p.valor ?? 1 });
            return { type: t, label: `📈 Avanço registrado na meta (+${p.valor ?? 1})`, route: '/alinhamento/metas-planner' };
        },
    },
    criar_pilar: {
        guard: p => p.titulo || p.nome,
        async run({ req, p, t }) {
            await alinhamentoPilarMutations['alinhamento:createPilar'](req, { titulo: p.titulo || p.nome, icone: p.icone || '🏛️', motivacao: p.motivacao || null, porque: p.porque || null, metaSemanalMin: p.metaSemanalMin || null });
            return { type: t, label: `🏛️ Pilar criado: ${p.titulo || p.nome}`, route: '/alinhamento/pilares', title: p.titulo || p.nome };
        },
    },
    criar_identidade: {
        guard: p => p.titulo,
        async run({ req, p, t }) {
            await alinhamentoIdentidadeMutations['alinhamento:createIdentidade'](req, { titulo: p.titulo, icone: p.icone || '🧬', descricao: p.descricao || null });
            return { type: t, label: `🧬 ID Pessoal criado: ${p.titulo}`, route: '/alinhamento/ids', title: p.titulo };
        },
    },
    criar_visao: {
        guard: p => p.titulo,
        async run({ req, p, t }) {
            await alinhamentoIdentidadeMutations['alinhamento:addRegistro'](req, { tipo: 'visao', identityId: p.identityId || null, data: { titulo: p.titulo, icone: p.icone || '✨', tipo: p.tipo || 'sonho', descricao: p.descricao || null, pillarId: p.pillarId || null, ativa: true } });
            return { type: t, label: `✨ Visão/Sonho criado: ${p.titulo}`, route: '/alinhamento/visoes', title: p.titulo };
        },
    },
    criar_projeto: {
        guard: p => p.titulo,
        async run({ req, p, t }) {
            await alinhamentoProjetoMutations['alinhamento:createProjeto'](req, { titulo: p.titulo, icone: p.icone || '🚀', tipo: 'plano_acao', status: 'planejado', expectativas: p.descricao || null, foco: Boolean(p.foco), pillarId: p.pillarId || null });
            return { type: t, label: `🚀 Plano de Ação criado: ${p.titulo}`, route: '/alinhamento/planner', title: p.titulo };
        },
    },
    salvar_governantes: {
        guard: () => true,
        async run({ req, p, t }) {
            await alinhamentoValoresMutations['alinhamento:salvarGovernantes'](req, p);
            return { type: t, label: '🧭 Ideias Governantes atualizadas', route: '/alinhamento/governantes' };
        },
    },
    criar_valor: {
        guard: p => p.nome,
        async run({ req, p, t }) {
            await alinhamentoValoresMutations['alinhamento:salvarValor'](req, { nome: p.nome, porque: p.porque || null, grupo: p.grupo || 'liberdade', icone: p.icone || '💎', topo: Boolean(p.topo) });
            return { type: t, label: `💎 Valor cadastrado: ${p.nome}`, route: '/alinhamento/governantes', title: p.nome };
        },
    },
    criar_traco: {
        guard: p => p.nome,
        async run({ req, p, t }) {
            await alinhamentoValoresMutations['alinhamento:salvarTraco'](req, { nome: p.nome, descricao: p.descricao || null });
            return { type: t, label: `🧬 Traço de Caráter criado: ${p.nome}`, route: '/alinhamento/governantes', title: p.nome };
        },
    },
    criar_motivacao: {
        guard: p => p.frase,
        async run({ req, p, t }) {
            await alinhamentoValoresMutations['alinhamento:salvarMotivacao'](req, { frase: p.frase, palavraChave: p.palavraChave || null });
            return { type: t, label: `⚔️ Motivação Central criada`, route: '/alinhamento/governantes', title: p.frase };
        },
    },
    criar_dharma: {
        guard: p => p.decisao,
        async run({ req, p, t }) {
            await alinhamentoValoresMutations['alinhamento:salvarDharma'](req, { decisao: p.decisao, reacao: p.reacao || null, sentimento: p.sentimento || null, resultado: p.resultado || null });
            return { type: t, label: `☯️ Decisão adicionada ao Dharma Code`, route: '/alinhamento/governantes' };
        },
    },
    checkin_matinal: {
        guard: () => true,
        async run({ req, p, t }) {
            await alinhamentoAcaoMutations['alinhamento:salvarExecucaoDia'](req, p);
            return { type: t, label: '☀️ Check-in Matinal salvo no Dia de Hoje', route: '/alinhamento/dia' };
        },
    },
    criar_habilidade: {
        guard: p => p.nome,
        async run({ req, p, t }) {
            await alinhamentoIdentidadeMutations['alinhamento:addRegistro'](req, { tipo: 'habilidade', data: { nome: p.nome, tipoHabilidade: p.tipoHabilidade || 'hard', importancia: p.importancia || 'alta', proposito: p.proposito || null, pillarId: p.pillarId || null, goalId: p.goalId || null, status: 'ativa' } });
            return { type: t, label: `🧠 Habilidade criada: ${p.nome}`, route: '/alinhamento/habilidades', title: p.nome };
        },
    },
    criar_nota_cerebro: {
        guard: p => p.texto || p.titulo,
        async run({ req, p, t }) {
            await cerebroAcervoMutations['cerebro:salvarInsight'](req, { titulo: p.titulo || 'Nota do Mentor Supremo', texto: p.texto || p.titulo, topicos: Array.isArray(p.tags) ? p.tags : ['insight'] });
            return { type: t, label: `📝 Nota salva no Segundo Cérebro: ${p.titulo || 'Insight'}`, route: '/alinhamento/cerebro' };
        },
    },
    salvar_fonte: {
        guard: p => p.nome || p.id,
        async run({ req, p, t }) {
            const saved = await cerebroConhecimentoMutations['cerebro:salvarFonte'](req, p);
            return { type: t, label: `✨ Fonte salva: ${p.nome || 'Atualizada'}`, route: `/cerebro/fontes/${saved.id}`, title: p.nome };
        },
    },
    revisar_fonte: {
        guard: p => p.id,
        async run({ req, p, t }) {
            await cerebroConhecimentoMutations['cerebro:revisarFonte'](req, p);
            return { type: t, label: '🟢 Revisão da fonte registrada', route: `/cerebro/fontes/${p.id}` };
        },
    },
    excluir_fonte: {
        guard: p => p.id,
        async run({ req, p, t }) {
            await cerebroConhecimentoMutations['cerebro:excluirFonte'](req, p);
            return { type: t, label: '🗑️ Fonte excluída', route: '/cerebro/fontes' };
        },
    },
    sincronizar_youtube_fonte: {
        guard: p => p.fonteId,
        async run({ req, p, t }) {
            await cerebroConhecimentoMutations['cerebro:sincronizarYoutubeFonte'](req, p);
            return { type: t, label: '🔄 Canal do YouTube sincronizado', route: `/cerebro/fontes/${p.fonteId}` };
        },
    },
    marcar_video_fonte_visto: {
        guard: p => p.id || p.fonteId,
        async run({ req, p, t }) {
            await cerebroConhecimentoMutations['cerebro:marcarVideoVisto'](req, p);
            return { type: t, label: p.todos ? '✅ Vídeos marcados como vistos' : '✅ Status do vídeo atualizado', route: p.fonteId ? `/cerebro/fontes/${p.fonteId}` : '/cerebro/fontes' };
        },
    },
    salvar_notas_video_fonte: {
        guard: p => p.id,
        async run({ req, p, t }) {
            await cerebroConhecimentoMutations['cerebro:salvarNotasVideo'](req, p);
            return { type: t, label: '📝 Anotações do vídeo salvas', route: '/cerebro/fontes' };
        },
    },
    sugerir_melhoria_app: {
        guard: p => p.titulo || p.descricao,
        async run({ req, p, t }) {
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
            return { type: t, label: `💡 Melhoria registrada (${appName}): ${titulo}`, route: '/alinhamento/cerebro', title: titulo };
        },
    },
    criar_saida: {
        guard: p => p.descricao && p.valorMensal != null,
        async run({ req, owner, p, t }) {
            const today = todayBr();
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
                dataVencimento: isoDate(p.dataVencimento, today),
                recorrencia: p.recorrencia || 'unica',
                parcelado: Boolean(p.parcelado),
                totalParcelas: p.parcelado ? (Number(p.totalParcelas) || 1) : null,
                formaPagamento: p.formaPagamento || 'pix',
                lifestyleAtual: p.lifestyleAtual || 'essencial',
                pagoEsteMes: Boolean(p.pagoEsteMes),
                pagoEm: p.pagoEm || today,
                observacoes: p.observacoes || null,
            });
            return { type: t, label: `💸 Saída registrada: ${p.descricao} (${R$(p.valorMensal)})`, route: '/alinhamento/contas-saidas', title: p.descricao };
        },
    },
    pagar_saida: {
        guard: p => p.id,
        async run({ req, p, t }) {
            await financeiroMutations['financeiro:registrarPagamento'](req, {
                id: p.id,
                valor: p.valor != null ? Number(p.valor) : null,
                pagoEm: p.pagoEm || null,
                contaId: p.contaId || null,
                contaNome: p.contaNome || null,
                formaPagamento: p.formaPagamento || null,
                observacao: p.observacao || 'Pago via Mentor Supremo Triforce',
            });
            return { type: t, label: `✅ Pagamento registrado na saída`, route: '/alinhamento/contas-saidas' };
        },
    },
    criar_entrada: {
        guard: p => p.descricao && p.valor != null,
        async run({ req, p, t }) {
            await financeiroMutations['financeiro:createEntrada'](req, {
                descricao: String(p.descricao).trim(),
                valor: Number(p.valor),
                categoria: p.categoria || 'Outros',
                subcategoria: p.subcategoria || null,
                data: isoDate(p.data, todayBr()),
                recebido: p.recebido !== false,
                recorrencia: p.recorrencia || 'unica',
                formaPagamento: p.formaPagamento || 'pix',
                observacoes: p.observacoes || null,
            });
            return { type: t, label: `💰 Entrada registrada: ${p.descricao} (${R$(p.valor)})`, route: '/alinhamento/entradas', title: p.descricao };
        },
    },
    criar_planejamento: {
        guard: p => p.desejoPrincipal,
        async run({ req, p, t }) {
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
            return { type: t, label: `🎯 Planejamento criado: ${p.desejoPrincipal}`, route: '/alinhamento/planejamento', title: p.desejoPrincipal };
        },
    },
    ajustar_saldo_conta: {
        guard: p => p.id && p.saldo != null,
        async run({ req, p, t }) {
            await financeiroMutations['financeiro:ajustarSaldoConta'](req, { id: p.id, saldo: Number(p.saldo) });
            return { type: t, label: `🏦 Saldo da conta ajustado para ${R$(p.saldo)}`, route: '/alinhamento/contas' };
        },
    },
    aportar_planejamento: {
        guard: p => p.id && p.valor != null,
        async run({ req, p, t }) {
            await financeiroMutations['financeiro:adicionarAportePlanejamento'](req, { id: p.id, valor: Number(p.valor) });
            return { type: t, label: `🎯 Aporte de ${R$(p.valor)} adicionado ao planejamento`, route: '/alinhamento/planejamento' };
        },
    },
    criar_investimento: {
        guard: p => p.descricao && p.valor != null,
        async run({ req, p, t }) {
            await financeiroMutations['financeiro:createInvestimento'](req, {
                descricao: String(p.descricao).trim(),
                valor: Number(p.valor),
                categoria: p.categoria || 'Investimentos',
                subcategoria: p.subcategoria || 'Meta',
                instituicao: p.instituicao || null,
                recorrencia: p.recorrencia || 'unica',
                data: isoDate(p.data, todayBr()),
                observacoes: p.observacoes || null,
            });
            return { type: t, label: `📈 Investimento registrado: ${p.descricao} (${R$(p.valor)})`, route: '/alinhamento/investimentos', title: p.descricao };
        },
    },
    editar_saida: {
        guard: p => p.id,
        async run({ req, p, t }) {
            await financeiroMutations['financeiro:updateSaida'](req, p);
            return { type: t, label: `✏️ Saída atualizada`, route: '/alinhamento/contas-saidas' };
        },
    },
    concluir_habito: {
        guard: p => p.taskId || p.id,
        async run({ req, p, t }) {
            await alinhamentoIdentidadeMutations['alinhamento:marcarHoje'](req, { taskId: p.taskId || p.id, feito: p.feito !== false, modo: p.mini ? 'mini' : undefined });
            return { type: t, label: `💪 Hábito marcado hoje`, route: '/alinhamento/habitos' };
        },
    },
    salvar_memoria: {
        guard: p => p.title || p.body,
        async run({ req, owner, p, t }) {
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
            return { type: t, label: `🧠 Memória guardada: ${title}`, route: '/alinhamento/memoria', title };
        },
    },
    // Posicionamento da empresa/fundador: vira memória do Triforce (escopo business, tag "posicionamento"),
    // então todos os Jarvis passam a enxergar o texto aprovado. Mesmo tipo = atualiza o registro anterior.
    posicionamento_salvar: {
        guard: p => Object.hasOwn(POSICIONAMENTO_TIPOS, String(p.tipo || '').toLowerCase().trim()) && String(p.texto || '').trim(),
        async run({ req, owner, p, t }) {
            const tipo = String(p.tipo).toLowerCase().trim();
            const rotulo = POSICIONAMENTO_TIPOS[tipo];
            const alvo = String(p.alvo || '').trim().slice(0, 60);
            const title = `Posicionamento · ${rotulo}${alvo ? ` (${alvo})` : ''}`.slice(0, 160);
            const body = String(p.texto).trim().slice(0, 6000);
            const existing = (await alinhamentoPool.query(
                'SELECT id, revision FROM tri_memory_entries WHERE owner_email = $1 AND LOWER(title) = LOWER($2) LIMIT 1',
                [owner, title]
            ).catch(() => ({ rows: [] }))).rows[0];
            await memoryMutations['ai:triforceMemorySave'](req, {
                ...(existing ? { id: existing.id, revision: Number(existing.revision) || 0 } : { revision: 0 }),
                title,
                body,
                category: 'estrategia',
                scope: 'business',
                priority: 'high',
                tags: ['posicionamento', tipo],
                source: 'Jarvis · Posicionamento',
                use_in_mentor: true,
            });
            let aba = '';
            if (tipo === 'bio' && ALVO_PESSOAL.test(alvo)) {
                // A memória já foi gravada: falha aqui só vira aviso no rótulo.
                aba = await createInstagramProfileService(alinhamentoPool).saveBio(owner, body)
                    .then(() => ' · também na aba do Instagram')
                    .catch(error => {
                        console.error('[MentorSupremo] Falha ao gravar a bio do Instagram', error?.message);
                        return ' · não consegui atualizar a aba do Instagram';
                    });
            }
            return { type: t, label: `🎯 ${existing ? 'Posicionamento atualizado' : 'Posicionamento salvo'}: ${rotulo}${alvo ? ` (${alvo})` : ''}${aba}`, route: '/alinhamento/memoria', title, texto: body };
        },
    },
    criar_biosite: {
        guard: p => p.title,
        async run({ owner, p, t }) {
            const title = String(p.title).trim().toUpperCase().slice(0, 160);
            const slug = slugify(p.slug || p.title, 80) || `bio-${Date.now()}`;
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
            return { type: t, label: `🌐 BioSite criado: ${title} (/bio/${slug})`, route: BIOFLOW_ROUTE, title };
        },
    },
    atualizar_historia_biosite: {
        guard: p => (p.siteId || p.slug) && (p.storyBody || p.storyTitle),
        async run({ p, t }) {
            const where = p.siteId ? 'id = $1' : 'slug = $1';
            const val = p.siteId || String(p.slug).toLowerCase().trim();
            const found = (await pool.query(`SELECT id, title, theme_json FROM bioflow_sites WHERE ${where} LIMIT 1`, [val])).rows[0];
            if (!found) return null;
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
            return { type: t, label: `📖 História atualizada no BioSite: ${found.title}`, route: BIOFLOW_ROUTE, title: found.title };
        },
    },
    adicionar_bloco_biosite: {
        guard: p => (p.siteId || p.slug) && p.title,
        async run({ p, t }) {
            const where = p.siteId ? 'id = $1' : 'slug = $1';
            const val = p.siteId || String(p.slug).toLowerCase().trim();
            const found = (await pool.query(`SELECT id, title, blocks_json FROM bioflow_sites WHERE ${where} LIMIT 1`, [val])).rows[0];
            if (!found) return null;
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
            return { type: t, label: `🔗 Bloco "${p.title}" adicionado em ${found.title}`, route: BIOFLOW_ROUTE, title: p.title };
        },
    },
    gerar_plaquinhas_bioflow: {
        guard: () => true,
        async run({ owner, p, t }) {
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
            return { type: t, label: `📡 ${createdCodes.length} plaquinha(s) NFC gerada(s): ${createdCodes.join(', ')}`, route: `${BIOFLOW_ROUTE}/plaquinhas` };
        },
    },
    criar_cliente_sentinela: {
        guard: p => p.name && p.email,
        async run({ p, t }) {
            const email = String(p.email).trim().toLowerCase();
            const doc = String(p.document || `TEMP-${Date.now()}`).trim();
            await pool.query(
                `INSERT INTO gt_clients (id, name, document, email, phone, status, notes, created_at, updated_at)
                 VALUES (uuid_generate_v4(), $1, $2, $3, $4, 'active', $5, NOW(), NOW())`,
                [String(p.name).trim(), doc, email, String(p.phone || ''), String(p.notes || 'Criado via Jarvis')]
            );
            return { type: t, label: `🛰️ Cliente Sentinela criado: ${p.name}`, route: '/alinhamento/operacao/plataformas/sentinela/clientes', title: p.name };
        },
    },
    bloquear_veiculo_sentinela: {
        guard: p => p.plate || p.vehicleId,
        async run({ p, t }) {
            const where = p.vehicleId ? 'id = $1' : 'UPPER(plate) = UPPER($1)';
            const val = p.vehicleId || String(p.plate).trim();
            const blocked = p.blocked !== false;
            const upd = await pool.query(
                `UPDATE vehicles SET status = $2 WHERE ${where} RETURNING plate`,
                [val, blocked ? 'blocked' : 'active']
            );
            if (!upd.rows[0]) return null;
            return { type: t, label: `🚗 Veículo ${upd.rows[0].plate} marcado como ${blocked ? 'bloqueado' : 'ativo'}`, route: '/alinhamento/operacao/plataformas/sentinela/veiculos' };
        },
    },
    criar_servico_agenda: {
        guard: p => p.name,
        async run({ p, t }) {
            const org = p.organizationId
                ? { id: p.organizationId }
                : (await barberPool.query('SELECT id FROM organizations ORDER BY created_at ASC LIMIT 1')).rows[0];
            if (!org?.id) return null;
            await barberPool.query(
                `INSERT INTO services (id, organization_id, name, description, price_cents, duration_minutes, active, assigned_barbers, created_at)
                 VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, true, $6, NOW())`,
                [org.id, String(p.name).trim(), p.description || null, Number(p.priceCents) || 0, Number(p.durationMinutes) || 30, []]
            );
            return { type: t, label: `✂️ Serviço Agenda OS criado: ${p.name}`, route: '/alinhamento/operacao/plataformas/agendaos', title: p.name };
        },
    },
    criar_item_cardapio_grillflow: {
        guard: p => p.nome,
        async run({ p, t }) {
            const org = p.organizationSlug
                ? { slug: p.organizationSlug }
                : (await grillPool.query('SELECT slug FROM organizations ORDER BY created_at ASC LIMIT 1')).rows[0];
            if (!org?.slug) return null;
            await grillPool.query(
                `INSERT INTO grill_menu_items (id, organization_slug, nome, descricao, preco, categoria, ativo, estoque_atual, estoque_minimo, custo, created_at, updated_at)
                 VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, true, 0, 0, 0, NOW(), NOW())`,
                [org.slug, String(p.nome).trim(), p.descricao || null, Number(p.preco) || 0, String(p.categoria || 'Geral').trim()]
            );
            return { type: t, label: `🔥 Item GrillFlow criado: ${p.nome}`, route: '/alinhamento/operacao/plataformas/grillflow', title: p.nome };
        },
    },
    criar_cliente_autoflow: {
        guard: p => p.name,
        async run({ p, t }) {
            const ag = p.agencyId
                ? { id: p.agencyId }
                : (await autoPool.query('SELECT id FROM auto_agencies ORDER BY created_at ASC LIMIT 1')).rows[0];
            if (!ag?.id) return null;
            await autoPool.query(
                `INSERT INTO auto_clients (agency_id, name, email, phone, cpf, notes) VALUES ($1,$2,$3,$4,$5,$6)`,
                [ag.id, String(p.name).trim(), p.email || null, p.phone || null, p.cpf || null, p.notes || 'Criado via Jarvis']
            );
            return { type: t, label: `🚘 Cliente AutoFlow criado: ${p.name}`, route: '/alinhamento/operacao/plataformas/autoflow', title: p.name };
        },
    },
    criar_imovel_corretorlink: {
        guard: p => p.title,
        async run({ p, t }) {
            const ag = p.agencyId
                ? { id: p.agencyId }
                : (await pool.query('SELECT id FROM cl_agencies ORDER BY created_at ASC LIMIT 1')).rows[0];
            const slug = slugify(p.title, 120) || `imovel-${Date.now()}`;
            await pool.query(
                `INSERT INTO cl_properties (agency_id, title, slug, purpose, property_type, status, price, area_m2, bedrooms, bathrooms, parking_spots, neighborhood, city, state, address, description, photo_urls, featured)
                 VALUES ($1,$2,$3,$4,$5,'available',$6,0,$7,1,1,$8,$9,'','','',$10,FALSE)`,
                [ag?.id || null, String(p.title).trim(), slug, p.purpose || 'sale', p.propertyType || 'apartment', Number(p.price) || 0, Number(p.bedrooms) || 0, p.neighborhood || '', p.city || '', JSON.stringify([])]
            );
            return { type: t, label: `🏠 Imóvel CorretorLink criado: ${p.title}`, route: '/alinhamento/operacao/plataformas/corretorlink', title: p.title };
        },
    },
};
