import {businessId,businessError} from './catalog.js';
import {mapRevision} from './company-validation.js';
import {opportunityValues,opportunityRating,opportunityCriteria,opportunityQuadrants,sourceSnapshot} from './opportunity-model.js';
export const createOpportunityService=pool=>{
 const owned=async(owner,id,db=pool)=>{
  if(!(await db.query('SELECT 1 FROM aln_business_infrastructures WHERE id=$1 AND owner_email=$2',[businessId(id),owner])).rowCount)throw businessError('Infraestrutura indisponível nesta conta.',404);
 };
 const source=async(owner,infra,id,db=pool)=>{
  const row=(await db.query('SELECT * FROM aln_business_company_processes WHERE id=$1 AND owner_email=$2 AND infrastructure_id=$3',[businessId(id),owner,infra])).rows[0];
  if(!row)throw businessError('Processo de origem indisponível nesta infraestrutura.',404);return row;
 };
 const transaction=async(owner,infra,fn)=>{
  const db=await pool.connect();
  try{await db.query('BEGIN');await owned(owner,infra,db);await db.query('SELECT pg_advisory_xact_lock(hashtextextended($1,0))',[`opportunities:${infra}`]);const result=await fn(db);await db.query('COMMIT');return result;}
  catch(error){await db.query('ROLLBACK');throw error;}finally{db.release();}
 };
 const get=async(owner,args)=>{
  await owned(owner,args.infrastructure_id);
  const result=await pool.query(`SELECT o.*,o.due_date::text AS due_date,p.revision AS current_source_revision,p.name AS source_name,p.applicability AS source_applicability FROM aln_business_opportunities o LEFT JOIN aln_business_company_processes p ON p.id=o.source_process_id AND p.owner_email=o.owner_email AND p.infrastructure_id=o.infrastructure_id WHERE o.owner_email=$1 AND o.infrastructure_id=$2 ORDER BY o.created_at`,[owner,args.infrastructure_id]);
  const opportunities=result.rows.map(row=>({...row,...opportunityRating(row.scores),source_changed:Boolean(row.source_process_id&&row.current_source_revision!==row.source_snapshot?.revision)}));
  const priority={q1:0,q4:1,q2:2,q3:3};opportunities.sort((a,b)=>(priority[a.quadrant]??4)-(priority[b.quadrant]??4)||(b.total_score??-1)-(a.total_score??-1)||a.title.localeCompare(b.title));
  return {opportunities,criteria:opportunityCriteria,quadrants:opportunityQuadrants,high_threshold:4,pending:opportunities.filter(row=>row.rated_criteria<5).length};
 };
 const importProcesses=async(owner,args)=>transaction(owner,args.infrastructure_id,async db=>{
  if(args.process_id)await source(owner,args.infrastructure_id,args.process_id,db);
  const processes=(await db.query("SELECT * FROM aln_business_company_processes WHERE infrastructure_id=$1 AND owner_email=$2 AND applicability<>'nao_aplica' AND trim(coalesce(details->>'ai_opportunity',''))<>'' AND ($3::uuid IS NULL OR id=$3)",[args.infrastructure_id,owner,args.process_id||null])).rows;
  let created=0;
  for(const process of processes){
   const result=await db.query(`INSERT INTO aln_business_opportunities(owner_email,infrastructure_id,source_process_id,origin_key,source_snapshot,title,details) VALUES($1,$2,$3,$4,$5,$6,$7) ON CONFLICT(owner_email,infrastructure_id,origin_key) DO NOTHING`,[owner,args.infrastructure_id,process.id,`process:${process.id}`,JSON.stringify(sourceSnapshot(process)),process.name,JSON.stringify({problem:process.details.bottleneck||'',proposal:process.details.ai_opportunity})]);created+=result.rowCount;
  }
  return {created,existing:processes.length-created};
 });
 const save=async(owner,args)=>{
  const values=opportunityValues(args),revision=mapRevision(args.revision);
  return transaction(owner,args.infrastructure_id,async db=>{
   let found=null;
   if(args.id){found=(await db.query('SELECT * FROM aln_business_opportunities WHERE id=$1 AND owner_email=$2 AND infrastructure_id=$3 FOR UPDATE',[businessId(args.id),owner,args.infrastructure_id])).rows[0];if(!found)throw businessError('Oportunidade indisponível.',404);}
   if((found?.revision||0)!==revision)throw businessError('Esta avaliação mudou em outra sessão. Reabra para revisar.',409);
   if(found&&found.source_process_id!==values.source_process_id)throw businessError('Preserve o vínculo de origem; crie outra oportunidade para outro processo.');
   const process=values.source_process_id?await source(owner,args.infrastructure_id,values.source_process_id,db):null;
   const keys=Object.keys(values),data=Object.values(values).map(value=>value&&typeof value==='object'?JSON.stringify(value):value);
   const row=found?(await db.query(`UPDATE aln_business_opportunities SET ${keys.map((key,i)=>`${key}=$${i+1}`).join(',')},revision=revision+1,updated_at=now() WHERE id=$${keys.length+1} AND owner_email=$${keys.length+2} RETURNING *`,[...data,found.id,owner])).rows[0]
    :(await db.query(`INSERT INTO aln_business_opportunities(owner_email,infrastructure_id,source_snapshot,${keys.join(',')}) VALUES(${[owner,args.infrastructure_id,JSON.stringify(process?sourceSnapshot(process):{}),...data].map((_,i)=>`$${i+1}`).join(',')}) RETURNING *`,[owner,args.infrastructure_id,JSON.stringify(process?sourceSnapshot(process):{}),...data])).rows[0];
   return {...row,...opportunityRating(row.scores)};
  });
 };
 return {get,importProcesses,save};
};
