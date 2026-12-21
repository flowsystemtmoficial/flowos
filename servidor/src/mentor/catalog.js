const group=(db,area,label,route,names)=>names.split(' ').map(table=>({db,area,label,route,table}));
export const mentorCatalog=[
 ...group('alinhamento','business','Mercados e vínculos com infraestruturas','/alinhamento/business','aln_business_markets aln_business_market_links'),
 ...group('alinhamento','business','Mapa da empresa, processos e oportunidades','/alinhamento/business','aln_business_company_maps aln_business_company_processes aln_business_opportunities'),
 ...group('alinhamento','metas','Visões, metas e identidade','/alinhamento/zona','aln_visions aln_vision_items aln_identities aln_identity_items aln_goals aln_achievements aln_pillars aln_pillar_items aln_goal_progress aln_valores aln_valor_links aln_motivacoes aln_dharma aln_tracos aln_contribuicoes aln_visoes_infinitas aln_vi_links aln_id_links aln_governantes'),
 ...group('alinhamento','execucao','Tarefas, projetos e execução','/alinhamento/acao','aln_tasks aln_task_checkins aln_projects aln_project_items aln_cadastros aln_skills aln_skill_items aln_semana_ideal aln_rituais aln_ritual_execucoes aln_lista_nao aln_ciclos aln_ciclo_projetos aln_semanas aln_blocos aln_blocos_semana aln_execucao_dia aln_dias aln_key_results aln_kr_checkins aln_pdca aln_kaizens aln_kpi_metas aln_categorias_meta'),
 ...group('alinhamento','revisao','Revisões e resultados','/alinhamento/revisao','aln_reviews aln_fechamentos aln_revisoes_ano aln_revisoes_mes aln_refinamentos aln_kpis_mes aln_padroes aln_padrao_checks aln_reconhecimento_checks aln_config'),
 ...group('alinhamento','bemestar','Bem-estar e registros pessoais','/alinhamento/bem-estar','aln_energy_checkins aln_pessoas aln_momentos aln_parceiros aln_fatores_performance aln_diario_performance aln_gratidao aln_gratidao_dias aln_alimentos aln_refeicoes aln_refeicao_itens aln_refeicao_dias aln_corridas aln_capsulas aln_declaracoes'),
 ...group('alinhamento','business','Business e infraestruturas','/alinhamento/business','aln_business_infrastructures aln_business_modules aln_business_connections aln_business_tools aln_business_strategies aln_business_offers aln_business_agents aln_business_systems aln_business_clients aln_business_journeys aln_business_proposals aln_business_results aln_business_finance aln_business_system_infrastructures aln_business_module_tools aln_business_products'),
 ...group('alinhamento','business','IPTV Revenda (Clientes, Painéis e Planos)','/alinhamento/business/iptv/clientes','aln_iptv_paineis aln_iptv_planos aln_iptv_clientes'),
 ...group('cerebro','conhecimento','Segundo Cérebro e mapas mentais','/alinhamento/cerebro','cer_livros cer_notas cer_conceitos cer_avaliacoes cer_cursos cer_comunidades cer_disciplinas cer_estudos cer_fontes cer_youtube_videos cer_frases cer_maestria cer_pesquisas cer_praticas cer_revisoes cer_sementes cer_topicos'),
 ...group('alinhamento','revisao','Registros de revisão','/alinhamento/revisao','aln_revisoes_log'),
 ...group('alinhamento','conhecimento','Mapas mentais','/alinhamento/cerebro','aln_mind_maps'),
 ...group('financeiro','financeiro','Financeiro pessoal','/alinhamento/planner-financeiro','fin_expenses fin_expense_payments fin_expense_events fin_incomes fin_categorias fin_subcategorias fin_investments fin_planejamentos fin_contas fin_ativos_caixa fin_rendimentos_ativos'),
];
export const mentorFocus=['geral','business','financeiro','metas','execucao','conhecimento','bemestar','revisao'];
const privateKey=/owner_email|password|senha|secret|token|credential|api.?key|telegram|storage|arquivo|attachment|biometr|cpf|embedding/i;
export const sanitizeMentorData=(value,depth=0)=>{
 if(depth>5)return '[conteúdo resumido]';
 if(typeof value==='string')return value.slice(0,1800).replace(/AIza[\w-]{25,}|AQ\.[\w-]{30,}/g,'[credencial removida]');
 if(Array.isArray(value))return value.slice(0,1000).map(item=>sanitizeMentorData(item,depth+1));
 if(value&&typeof value==='object')return Object.fromEntries(Object.entries(value).filter(([key])=>!privateKey.test(key)).map(([key,item])=>[key,sanitizeMentorData(item,depth+1)]));
 return value;
};
