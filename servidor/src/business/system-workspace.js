import {cleanInfrastructureLayers} from './layers.js';
import {marketFields} from './market-service.js';

// Workspace ImobGrowth: infraestrutura + mercado "Imobiliário" que o sistema garante para todo dono.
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
export const imobGrowthMarketDetails=()=>({
  ...Object.fromEntries(Object.keys(marketFields).map(key=>[key,''])),
  sector_context_json:JSON.stringify(IMOBGROWTH_SECTOR_STATS),
});

export const createSystemWorkspaceService=pool=>{
  const transaction=async fn=>{
    const db=await pool.connect();
    try{await db.query('BEGIN');const result=await fn(db);await db.query('COMMIT');return result;}
    catch(error){await db.query('ROLLBACK').catch(()=>{});throw error;}
    finally{db.release();}
  };
  const ensureInfrastructure=async(db,owner)=>{
    const own=(await db.query('SELECT id FROM aln_business_infrastructures WHERE owner_email=$1 AND system_key=$2 LIMIT 1',[owner,IMOBGROWTH_KEY])).rows[0];
    if(own)return own.id;
    const legacy=(await db.query(`SELECT id FROM aln_business_infrastructures WHERE owner_email=$1 AND system_key IS NULL AND name ILIKE '%imob%'
      ORDER BY created_at ASC, id ASC LIMIT 1 FOR UPDATE`,[owner])).rows[0];
    if(legacy){
      const adopted=(await db.query('UPDATE aln_business_infrastructures SET system_key=$3 WHERE id=$1 AND owner_email=$2 AND system_key IS NULL RETURNING id',[legacy.id,owner,IMOBGROWTH_KEY])).rows[0];
      if(adopted)return adopted.id;
    }
    const s=IMOBGROWTH_INFRA_SEED;
    return (await db.query(`INSERT INTO aln_business_infrastructures
      (owner_email,name,description,client,environment,status,revenue,market,niche,pains,mechanism,offer_definition,layers,system_key)
      VALUES($1,$2,$3,'',$4,$5,0,$6,$7,$8,$9,$10,$11,$12) RETURNING id`,
      [owner,s.name,s.description,s.environment,s.status,s.market,s.niche,s.pains,s.mechanism,s.offer_definition,JSON.stringify(cleanInfrastructureLayers({})),IMOBGROWTH_KEY])).rows[0].id;
  };
  const ensureMarket=async(db,owner,infrastructureId)=>{
    const own=(await db.query('SELECT id FROM aln_business_markets WHERE owner_email=$1 AND system_key=$2 LIMIT 1',[owner,IMOBGROWTH_KEY])).rows[0];
    if(own)return own.id;
    // Prefere o mercado chamado "Imobiliário"; senão, o mais antigo já vinculado à infra do sistema.
    const legacy=(await db.query(`SELECT m.id FROM aln_business_markets m
      WHERE m.owner_email=$1 AND m.system_key IS NULL AND (
        lower(trim(m.name))=lower($3)
        OR EXISTS(SELECT 1 FROM aln_business_market_links l WHERE l.owner_email=m.owner_email AND l.market_id=m.id AND l.infrastructure_id=$2))
      ORDER BY (lower(trim(m.name))=lower($3)) DESC, m.created_at ASC, m.id ASC LIMIT 1 FOR UPDATE`,[owner,infrastructureId,IMOBGROWTH_MARKET_NAME])).rows[0];
    if(legacy){
      const adopted=(await db.query('UPDATE aln_business_markets SET system_key=$3 WHERE id=$1 AND owner_email=$2 AND system_key IS NULL RETURNING id',[legacy.id,owner,IMOBGROWTH_KEY])).rows[0];
      if(adopted)return adopted.id;
    }
    return (await db.query(`INSERT INTO aln_business_markets(owner_email,name,details,status,system_key) VALUES($1,$2,$3,'ativo',$4) RETURNING id`,
      [owner,IMOBGROWTH_MARKET_NAME,JSON.stringify(imobGrowthMarketDetails()),IMOBGROWTH_KEY])).rows[0].id;
  };
  const ensureOnce=owner=>transaction(async db=>{
    const infrastructure_id=await ensureInfrastructure(db,owner);
    const market_id=await ensureMarket(db,owner,infrastructure_id);
    await db.query('INSERT INTO aln_business_market_links(owner_email,infrastructure_id,market_id) VALUES($1,$2,$3) ON CONFLICT DO NOTHING',[owner,infrastructure_id,market_id]);
    return {infrastructure_id,market_id};
  });
  // Corrida entre duas chamadas: os índices únicos barram a duplicata (23505) e a releitura acha o registro do outro.
  const ensureImobGrowth=async owner=>{
    for(let attempt=1;;attempt++){
      try{return await ensureOnce(owner);}
      catch(error){if(error?.code!=='23505'||attempt>=3)throw error;}
    }
  };
  return {ensureImobGrowth};
};
