import {businessId,businessError} from './catalog.js';
import {companyAreas,valueStages,companySummary,processMapped} from './company-catalog.js';
import {companyProfileValues,companyProcessValues,mapRevision} from './company-validation.js';
export const createCompanyService=pool=>{
 const resolveTarget=async(owner,args,db=pool)=>{
  const leadId=args.lead_id||(!args.market_id&&!args.infrastructure_id?args.id:null);
  if(leadId){
   const row=(await db.query('SELECT id,name,market_id FROM aln_business_leads WHERE id=$1 AND owner_email=$2',[businessId(leadId),owner])).rows[0];
   if(row)return {id:row.id,isLead:true,isMarket:false,target:row};
  }
  const marketId=args.market_id||(!args.infrastructure_id?args.id:null);
  if(marketId){
   const row=(await db.query('SELECT id,name FROM aln_business_markets WHERE id=$1 AND owner_email=$2',[businessId(marketId),owner])).rows[0];
   if(row)return {id:row.id,isLead:false,isMarket:true,target:row};
  }
  const infraId=args.infrastructure_id||args.id;
  if(infraId){
   const row=(await db.query('SELECT id,name,client FROM aln_business_infrastructures WHERE id=$1 AND owner_email=$2',[businessId(infraId),owner])).rows[0];
   if(row)return {id:row.id,isLead:false,isMarket:false,target:row};
  }
  throw businessError('Lead, mercado ou infraestrutura indisponível nesta conta.',404);
 };
 const get=async(owner,args)=>{
  const {id,isLead,isMarket,target}=await resolveTarget(owner,args);
  const col=isLead?'lead_id':(isMarket?'market_id':'infrastructure_id');
  let [maps,rows]=await Promise.all([
   pool.query(`SELECT * FROM aln_business_company_maps WHERE ${col}=$1 AND owner_email=$2`,[id,owner]),
   pool.query(`SELECT * FROM aln_business_company_processes WHERE ${col}=$1 AND owner_email=$2 ORDER BY area_id,name`,[id,owner])
  ]);
  if(isLead&&!maps.rows[0]&&target.market_id){
   const [marketMaps,marketRows]=await Promise.all([
    pool.query(`SELECT * FROM aln_business_company_maps WHERE market_id=$1 AND owner_email=$2`,[target.market_id,owner]),
    pool.query(`SELECT * FROM aln_business_company_processes WHERE market_id=$1 AND owner_email=$2 ORDER BY area_id,name`,[target.market_id,owner])
   ]);
   if(marketMaps.rows[0]){
    maps=marketMaps;
    rows=marketRows;
   }
  }
  const processes=rows.rows.map(row=>({...row,mapped:processMapped(row)}));
  return {
   market:isMarket?target:(isLead&&target.market_id?{id:target.market_id}:null),
   infrastructure:target,
   map:maps.rows[0]||{profile:{},value_flow:{},revision:0},
   processes,
   areas:companyAreas,
   value_stages:valueStages,
   summary:companySummary(processes)
  };
 };
 const write=async(owner,args,kind)=>{
  const values=kind==='profile'?companyProfileValues(args):companyProcessValues(args),revision=mapRevision(args.revision);
  const db=await pool.connect();
  try{
   await db.query('BEGIN');
   const {id,isLead,isMarket}=await resolveTarget(owner,args,db);
   const col=isLead?'lead_id':(isMarket?'market_id':'infrastructure_id');
   await db.query('SELECT pg_advisory_xact_lock(hashtextextended($1,0))',[`company:${col}:${id}`]);
   const table=kind==='profile'?'aln_business_company_maps':'aln_business_company_processes';
   const params=[id,owner,...(kind==='profile'?[]:[values.activity_id])];
   const found=(await db.query(`SELECT * FROM ${table} WHERE ${col}=$1 AND owner_email=$2${kind==='profile'?'':' AND activity_id=$3'} FOR UPDATE`,params)).rows[0];
   if((found?.revision||0)!==revision)throw businessError('O mapa mudou em outra sessão. Feche o formulário e abra novamente para revisar.',409);
   if(found&&kind==='process'&&found.area_id!==values.area_id)throw businessError('A atividade pertence a outra área.');
   const keys=Object.keys(values),data=Object.values(values).map(value=>typeof value==='object'?JSON.stringify(value):value);
   const row=found
    ?(await db.query(`UPDATE ${table} SET ${keys.map((key,i)=>`${key}=$${i+1}`).join(',')},revision=revision+1,updated_at=now() WHERE id=$${keys.length+1} AND owner_email=$${keys.length+2} RETURNING *`,[...data,found.id,owner])).rows[0]
    :(await db.query(`INSERT INTO ${table}(${col},owner_email,${keys.join(',')}) VALUES(${[id,owner,...data].map((_,i)=>`$${i+1}`).join(',')}) RETURNING *`,[id,owner,...data])).rows[0];
   await db.query('COMMIT');return row;
  }catch(error){await db.query('ROLLBACK');throw error;}finally{db.release();}
 };
 return {get,saveProfile:(owner,args)=>write(owner,args,'profile'),saveProcess:(owner,args)=>write(owner,args,'process')};
};
