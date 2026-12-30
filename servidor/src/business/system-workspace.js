import {cleanInfrastructureLayers} from './layers.js';
import {marketFields} from './market-service.js';
import {businessError} from './catalog.js';

// Workspaces do sistema: cada infraestrutura de IA do Triforce tem uma infra + um mercado fixos,
// garantidos para todo dono e identificados por `system_key`.
export const IMOBGROWTH_KEY='imobgrowth';
export const IMOBGROWTH_INFRA_SEED={
  name:'ImobGrowth',
  description:'Infraestrutura de IA do ImobGrowth para corretores e imobiliárias.',
  environment:'producao',
  status:'planejada',
  market:'Imobiliário',
  niche:'Corretores autônomos e pequenas imobiliárias',
  pains:'Lead que esfria por demora no retorno; anúncio feito à mão em cada portal; catálogo de imóveis desorganizado.',
  mechanism:'Infraestrutura de IA white-label com app do corretor, site-catálogo e atendimento no WhatsApp.',
  offer_definition:'ImobGrowth: app do corretor, site-catálogo com a marca do cliente e IA no WhatsApp que responde, qualifica e agenda visitas, em assinatura mensal.',
};
export const IMOBGROWTH_MARKET_NAME='Imobiliário';
export const IMOBGROWTH_SECTOR_STATS=[
  {value:'—',label:'Corretores ativos no Brasil'},
  {value:'—',label:'Imobiliárias'},
  {value:'—',label:'Transações por ano'},
  {value:'—',label:'Janela ideal de resposta ao lead'},
];

export const GROWTH_RESTAURANTE_KEY='growth-restaurante';
// Textos preliminares (hipóteses a validar com clientes); o dono edita tudo depois pelas telas do Triforce.
export const GROWTH_RESTAURANTE_INFRA_SEED={
  name:'ChefGrowth',
  description:'Infraestrutura de IA do ChefGrowth para restaurantes e bares.',
  environment:'producao',
  status:'planejada',
  market:'Alimentação e agronegócio',
  niche:'Restaurantes e bares',
  pains:'Pedido que se perde no WhatsApp; cliente que compra uma vez e não volta; cardápio desatualizado em cada canal.',
  mechanism:'PDV GrillFlow (mesas, caixa, delivery, cardápio, offline) como app do restaurante, com infraestrutura de IA white-label que atende no WhatsApp, organiza os pedidos e reativa clientes.',
  offer_definition:'ChefGrowth: PDV GrillFlow (hoje Plano Básico R$ 70/mês) mais atendimento e vendas por IA no WhatsApp para restaurantes e bares, em assinatura mensal. Pacote e preço a definir.',
};
export const GROWTH_RESTAURANTE_MARKET_NAME='Alimentação e agronegócio';
export const GROWTH_RESTAURANTE_SECTOR_STATS=[
  {value:'—',label:'Restaurantes e bares no Brasil'},
  {value:'—',label:'Ticket médio por pedido'},
  {value:'—',label:'Taxa de recompra'},
  {value:'—',label:'Janela ideal de resposta ao cliente'},
];

export const FIGHTGROWTH_KEY='fightgrowth';
// Textos preliminares (hipóteses a validar com academias); o dono edita tudo depois pelas telas do Triforce.
export const FIGHTGROWTH_INFRA_SEED={
  name:'FightGrowth',
  description:'Infraestrutura de IA do FightGrowth para academias de artes marciais.',
  environment:'producao',
  status:'planejada',
  market:'Fitness e performance',
  niche:'Academias de Artes Marciais',
  pains:'Mensalidade atrasada cobrada à mão; aluno que some e cancela sem aviso; interessado no WhatsApp que não recebe retorno para a aula experimental.',
  mechanism:'FitFlow (alunos, turmas, graduação, mensalidades e app da academia) como app, com infraestrutura comercial, financeira e de retenção white-label no WhatsApp.',
  offer_definition:'FightGrowth: implantação e gestão mensal da operação comercial, financeira e de retenção da academia, sobre o FitFlow. Pacote e preço a definir.',
};
// Precisa ser o nome exato do mercado já cadastrado, para ele ser adotado sem duplicar.
export const FIGHTGROWTH_MARKET_NAME='Fitness e performance';
export const FIGHTGROWTH_SECTOR_STATS=[
  {value:'—',label:'Academias de artes marciais no Brasil'},
  {value:'—',label:'Mensalidade média por aluno'},
  {value:'—',label:'Evasão mensal de alunos'},
  {value:'—',label:'Inadimplência média'},
];

