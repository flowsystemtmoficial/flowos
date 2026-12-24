import { mentorCatalog, sanitizeMentorData } from './catalog.js';
import { selectMemoryContext } from './memory-context.js';
import { selectMarketContext } from './market-context.js';
import { buildInfraLayers } from './infra-context.js';
import { buildInfraExtras } from './infra-extra-context.js';
import { ecosystemPortfolioRecord } from './portfolio.js';
import { instagramMentorRecord } from '../business/instagram-profile.js';
import { parseRole, isPositioning, buildPositioningContext } from './role-scope.js';
const normalize = value => String(value).normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase();
const qSafe = async (pool, sql, params) => pool ? pool.query(sql, params).then(r => r.rows).catch(() => []) : [];
// Oferta arquivada ou de infra já apagada fica fora do contexto (`t` é a tabela de ofertas).
const OFERTA_VIVA = "COALESCE(t.status,'')<>'arquivada' AND (t.infrastructure_id IS NULL OR EXISTS (SELECT 1 FROM aln_business_infrastructures i WHERE i.id=t.infrastructure_id))";

export const buildHolisticSnapshot = async (pools, owner, { includeFullFinance = true, infraKey = null } = {}) => {
    const aln = pools.alinhamento, cer = pools.cerebro;
    const today = new Intl.DateTimeFormat('sv-SE', { timeZone: 'America/Sao_Paulo' }).format(new Date());
    const [
        gov, vi, valores, tracos, motivacoes, dharma,
        pilares, identidades, identidadeItens, visoes, visaoItens, metas,
        execDia, habitos, tarefasAbertas, projetos, skills,
        infras, ofertas, mercados, produtosNegocio, iptvPaineis, iptvPlanos, iptvClientes,
        notasCer, fontesCer, ytVideosCer
    ] = await Promise.all([
        qSafe(aln, 'SELECT visao,proposito FROM aln_governantes WHERE owner_email=$1', [owner]),
        qSafe(aln, 'SELECT tipo,texto FROM aln_visoes_infinitas WHERE owner_email=$1', [owner]),
        qSafe(aln, 'SELECT id,nome,emoji,declaracao,porque,categoria,tipo,(ordem<2) AS topo FROM aln_valores WHERE owner_email=$1 ORDER BY categoria,ordem', [owner]),
        qSafe(aln, 'SELECT id,texto,emoji FROM aln_tracos WHERE owner_email=$1 ORDER BY ordem', [owner]),
        qSafe(aln, 'SELECT id,texto,destaque,detalhe FROM aln_motivacoes WHERE owner_email=$1 ORDER BY ordem', [owner]),
        qSafe(aln, 'SELECT id,decisao,resultado FROM aln_dharma WHERE owner_email=$1 ORDER BY created_at DESC', [owner]),
        qSafe(aln, 'SELECT id,titulo,icone,motivacao,porque,meta_semanal_min FROM aln_pillars WHERE owner_email=$1 ORDER BY ordem', [owner]),
        qSafe(aln, 'SELECT to_jsonb(i) AS raw FROM aln_identities i WHERE owner_email=$1 ORDER BY created_at', [owner]),
        qSafe(aln, 'SELECT id,identity_id,secao,texto,extra,created_at::text AS created_at FROM aln_identity_items WHERE owner_email=$1 ORDER BY secao,created_at', [owner]),
        qSafe(aln, 'SELECT to_jsonb(v) AS raw FROM aln_visions v WHERE owner_email=$1 ORDER BY ativa DESC, created_at', [owner]),
        qSafe(aln, 'SELECT id,vision_id,secao,texto,concluido,data::text AS data FROM aln_vision_items WHERE owner_email=$1 ORDER BY secao,created_at', [owner]),
        qSafe(aln, `SELECT id,titulo,ciclo,tipo_meta,unidade,atual::float8 AS atual,alvo::float8 AS alvo,alvo_realista::float8 AS realista,alvo_dificil::float8 AS dificil,alvo_audacioso::float8 AS audacioso,progresso,data_alvo::text AS data_alvo,pillar_id,apoia_id,foco,COALESCE(pausada,FALSE) AS pausada FROM aln_goals WHERE owner_email=$1 AND parent_id IS NULL AND atingida_em IS NULL ORDER BY COALESCE(pausada,FALSE),foco DESC,created_at`, [owner]),
        qSafe(aln, 'SELECT dia::text AS dia,intencao,sentir,estresse_manha,ansiedade_manha,energia,motivacao,passos,vitais FROM aln_execucao_dia WHERE owner_email=$1 AND dia=$2', [owner, today]),
        qSafe(aln, `SELECT id,titulo,COALESCE(unidade_habito,'min') AS unidade,COALESCE(qtd_ideal,minutos)::float8 AS ideal,COALESCE(qtd_mini,versao_mini)::float8 AS mini,bloco,horario,dias_fixos,frequencia_semanal,gatilho,recompensa,vital,mau_habito,pillar_id,goal_id,identity_id FROM aln_tasks WHERE owner_email=$1 AND diaria=TRUE AND ativo IS NOT FALSE ORDER BY horario NULLS LAST`, [owner]),
        qSafe(aln, `SELECT id,titulo,vital,top3,prioridade,data_prevista::text AS data_prevista,horario,tempo_esperado,primeiro_passo,pillar_id,goal_id,project_id FROM aln_tasks WHERE owner_email=$1 AND COALESCE(diaria,FALSE)=FALSE AND feita_em IS NULL AND COALESCE(status,'')<>'cancelado' ORDER BY top3 DESC,vital DESC,data_prevista NULLS LAST LIMIT 45`, [owner]),
        qSafe(aln, `SELECT id,titulo,icone,status,foco,data_inicio::text AS inicio,data_fim::text AS fim,pillar_id,goal_id FROM aln_projects WHERE owner_email=$1 AND status IN ('planejado','em_andamento') ORDER BY foco DESC,created_at DESC LIMIT 15`, [owner]),
        qSafe(aln, `SELECT id,nome,tipo,status,importancia,horas::float8 AS horas,pillar_id,goal_id FROM aln_skills WHERE owner_email=$1 AND status='ativa' LIMIT 15`, [owner]),
        qSafe(aln, 'SELECT id,name,niche,stage,status FROM aln_business_infrastructures WHERE owner_email=$1 LIMIT 10', [owner]),
        qSafe(aln, `SELECT id,name,headline,price,status FROM aln_business_offers t WHERE owner_email=$1 AND ${OFERTA_VIVA} LIMIT 10`, [owner]),
        qSafe(aln, 'SELECT id,name,segment,region FROM aln_business_markets WHERE owner_email=$1 LIMIT 10', [owner]),
        qSafe(aln, 'SELECT id,nome,categoria,modelo_cobranca,preco::float8 AS preco,setup_fee::float8 AS setup_fee,status FROM aln_business_products WHERE owner_email=$1 ORDER BY updated_at DESC', [owner]),
        qSafe(aln, 'SELECT id,nome,url_painel,usuario_revenda,creditos_disponiveis,custo_credito::float8 AS custo_credito,status,observacoes FROM aln_iptv_paineis WHERE owner_email=$1 ORDER BY nome', [owner]),
        qSafe(aln, 'SELECT id,nome,duracao_meses,telas,preco::float8 AS preco,custo_creditos,custo_reais::float8 AS custo_reais,ativo FROM aln_iptv_planos WHERE owner_email=$1 ORDER BY duracao_meses,telas,preco', [owner]),
        qSafe(aln, 'SELECT c.id,c.nome,c.whatsapp,c.usuario_painel,c.app_dispositivo,c.plano_nome,c.telas,c.valor_mensal::float8 AS valor_mensal,c.custo_creditos,c.painel_id,p.nome AS painel_nome,c.data_vencimento::text AS data_vencimento,(c.data_vencimento - CURRENT_DATE)::int AS dias_para_vencer,c.status,c.observacoes FROM aln_iptv_clientes c LEFT JOIN aln_iptv_paineis p ON p.id=c.painel_id WHERE c.owner_email=$1 ORDER BY c.data_vencimento ASC', [owner]),
        qSafe(cer, 'SELECT id,titulo,para,tags,tipo_insight,categoria,LEFT(texto,600) AS resumo FROM cer_notas WHERE owner_email=$1 ORDER BY updated_at DESC NULLS LAST LIMIT 40', [owner]),
        qSafe(cer, 'SELECT id,nome,rede_social,link,categoria,inspiracao,frases,LEFT(notas,400) AS notas,ultima_revisao,yt_channel_id,yt_sync_at FROM cer_fontes WHERE owner_email=$1 ORDER BY inspiracao DESC NULLS LAST, nome', [owner]),
        qSafe(cer, `SELECT v.id,v.fonte_id,f.nome AS fonte_nome,v.video_id,v.titulo,v.link,v.published_at,v.visto,LEFT(v.notas,500) AS notas,jsonb_array_length(COALESCE(v.prints,'[]'::jsonb))::int AS total_prints FROM cer_youtube_videos v JOIN cer_fontes f ON f.id=v.fonte_id WHERE v.owner_email=$1 ORDER BY v.published_at DESC LIMIT 40`, [owner]),
    ]);
    const guard = pools.guardian, fit = pools.fitflow, barb = pools.barber, fin = pools.financeiro, auto = pools.autoflow, grill = pools.grillflow;
    const [
        produtos, contasPorApp, gtClientesStats, gtClientes,
        gtVeiculosStats, gtVeiculos, gtDevicesStats, gtFaturasStats,
        appErros7d, appInstalacoes,
        ecosystemConfigs,
        bioSites, bioTags, bioEvents30d,
        clAgencies, clPropertiesStats, clLeadsStats,
        fitOrgs, fitMembersStats, fitPaymentsStats,
        agendaOrgs, agendaMembersCount, agendaServicesCount, agendaAppointmentsStats,
        grillOrgs, grillSales30d, grillMenuCount, grillCustomersCount, grillReceivables,
        autoAgencies, autoVehiclesStats, autoClientsCount, autoSalesStats, autoInstallmentsStats,
        finContas, finCategorias, finSubcategorias, finSaidas, finPagamentos, finEventos,
        finEntradas, finInvestimentos, finPlanejamentos, finPatrimonio, finRendimentosAtivos
    ] = await Promise.all([
        qSafe(guard, 'SELECT id,name,monthly_price,setup_fee,status FROM fga_products ORDER BY name', []),
        qSafe(guard, 'SELECT app,COUNT(*)::int AS total,COUNT(*) FILTER (WHERE active=TRUE)::int AS ativos FROM auth_users GROUP BY app', []),
        qSafe(guard, "SELECT COUNT(*)::int AS total,COUNT(*) FILTER (WHERE status='active')::int AS ativos FROM gt_clients", []),
        qSafe(guard, 'SELECT id,name,email,phone,status,monthly_fee FROM gt_clients ORDER BY created_at DESC LIMIT 20', []),
        qSafe(guard, 'SELECT COUNT(*)::int AS total,COUNT(*) FILTER (WHERE ignition=TRUE)::int AS ignicao_ligada FROM vehicles', []),
        qSafe(guard, 'SELECT id,plate,model,brand,year,ignition,status,client_email FROM vehicles ORDER BY created_at DESC LIMIT 25', []),
        qSafe(guard, 'SELECT status,COUNT(*)::int AS total FROM devices GROUP BY status', []),
        qSafe(guard, 'SELECT status,COUNT(*)::int AS qtd,COALESCE(SUM(amount),0)::float8 AS total FROM gt_invoices GROUP BY status', []),
        qSafe(guard, "SELECT app_flavor,COUNT(*)::int AS qtd_7d FROM app_error_logs WHERE created_at>=NOW()-INTERVAL '7 days' GROUP BY app_flavor", []),
        qSafe(guard, 'SELECT app_flavor,COUNT(*)::int AS total FROM app_clients GROUP BY app_flavor', []),
        qSafe(guard, 'SELECT ecosystem,primary_color,monthly_price::float8 AS monthly_price,setup_fee::float8 AS setup_fee,margin_percent::float8 AS margin_percent,(logo_url IS NOT NULL AND logo_url<>\'\') AS tem_logo,(video_url IS NOT NULL AND video_url<>\'\') AS tem_video FROM ecosystem_configs ORDER BY ecosystem', []),
        qSafe(guard, "SELECT id,owner_email,slug,title,subtitle,LEFT(bio,300) AS bio,template,active,direct_mode,views_count,clicks_count,COALESCE((theme_json->>'storyEnabled')::boolean,FALSE) AS story_enabled,COALESCE((theme_json->>'isShowcaseModel')::boolean,FALSE) AS is_showcase_model,theme_json->>'storyTitle' AS story_title,jsonb_array_length(COALESCE(blocks_json,'[]'::jsonb))::int AS total_blocks,blocks_json,updated_at::text AS updated_at FROM bioflow_sites ORDER BY updated_at DESC LIMIT 40", []),
        qSafe(guard, 'SELECT id,code,label,owner_email,site_id,status,tap_count,last_tap_at::text AS last_tap_at FROM bioflow_tags ORDER BY tap_count DESC,created_at DESC LIMIT 60', []),
        qSafe(guard, "SELECT event_type,COALESCE(source,'direct') AS source,COUNT(*)::int AS total FROM bioflow_events WHERE created_at>=NOW()-INTERVAL '30 days' GROUP BY event_type,COALESCE(source,'direct')", []),
        qSafe(guard, 'SELECT id,name,slug,city,status,created_at::text AS created_at FROM cl_agencies ORDER BY created_at DESC LIMIT 25', []),
        qSafe(guard, 'SELECT status,purpose,COUNT(*)::int AS total,COALESCE(SUM(price),0)::float8 AS valor_total FROM cl_properties GROUP BY status,purpose', []),
        qSafe(guard, 'SELECT COUNT(*)::int AS total FROM cl_property_leads', []),
        qSafe(fit, 'SELECT id,name,slug,segment,status,created_at FROM organizations ORDER BY created_at DESC LIMIT 25', []),
        qSafe(fit, "SELECT COUNT(*)::int AS total,COUNT(*) FILTER (WHERE status='active')::int AS ativos FROM members", []),
        qSafe(fit, 'SELECT status,COUNT(*)::int AS qtd,COALESCE(SUM(amount_cents),0)::float8/100.0 AS total_reais FROM payments GROUP BY status', []),
        qSafe(barb, 'SELECT id,name,slug,app_name,package_id,version_name,created_at FROM organizations ORDER BY created_at DESC LIMIT 25', []),
        qSafe(barb, 'SELECT COUNT(*)::int AS total FROM members', []),
        qSafe(barb, 'SELECT COUNT(*)::int AS total FROM services', []),
        qSafe(barb, 'SELECT COUNT(*)::int AS total,COUNT(*) FILTER (WHERE date>=CURRENT_DATE::text)::int AS futuros FROM appointments', []),
        qSafe(grill, 'SELECT id,name,slug,created_at::text AS created_at FROM organizations ORDER BY created_at DESC LIMIT 25', []),
        qSafe(grill, "SELECT COUNT(*)::int AS vendas_30d,COALESCE(SUM(total),0)::float8 AS receita_30d FROM grill_sales WHERE status='closed' AND created_at>=NOW()-INTERVAL '30 days'", []),
        qSafe(grill, 'SELECT COUNT(*)::int AS total FROM grill_menu_items WHERE ativo=TRUE', []),
        qSafe(grill, 'SELECT COUNT(*)::int AS total FROM grill_customers WHERE active=TRUE', []),
        qSafe(grill, "SELECT COUNT(*)::int AS qtd,COALESCE(SUM(amount),0)::float8 AS total FROM grill_accounts_receivable WHERE status='open'", []),
        qSafe(auto, 'SELECT id,name,slug,status,created_at::text AS created_at FROM auto_agencies ORDER BY created_at DESC LIMIT 25', []),
        qSafe(auto, 'SELECT status,COUNT(*)::int AS total,COALESCE(SUM(fipe_value),0)::float8 AS soma_fipe,COALESCE(SUM(sale_price),0)::float8 AS soma_venda FROM auto_vehicles GROUP BY status', []),
        qSafe(auto, 'SELECT COUNT(*)::int AS total FROM auto_clients', []),
        qSafe(auto, 'SELECT COUNT(*)::int AS total_vendas,COALESCE(SUM(sale_price),0)::float8 AS receita_total FROM auto_vehicle_sales', []),
        qSafe(auto, 'SELECT status,COUNT(*)::int AS qtd,COALESCE(SUM(amount),0)::float8 AS total FROM auto_vehicle_installments GROUP BY status', []),
        qSafe(fin, 'SELECT to_jsonb(c) AS raw FROM fin_contas c WHERE owner_email=$1 ORDER BY ativa DESC, nome', [owner]),
        qSafe(fin, 'SELECT to_jsonb(c) AS raw FROM fin_categorias c WHERE owner_email=$1 ORDER BY nome', [owner]),
        qSafe(fin, 'SELECT to_jsonb(s) AS raw FROM fin_subcategorias s WHERE owner_email=$1 ORDER BY nome', [owner]),
        includeFullFinance ? qSafe(fin, 'SELECT to_jsonb(e) AS raw FROM fin_expenses e WHERE owner_email=$1 ORDER BY data_vencimento DESC NULLS LAST, created_at DESC', [owner]) : Promise.resolve([]),
        includeFullFinance ? qSafe(fin, 'SELECT to_jsonb(p) AS raw FROM fin_expense_payments p WHERE owner_email=$1 ORDER BY pago_em DESC, created_at DESC LIMIT 500', [owner]) : Promise.resolve([]),
        includeFullFinance ? qSafe(fin, 'SELECT to_jsonb(ev) AS raw FROM fin_expense_events ev WHERE owner_email=$1 ORDER BY created_at DESC LIMIT 200', [owner]) : Promise.resolve([]),
        includeFullFinance ? qSafe(fin, 'SELECT to_jsonb(i) AS raw FROM fin_incomes i WHERE owner_email=$1 ORDER BY data DESC, created_at DESC', [owner]) : Promise.resolve([]),
        qSafe(fin, 'SELECT to_jsonb(inv) AS raw FROM fin_investments inv WHERE owner_email=$1 ORDER BY created_at DESC', [owner]),
        qSafe(fin, 'SELECT to_jsonb(pl) AS raw FROM fin_planejamentos pl WHERE owner_email=$1 ORDER BY created_at DESC', [owner]),
        qSafe(fin, 'SELECT to_jsonb(a) AS raw FROM fin_ativos_caixa a WHERE owner_email=$1 ORDER BY created_at DESC', [owner]),
        qSafe(fin, 'SELECT to_jsonb(r) AS raw FROM fin_rendimentos_ativos r WHERE owner_email=$1 ORDER BY created_at DESC', [owner]),
    ]);
    const infraLayers = await buildInfraLayers(pools, owner, infraKey).catch(() => []);
    if (infraKey) infraLayers.push(...await buildInfraExtras(pools, owner, infraKey).catch(() => []));
    const unwrapRaw = rows => rows.map(r => r.raw);
    const itensPorId = {};
    for (const item of identidadeItens) {
        (itensPorId[item.identity_id] ||= []).push({ secao: item.secao, texto: item.texto, extra: item.extra || null });
    }
    const identidadesCompletas = identidades.map(({ raw }) => ({
        ...raw,
        itens: itensPorId[raw.id] || [],
    }));
    const itensPorVisao = {};
    for (const item of visaoItens) {
        (itensPorVisao[item.vision_id] ||= []).push({ secao: item.secao, texto: item.texto, concluido: item.concluido, data: item.data || null });
    }
    const visoesCompletas = visoes.map(({ raw }) => ({
        ...raw,
        itens: itensPorVisao[raw.id] || [],
    }));
    return [
        { source: 'triforce:bussola_valores', label: 'Bússola, Valores, Ideias Governantes e Dharma Code', route: '/alinhamento/governantes', data: { governantes: gov[0] || null, visoesInfinitas: vi, valores, tracos, motivacoes, dharma } },
        { source: 'triforce:pilares_identidades_visoes', label: 'Pilares da Vida, IDs Pessoais Completos e Vision Board Completo', route: '/alinhamento/pilares', data: { pilares, identidades: identidadesCompletas, visoes: visoesCompletas } },
        { source: 'triforce:metas_planner', label: 'Planner de Metas Anuais e 3 Níveis Elásticos', route: '/alinhamento/metas-planner', data: { metasAtivas: metas.filter(m => !m.pausada), metasPausadas: metas.filter(m => m.pausada) } },
        { source: 'triforce:execucao_acao', label: 'Zona de Ação, Check-in do Dia, Hábitos e Tarefas', route: '/alinhamento/acao', data: { hoje: today, checkinDia: execDia[0] || null, habitosAtivos: habitos, tarefasAbertas, projetosAtivos: projetos, habilidadesAtivas: skills } },
        { source: 'triforce:business_cerebro', label: 'Infra IA, Negócios, Produtos, Ofertas e Segundo Cérebro', route: '/alinhamento/business', data: { infraestruturas: infras, produtos: produtosNegocio, ofertas, mercados, notasRecentes: notasCer } },
        ...infraLayers,
        {
            source: 'triforce:iptv_revenda',
            label: 'IPTV Revenda: Clientes, Vencimentos, Painéis, Créditos, Planos e MRR',
            route: '/alinhamento/business/iptv/clientes',
            data: {
                resumo: {
                    totalClientes: iptvClientes.length,
                    ativos: iptvClientes.filter(c => c.status === 'ativo').length,
                    vencendo7d: iptvClientes.filter(c => c.status === 'ativo' && c.dias_para_vencer >= 0 && c.dias_para_vencer <= 7).length,
                    vencidos: iptvClientes.filter(c => c.status === 'ativo' && c.dias_para_vencer < 0).length,
                    testes: iptvClientes.filter(c => c.status === 'teste').length,
                    mrr: Math.round(iptvClientes.filter(c => c.status === 'ativo').reduce((s, c) => s + (Number(c.valor_mensal) || 0), 0) * 100) / 100,
                    totalCreditos: iptvPaineis.reduce((s, p) => s + (Number(p.creditos_disponiveis) || 0), 0),
                },
                paineis: iptvPaineis,
                planos: iptvPlanos,
                clientes: iptvClientes,
            },
        },
        { source: 'triforce:fontes_inspiracao', label: 'Fontes de Inspiração, Vídeos do YouTube e Anotações dos Vídeos', route: '/cerebro/fontes', data: { fontes: fontesCer, videosYoutube: ytVideosCer } },
        {
            source: 'triforce:bioflow',
            label: 'BioFlow: BioSites, Blocos, Histórias, Plaquinhas NFC, Cliques e Visualizações',
            route: '/alinhamento/operacao/plataformas/bioflow',
            data: {
                resumo: {
                    totalBioSites: bioSites.length,
                    observacao: bioSites.length >= 40 ? 'lista truncada em 40 BioSites' : undefined,
                    biositesAtivos: bioSites.filter(s => s.active).length,
                    biositesModeloDivulgacao: bioSites.filter(s => s.is_showcase_model).length,
                    totalVisualizacoes: bioSites.reduce((sum, s) => sum + (Number(s.views_count) || 0), 0),
                    totalCliques: bioSites.reduce((sum, s) => sum + (Number(s.clicks_count) || 0), 0),
                    totalPlaquinhas: bioTags.length,
                    totalToquesNfc: bioTags.reduce((sum, t) => sum + (Number(t.tap_count) || 0), 0),
                },
                biosites: bioSites.map(s => ({
                    id: s.id,
                    slug: s.slug,
                    publicUrl: `https://sites.fgaos.com.br/bio/${s.slug}`,
                    title: s.title,
                    subtitle: s.subtitle,
                    bio: s.bio,
                    template: s.template,
                    active: s.active,
                    modeloDivulgacao: !!s.is_showcase_model,
                    viewsCount: s.views_count,
                    clicksCount: s.clicks_count,
                    totalBlocks: s.total_blocks,
                    storyEnabled: s.story_enabled,
                    storyTitle: s.story_title,
                    blocks: Array.isArray(s.blocks_json) ? s.blocks_json.map(b => ({ id: b.id, type: b.type, title: b.title, enabled: b.enabled !== false })) : [],
                })),
                plaquinhasNfc: bioTags,
                eventos30Dias: bioEvents30d,
            },
        },
        {
            source: 'triforce:plataformas_saas',
            label: 'Plataformas SaaS (BioFlow, FitFlow, Sentinela GPS, Agenda OS, GrillFlow, AutoFlow, CorretorLink, ConectaPlay): Organizações, Usuários, Vendas, Veículos, Imóveis, Faturas e Preços',
            route: '/alinhamento/operacao/plataformas/fitflow/usuarios',
            data: {
                produtos,
                ecosystemConfigs,
                contasPorApp,
                appErrosUltimos7Dias: appErros7d,
                appInstalacoes,
                conectaplay: {
                    nome: 'ConectaPlay',
                    modulo: 'conectaplay/',
                    tipo: 'App Flutter de streaming (filmes, séries, canais)',
                    status: 'MVP funcional em modo demo (APP_ENV=demo); contratos pendentes de backend próprio (BackendAuthContract, SubscriptionContract, AuthorizedMediaSourceContract)',
                    rotasAdmin: '/alinhamento/operacao/plataformas/conectaplay/usuarios',
                },
                sentinelaGps: {
                    resumoClientes: gtClientesStats[0] || null,
                    clientesRecentes: gtClientes,
                    resumoVeiculos: gtVeiculosStats[0] || null,
                    veiculosRecentes: gtVeiculos,
                    rastreadoresPorStatus: gtDevicesStats,
                    faturasPorStatus: gtFaturasStats,
                },
                fitflow: {
                    organizacoes: fitOrgs,
                    resumoMembros: fitMembersStats[0] || null,
                    pagamentosPorStatus: fitPaymentsStats,
                },
                agendaOs: {
                    estabelecimentos: agendaOrgs,
                    totalProfissionais: agendaMembersCount[0]?.total || 0,
                    totalServicos: agendaServicesCount[0]?.total || 0,
                    agendamentos: agendaAppointmentsStats[0] || null,
                },
                grillflow: {
                    estabelecimentos: grillOrgs,
                    vendas30Dias: grillSales30d[0] || null,
                    itensCardapioAtivos: grillMenuCount[0]?.total || 0,
                    clientesAtivos: grillCustomersCount[0]?.total || 0,
                    fiadoEmAberto: grillReceivables[0] || null,
                },
                autoflow: {
                    revendas: autoAgencies,
                    veiculosPorStatus: autoVehiclesStats,
                    totalClientes: autoClientsCount[0]?.total || 0,
                    vendasTotais: autoSalesStats[0] || null,
                    parcelasPorStatus: autoInstallmentsStats,
                },
                corretorLink: {
                    imobiliarias: clAgencies,
                    imoveisPorStatus: clPropertiesStats,
                    totalLeads: clLeadsStats[0]?.total || 0,
                },
            },
        },
        {
            source: 'triforce:financeiro_contas_categorias',
            label: 'Financeiro: Contas Bancárias, Carteira, Categorias (Áreas) e Subcategorias',
            route: '/alinhamento/contas',
            data: {
                contas: unwrapRaw(finContas),
                categorias: unwrapRaw(finCategorias),
                subcategorias: unwrapRaw(finSubcategorias),
            },
        },
        ...(includeFullFinance ? [
            {
                source: 'triforce:financeiro_saidas_emprestimos',
                label: 'Financeiro: Todas as Contas a Pagar, Saídas, Cartão e Empréstimos/Financiamentos',
                route: '/alinhamento/contas-saidas',
                data: {
                    totalSaidas: finSaidas.length,
                    saidas: unwrapRaw(finSaidas),
                },
            },
            {
                source: 'triforce:financeiro_entradas_pagamentos',
                label: 'Financeiro: Todas as Entradas, Histórico de Pagamentos e Eventos',
                route: '/alinhamento/entradas',
                data: {
                    totalEntradas: finEntradas.length,
                    entradas: unwrapRaw(finEntradas),
                    pagamentos: unwrapRaw(finPagamentos),
                    eventos: unwrapRaw(finEventos),
                },
            },
        ] : []),
        {
            source: 'triforce:financeiro_patrimonio_investimentos',
            label: 'Financeiro: Patrimônio, Investimentos, Rendimentos Ativos e Planejamento/Desejos',
            route: '/alinhamento/patrimonio',
            data: {
                patrimonio: unwrapRaw(finPatrimonio),
                investimentos: unwrapRaw(finInvestimentos),
                rendimentosAtivos: unwrapRaw(finRendimentosAtivos),
                planejamentos: unwrapRaw(finPlanejamentos),
            },
        },
    ];
};

