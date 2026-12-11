const area=(id,name,office,purpose,activities)=>({id,name,office,purpose,activities:activities.split('|').map((name,index)=>({id:`${id}_${index+1}`,name}))});
export const companyAreas=[
 area('marketing','Marketing','front','Atrai pessoas e gera demanda.','Estratégia de marca|Conteúdo|Tráfego pago|SEO / GEO|Redes sociais|Eventos e parcerias|Geração de leads|Posicionamento de mercado'),
 area('vendas','Vendas','front','Converte oportunidades em receita.','Prospecção|Outbound|Qualificação de leads|Atendimento|Agendamentos|Apresentação da oferta|Negociação|Fechamento|Follow-up|Resgate de contato esquecido|Reativação de base parada|Recuperação de oportunidade perdida|Gestão de pipeline|Parcerias e canais'),
 area('sucesso','Sucesso do cliente','front','Garante a satisfação do cliente.','Onboarding|Suporte|Acompanhamento de uso|Treinamentos|Renovação de contratos|Upsell e cross-sell|Pesquisa de satisfação|Gestão de churn'),
 area('produto','Produto ou serviço','front','Entregar valor ao mercado.','Desenvolvimento|Gestão de portfólio|Precificação|Evolução da oferta|Qualidade|Inovação|Adaptação ao mercado|Experiência de uso'),
 area('financeiro','Financeiro','back','Gestão do dinheiro.','Contas a receber|Fluxo de caixa|Planejamento financeiro|Análise de custos|Orçamentos|Relatórios financeiros'),
 area('contabil','Contábil','back','Conformidade fiscal e contábil.','Escrituração contábil|Obrigações fiscais|Apuração de impostos|Demonstrações financeiras|Relação com contadores e órgãos'),
 area('juridico','Jurídico','back','Segurança e conformidade.','Contratos|Gestão de riscos|Propriedade intelectual|Compliance|Adequação à legislação|Suporte jurídico interno'),
 area('rh','Recursos humanos','back','Pessoas, desenvolvimento e cultura.','Recrutamento e seleção|Treinamento e desenvolvimento|Avaliação de desempenho|Cultura e engajamento'),
 area('automacao','Automação','back','Inteligência operacional, análise de dados e processos automatizados.','Copiloto para time pequeno|Análise de dados|Relatório gerencial|Apoio à decisão'),
];
export const valueStages=[{id:'mercado',name:'Mercado',purpose:'Pessoas com necessidades'},{id:'marketing',name:'Marketing',purpose:'Atrai e gera demanda'},{id:'vendas',name:'Vendas',purpose:'Converte em clientes'},{id:'entrega',name:'Produto / serviço',purpose:'Entrega valor'},{id:'cliente',name:'Cliente',purpose:'Utiliza, recomenda e volta'},{id:'crescimento',name:'Crescimento',purpose:'Receita e oportunidades sustentáveis'}];
export const processFields={responsible:160,flow:6000,inputs:2000,outputs:2000,tools:1500,frequency:300,indicator:1000,baseline:500,target:500,bottleneck:2000,improvement:2000,ai_opportunity:2000,human_review:1500,evidence:2000,not_applicable_reason:1000};
export const profileFields={segment:160,customer:1500,offer:1500,value_proposition:2000,channels:1500,internal_decisions:1500,growth_goal:1500};
export const processMapped=row=>row.applicability==='aplica'&&['responsible','flow','inputs','outputs'].every(key=>Boolean(row.details?.[key]?.trim()));
export const companySummary=processes=>{
 const standard=companyAreas.flatMap(area=>area.activities.map(activity=>({...activity,area_id:area.id})));
 const byKey=new Map(processes.map(row=>[row.activity_id,row]));
 const all=[...standard.map(row=>byKey.get(row.id)||row),...processes.filter(row=>row.activity_id.startsWith('custom_'))];
 return {total:all.length,mapped:all.filter(processMapped).length,not_applicable:all.filter(row=>row.applicability==='nao_aplica').length,bottlenecks:processes.filter(row=>row.applicability==='aplica'&&row.details?.bottleneck?.trim()).length,
  areas:companyAreas.map(area=>({id:area.id,total:all.filter(row=>row.area_id===area.id).length,mapped:all.filter(row=>row.area_id===area.id&&processMapped(row)).length}))};
};