export const AUTOGROWTH_KEY='autogrowth';
// Textos preliminares (hipóteses a validar com revendas); o dono edita tudo depois pelas telas do Triforce.
export const AUTOGROWTH_INFRA_SEED={
  name:'AutoGrowth',
  description:'Infraestrutura de IA do AutoGrowth para revendas multimarcas de carros e motos.',
  environment:'producao',
  status:'planejada',
  market:'Automotivo',
  niche:'Revendas Multimarcas (Carros e Motos)',
  pains:'Interessado que esfria por demora na resposta; veículo parado no pátio sem acompanhamento; parcela atrasada cobrada à mão.',
  mechanism:'AutoFlow (estoque, consulta FIPE, vendas parceladas e cobrança) como app da revenda, com infraestrutura de IA white-label que atende no WhatsApp, acompanha os interessados e cobra as parcelas.',
  offer_definition:'AutoGrowth: implantação e gestão mensal do atendimento, das vendas e da cobrança da revenda, sobre o AutoFlow. Pacote e preço a definir.',
};
// Precisa ser o nome exato do mercado já cadastrado, para ele ser adotado sem duplicar.
export const AUTOGROWTH_MARKET_NAME='Automotivo';
export const AUTOGROWTH_SECTOR_STATS=[
  {value:'—',label:'Revendas de veículos no Brasil'},
  {value:'—',label:'Tempo médio de estoque'},
  {value:'—',label:'Margem média por veículo'},
  {value:'—',label:'Janela ideal de resposta ao interessado'},
];

// `legacyInfraLike`: padrão ILIKE para adotar uma infra criada à mão antes do workspace existir.
// `products`: produtos com Odisseia própria (igual a `odisseiaProducts` no app).
// `formerNames`: nomes anteriores da infra, para as tarefas antigas continuarem ligadas a ela.
export const SYSTEM_WORKSPACES={
  [IMOBGROWTH_KEY]:{key:IMOBGROWTH_KEY,infraSeed:IMOBGROWTH_INFRA_SEED,marketName:IMOBGROWTH_MARKET_NAME,sectorStats:IMOBGROWTH_SECTOR_STATS,legacyInfraLike:'%imob%',products:['app','web','sites'],formerNames:[]},
  [GROWTH_RESTAURANTE_KEY]:{key:GROWTH_RESTAURANTE_KEY,infraSeed:GROWTH_RESTAURANTE_INFRA_SEED,marketName:GROWTH_RESTAURANTE_MARKET_NAME,sectorStats:GROWTH_RESTAURANTE_SECTOR_STATS,legacyInfraLike:'%growth restaurante%',products:['pdv','app'],formerNames:['growth restaurante']},
  [FIGHTGROWTH_KEY]:{key:FIGHTGROWTH_KEY,infraSeed:FIGHTGROWTH_INFRA_SEED,marketName:FIGHTGROWTH_MARKET_NAME,sectorStats:FIGHTGROWTH_SECTOR_STATS,legacyInfraLike:'%fight%growth%',products:['app','web','sites'],formerNames:[]},
  [AUTOGROWTH_KEY]:{key:AUTOGROWTH_KEY,infraSeed:AUTOGROWTH_INFRA_SEED,marketName:AUTOGROWTH_MARKET_NAME,sectorStats:AUTOGROWTH_SECTOR_STATS,legacyInfraLike:'%auto%growth%',products:['app'],formerNames:[]},
};
export const isSystemWorkspaceKey=key=>Object.hasOwn(SYSTEM_WORKSPACES,key);

const marketDetailsFor=stats=>({
  ...Object.fromEntries(Object.keys(marketFields).map(key=>[key,''])),
  sector_context_json:JSON.stringify(stats),
});
export const imobGrowthMarketDetails=()=>marketDetailsFor(IMOBGROWTH_SECTOR_STATS);