// Camadas do dossiê que o Jarvis travado numa infra ainda enxerga além da própria infra.
const INFRA_LOCKED_SOURCES = new Set(['triforce:business_cerebro']);

export const buildMentorContext = async (pools, owner, fullQuestion, focus = 'geral', extras = [], { infraKey = null } = {}) => {
    // Busca e filtros por palavra olham só o que o usuário escreveu, não o prompt do papel.
    const { role, question } = parseRole(fullQuestion);
    if (!infraKey && isPositioning(role)) return buildPositioningContext(pools, owner, question);
    const coverage = [], candidates = [], records = [], omitted = [];
    let partial = false;
    const search = String(question).slice(0, 1500);
    const terms = normalize(question);
    const relevant = 'geral';
    const wantsFullFinance = /financ|gast|despes|conta|pagar|entrada|receita|salari|dinheiro|saldo|banco|cartao|emprest|parcela|invest|patrimon|rendiment|planej|orcament|divida|fatura|economi|pix|fiado|mes|ano|20\d{2}|quanto|sobra|lucro|custo/i.test(terms) || ['financeiro', 'revisao', 'metas', 'business'].includes(focus);
    // 1. Memória permanente híbrida (prioridade + busca semântica + lexical, sem truncamento agressivo)
    let remaining = 260000;
    if (pools.alinhamento) {
        try { const memory = await selectMemoryContext(pools.alinhamento, owner, question, relevant); coverage.push(memory.coverage); for (const row of memory.records) { records.push({ ...row, id: `S${records.length + 1}` }); remaining -= JSON.stringify(row.data).length; } }
        catch { coverage.push({ source: 'tri_memory_entries', label: 'Memória do Triforce', available: false, total: 0, selected: 0 }); }
    }
    // 2. Dossiê Holístico do Triforce (camadas principais com IDs)
    try {
        let snapshot = await buildHolisticSnapshot(pools, owner, { includeFullFinance: wantsFullFinance, infraKey });
        // Jarvis da infra: só a camada da infra (inteira, sem gate de relevância) + o resumo de negócios.
        if (infraKey) snapshot = snapshot.filter(item => item.source.startsWith('triforce:infra_ia_') || INFRA_LOCKED_SOURCES.has(item.source));
        // Camadas pesadas só entram quando a pergunta tem relação com elas (menos custo e menos distração do modelo).
        const relevanceGate = {
            'triforce:iptv_revenda': /iptv|revenda|painel|paineis|credito|streaming|vencimento|mrr/,
            'triforce:fontes_inspiracao': /fonte|video|youtube|inspira|canal|instagram|podcast|tiktok|influenc|criador/,
        };
        for (const item of snapshot) {
            const gate = relevanceGate[item.source];
            if (gate && !gate.test(terms)) { omitted.push({ fonte: item.source, motivo: 'fora do assunto da pergunta' }); continue; }
            const data = sanitizeMentorData(item.data), size = JSON.stringify(data).length;
            if (size <= remaining) {
                records.push({ id: `S${records.length + 1}`, source: item.source, label: item.label, route: item.route, data });
                remaining -= size;
            } else {
                omitted.push({ fonte: item.source, motivo: 'excedeu o limite de tamanho do contexto' });
                partial = true;
            }
        }
        if (!wantsFullFinance) omitted.push({ fonte: 'financeiro:saidas_entradas_completas', motivo: 'pergunta sem relação com finanças; só resumos foram carregados' });
    } catch { }
    try { extras = [...await selectMarketContext(pools.alinhamento, owner, question), ...extras]; }
    catch { coverage.push({ source: 'market:selection', label: 'Mercado escolhido', available: false, total: 0, selected: 0 }); }
    // Jarvis da infra só vê a própria camada: o portfólio evita que ele proponha construir o que o dono já tem (ex.: PDV).
    if (infraKey) extras = [...extras, ecosystemPortfolioRecord()];
    if (!infraKey && /instagram|conteudo|seguidor|perfil|reels|social/i.test(terms)) {
        const instagram = await instagramMentorRecord(pools.alinhamento, owner);
        if (instagram) extras = [...extras, instagram];
    }
    for (const extra of extras) { const data = sanitizeMentorData(extra.data), size = JSON.stringify(data).length; if (size <= 25000 && size <= remaining) { records.push({ id: `S${records.length + 1}`, source: extra.source, label: extra.label, route: extra.route, data }); remaining -= size; } }
    // Na infra travada não entram linhas soltas de outras áreas da conta.
    for (const [name, pool] of infraKey ? [] : Object.entries(pools)) {
        const specs = mentorCatalog.filter(spec => spec.db === name);
        try {
            const meta = (await pool.query("SELECT table_name,column_name FROM information_schema.columns WHERE table_schema='public' AND table_name=ANY($1::text[])", [specs.map(s => s.table)])).rows;
            for (const spec of specs) {
                const columns = meta.filter(row => row.table_name === spec.table).map(row => row.column_name);
                if (!columns.includes('owner_email')) { coverage.push({ source: spec.table, label: spec.label, available: false, total: 0, selected: 0 }); continue; }
                const total = Number((await pool.query(`SELECT count(*)::int AS n FROM "${spec.table}" WHERE owner_email=$1`, [owner])).rows[0].n);
                const info = { source: spec.table, label: spec.label, available: true, total, selected: 1 }; coverage.push(info);
                if (!total) continue;
                const hits = Number((await pool.query(`SELECT count(*)::int AS n FROM "${spec.table}" t WHERE owner_email=$1 AND to_tsvector('portuguese',to_jsonb(t)::text) @@ websearch_to_tsquery('portuguese',$2)`, [owner, search])).rows[0].n);
                const core = ['aln_tasks', 'aln_goals', 'aln_projects', 'aln_business_infrastructures', 'cer_notas', 'fin_contas'].includes(spec.table) ? 4 : 0;
                const score = (hits ? 15 : 0) + core + (terms.includes(spec.area) ? 10 : 0);
                candidates.push({ ...spec, columns, score, info, pool });
            }
        } catch { coverage.push({ source: `${name}:connection`, label: name, available: false, total: 0, selected: 0 }); }
    }
    candidates.sort((a, b) => b.score - a.score || a.table.localeCompare(b.table));
    for (const spec of candidates.slice(0, 15)) {
        const date = spec.columns.includes('updated_at') ? 'updated_at' : spec.columns.includes('created_at') ? 'created_at' : null;
        const order = date ? `,t."${date}" DESC NULLS LAST` : '';
        try {
            const rows = (await spec.pool.query(`SELECT to_jsonb(t) AS data FROM "${spec.table}" t WHERE owner_email=$1${spec.table === 'aln_business_offers' ? ` AND ${OFERTA_VIVA}` : ''} ORDER BY (to_tsvector('portuguese',to_jsonb(t)::text) @@ websearch_to_tsquery('portuguese',$2)) DESC${order} LIMIT 3`, [owner, search])).rows;
            for (const row of rows) {
                let data = sanitizeMentorData(row.data);
                if (JSON.stringify(data).length > 4500) data = { resumo_parcial: JSON.stringify(data).slice(0, 4500) };
                const size = JSON.stringify(data).length;
                if (size > remaining || records.length >= 55) continue;
                const id = `S${records.length + 1}`;
                records.push({ id, source: spec.table, label: spec.label, route: spec.route, data }); remaining -= size; spec.info.selected++;
            }
        } catch { spec.info.available = false; }
    }
    // Transparência: o Jarvis precisa saber o que NÃO está vendo para não concluir "não existe" por falta de dado.
    records.push({
        id: `S${records.length + 1}`,
        source: 'triforce:limites_do_contexto',
        label: 'Limites deste contexto (o que não foi carregado ou foi truncado)',
        route: '/alinhamento',
        data: {
            aviso: 'Listas como BioSites (40 mais recentes), plaquinhas NFC (60), clientes e veículos recentes, e no ImobGrowth clientes white-label (200), leads dos últimos 30 dias (60) e chamados abertos (40) são truncadas. Se algo que o usuário citou não aparece, diga que pode estar fora do recorte em vez de afirmar que não existe.',
            camadasNaoCarregadas: omitted,
        },
    });
    return { at: new Date().toISOString(), records, coverage, partial };
};
