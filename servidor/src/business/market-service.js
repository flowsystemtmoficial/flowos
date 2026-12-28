import {businessId,businessError} from './catalog.js';
import {mapRevision} from './company-validation.js';
export const marketFields={
  description:3000,niches:2000,audience:3000,geography:1000,pains:3000,channels:2000,competitors:3000,trends:3000,evidence:3000,notes:3000,
  urgencia:200,poder_compra:200,demanda_existente:200,acessibilidade:200,repetibilidade:200,
  onde_dinheiro_perdido:3000,como_conseguem_cliente:3000,top_player_vs_mediano:3000,ticket_e_fechamento:3000,
  ddra_dor:10,ddra_dinheiro:10,ddra_repeticao:10,ddra_acesso:10,
  tese_mercado:1000,tese_problema:2000,tese_causa:2000,tese_mecanismo:2000,tese_resultado:2000,
  sector_context_json:20000,value_chain_json:20000,niches_json:1000000,
  market_map_json:120000,ai_journey_json:60000,competitors_map_json:400000,
  niche_maps_json:1000000,market_dossier_json:20000,market_dossiers_json:200000,
  products_json:400000,
  product_maps_json:2000000,
};
// Mapeamentos das telas do Triforce: o editor genérico do mercado não os envia, então a ausência não pode apagá-los.
const preservedWhenAbsent=['products_json','product_maps_json','market_map_json','ai_journey_json','competitors_map_json','niche_maps_json','market_dossier_json','market_dossiers_json'];
const text=(value,max,allowJson=false)=>{
  if(value==null)return '';
  const normalized=allowJson&&typeof value==='object'?JSON.stringify(value):value;
  if(typeof normalized!=='string'||normalized.length>max)throw businessError(`Informe texto de até ${max} caracteres.`);
  return normalized.trim();
};
export const countMarketNiches=details=>{
  if(!details||typeof details!=='object')return 0;
  const raw=details.niches_json;
  if(Array.isArray(raw))return raw.filter(item=>item&&typeof item==='object'&&String(item.name||'').trim()).length;
  if(typeof raw==='string'&&raw.trim().startsWith('[')){
    try{const parsed=JSON.parse(raw);if(Array.isArray(parsed))return parsed.filter(item=>item&&typeof item==='object'&&String(item.name||'').trim()).length;}catch(_){}
  }
  if(typeof details.niches==='string'&&details.niches.trim()){
    return details.niches.split(/[,;\n]+/).map(s=>s.trim()).filter(Boolean).length;
  }
  return 0;
};
export const createMarketService=pool=>{
 const record=async(db,table,id,owner,lock=false)=>{
  const row=(await db.query(`SELECT * FROM ${table} WHERE id=$1 AND owner_email=$2${lock?' FOR UPDATE':''}`,[businessId(id),owner])).rows[0];
  if(!row)throw businessError('Cadastro indisponível nesta conta.',404);return row;
 };
 const transaction=async fn=>{
  const db=await pool.connect();
  try{await db.query('BEGIN');const result=await fn(db);await db.query('COMMIT');return result;}
  catch(error){await db.query('ROLLBACK');if(error.code==='23505')throw businessError('Já existe um mercado com esse nome.',409);if(['23503','23001'].includes(error.code))throw businessError('Desvincule as infraestruturas antes de excluir ou arquive o mercado.',409);throw error;}finally{db.release();}
 };
 const list=async owner=>{
  const [markets,links,infras]=await Promise.all([
    pool.query(`SELECT m.*, (SELECT COUNT(*)::int FROM aln_business_market_links l WHERE l.market_id = m.id AND l.owner_email = m.owner_email) AS infrastructure_count FROM aln_business_markets m WHERE m.owner_email = $1 ORDER BY m.status, m.name`, [owner]),
    pool.query('SELECT id, infrastructure_id, market_id FROM aln_business_market_links WHERE owner_email=$1', [owner]),
    pool.query('SELECT id,name,market,niche FROM aln_business_infrastructures WHERE owner_email=$1 ORDER BY name', [owner])
  ]);
  return {
    markets: markets.rows.map(row => ({
      ...row,
      infrastructure_count: row.infrastructure_count != null ? Number(row.infrastructure_count) : links.rows.filter(link => link.market_id === row.id).length,
      niche_count: countMarketNiches(row.details)
    })),
    links: links.rows,
    infrastructures: infras.rows
  };
 };
 const save=async(owner,args)=>{
  const name=text(args.name,160),revision=mapRevision(args.revision),rawStatus=args.status||'ativo';
  const status=rawStatus==='inativo'?'arquivado':rawStatus;
  if(!name)throw businessError('Informe o nome do mercado.');if(!['ativo','arquivado'].includes(status))throw businessError('Situação inválida.');
  if(args.details!=null&&(typeof args.details!=='object'||Array.isArray(args.details)))throw businessError('Preenchimento inválido.');
  const details=Object.fromEntries(Object.entries(marketFields).map(([key,max])=>[key,text(args.details?.[key],max,key.endsWith('_json'))]));
  return transaction(async db=>{
   if(args.id){const current=await record(db,'aln_business_markets',args.id,owner,true);if(current.revision!==revision)throw businessError('O mercado mudou em outra sessão. Reabra para revisar.',409);
    for(const key of preservedWhenAbsent)if(args.details?.[key]===undefined&&current.details?.[key])details[key]=current.details[key];
    return (await db.query('UPDATE aln_business_markets SET name=$1,details=$2,status=$3,revision=revision+1,updated_at=now() WHERE id=$4 AND owner_email=$5 RETURNING *',[name,JSON.stringify(details),status,current.id,owner])).rows[0];}
   if(revision!==0)throw businessError('Revisão inválida.',409);
   return (await db.query('INSERT INTO aln_business_markets(owner_email,name,details,status) VALUES($1,$2,$3,$4) RETURNING *',[owner,name,JSON.stringify(details),status])).rows[0];
  });
 };
 const link=async(owner,args)=>{
  if(typeof args.linked!=='boolean')throw businessError('Vínculo inválido.');
  return transaction(async db=>{
   const market=await record(db,'aln_business_markets',args.market_id,owner,true),infrastructure=await record(db,'aln_business_infrastructures',args.infrastructure_id,owner);
   if(!args.linked&&market.system_key&&market.system_key===infrastructure.system_key)throw businessError('O vínculo entre a infraestrutura e o mercado do sistema não pode ser removido.',409);
   const params=[owner,args.infrastructure_id,market.id];
   if(args.linked){
    const exists=(await db.query('SELECT 1 FROM aln_business_market_links WHERE owner_email=$1 AND infrastructure_id=$2 AND market_id=$3',params)).rowCount;
    if(market.status==='arquivado'&&!exists)throw businessError('Reative o mercado antes de criar um novo vínculo.');
    await db.query('INSERT INTO aln_business_market_links(owner_email,infrastructure_id,market_id) VALUES($1,$2,$3) ON CONFLICT DO NOTHING',params);
   }else await db.query('DELETE FROM aln_business_market_links WHERE owner_email=$1 AND infrastructure_id=$2 AND market_id=$3',params);
   return {linked:args.linked};
  });
 };
 const remove=async(owner,args)=>transaction(async db=>{
  const current=await record(db,'aln_business_markets',args.id,owner,true);
  if(current.system_key)throw businessError('Mercado do sistema não pode ser excluído.',409);
  if(current.revision!==mapRevision(args.revision))throw businessError('O mercado mudou. Reabra para revisar.',409);
  await db.query('DELETE FROM aln_business_markets WHERE id=$1 AND owner_email=$2',[current.id,owner]);return {success:true};
 });
 return {list,save,link,remove};
};