export const createSystemWorkspaceService=pool=>{
  const transaction=async fn=>{
    const db=await pool.connect();
    try{await db.query('BEGIN');const result=await fn(db);await db.query('COMMIT');return result;}
    catch(error){await db.query('ROLLBACK').catch(()=>{});throw error;}
    finally{db.release();}
  };
  const ensureInfrastructure=async(db,owner,ws)=>{
    const own=(await db.query('SELECT id FROM aln_business_infrastructures WHERE owner_email=$1 AND system_key=$2 LIMIT 1',[owner,ws.key])).rows[0];
    if(own)return own.id;
    const legacy=(await db.query(`SELECT id FROM aln_business_infrastructures WHERE owner_email=$1 AND system_key IS NULL AND name ILIKE $2
      ORDER BY created_at ASC, id ASC LIMIT 1 FOR UPDATE`,[owner,ws.legacyInfraLike])).rows[0];
    if(legacy){
      const adopted=(await db.query('UPDATE aln_business_infrastructures SET system_key=$3 WHERE id=$1 AND owner_email=$2 AND system_key IS NULL RETURNING id',[legacy.id,owner,ws.key])).rows[0];
      if(adopted)return adopted.id;
    }
    const s=ws.infraSeed;
    return (await db.query(`INSERT INTO aln_business_infrastructures
      (owner_email,name,description,client,environment,status,revenue,market,niche,pains,mechanism,offer_definition,layers,system_key)
      VALUES($1,$2,$3,'',$4,$5,0,$6,$7,$8,$9,$10,$11,$12) RETURNING id`,
      [owner,s.name,s.description,s.environment,s.status,s.market,s.niche,s.pains,s.mechanism,s.offer_definition,JSON.stringify(cleanInfrastructureLayers({})),ws.key])).rows[0].id;
  };
  const ensureMarket=async(db,owner,infrastructureId,ws)=>{
    const own=(await db.query('SELECT id FROM aln_business_markets WHERE owner_email=$1 AND system_key=$2 LIMIT 1',[owner,ws.key])).rows[0];
    if(own)return own.id;
    // Prefere o mercado com o nome do workspace; senão, o mais antigo já vinculado à infra do sistema.
    const legacy=(await db.query(`SELECT m.id FROM aln_business_markets m
      WHERE m.owner_email=$1 AND m.system_key IS NULL AND (
        lower(trim(m.name))=lower($3)
        OR EXISTS(SELECT 1 FROM aln_business_market_links l WHERE l.owner_email=m.owner_email AND l.market_id=m.id AND l.infrastructure_id=$2))
      ORDER BY (lower(trim(m.name))=lower($3)) DESC, m.created_at ASC, m.id ASC LIMIT 1 FOR UPDATE`,[owner,infrastructureId,ws.marketName])).rows[0];
    if(legacy){
      const adopted=(await db.query('UPDATE aln_business_markets SET system_key=$3 WHERE id=$1 AND owner_email=$2 AND system_key IS NULL RETURNING id',[legacy.id,owner,ws.key])).rows[0];
      if(adopted)return adopted.id;
    }
    return (await db.query(`INSERT INTO aln_business_markets(owner_email,name,details,status,system_key) VALUES($1,$2,$3,'ativo',$4) RETURNING id`,
      [owner,ws.marketName,JSON.stringify(marketDetailsFor(ws.sectorStats)),ws.key])).rows[0].id;
  };
  const ensureOnce=(owner,ws)=>transaction(async db=>{
    const infrastructure_id=await ensureInfrastructure(db,owner,ws);
    const market_id=await ensureMarket(db,owner,infrastructure_id,ws);
    await db.query('INSERT INTO aln_business_market_links(owner_email,infrastructure_id,market_id) VALUES($1,$2,$3) ON CONFLICT DO NOTHING',[owner,infrastructure_id,market_id]);
    return {infrastructure_id,market_id};
  });
  // Corrida entre duas chamadas: os índices únicos barram a duplicata (23505) e a releitura acha o registro do outro.
  const ensureWorkspace=async(owner,key)=>{
    if(!isSystemWorkspaceKey(key))throw businessError('Workspace do sistema desconhecido.',400);
    const ws=SYSTEM_WORKSPACES[key];
    for(let attempt=1;;attempt++){
      try{return await ensureOnce(owner,ws);}
      catch(error){if(error?.code!=='23505'||attempt>=3)throw error;}
    }
  };
  const ensureImobGrowth=owner=>ensureWorkspace(owner,IMOBGROWTH_KEY);
  return {ensureWorkspace,ensureImobGrowth};
};
