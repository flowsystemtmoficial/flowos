import {dataId} from './connections.js';
export const createDataService=(db,connections,sources)=>{
 const authorized=async(owner,id)=>{
  const connection=await connections.connection(owner,id);
  if(!connection)return null;
  if(!connection.active||!await sources[connection.app].authorized(connection))throw new Error('Conexão desativada ou autorização revogada. Reconecte pelo FitFlow.');
  return connection;
 };
 const overview=async(owner,args)=>{
  const connection=await connections.connection(owner,args.infrastructure_id);
  if(!connection)return {connection:null,counts:[],events:[],memory:[],datasets:[]};
  const allowed=connection.active&&await sources[connection.app].authorized(connection);
  const safe={id:connection.id,app:connection.app,organizationName:connection.organization_name,lastSyncAt:connection.last_sync_at,nextSyncAt:connection.next_sync_at,lastError:connection.last_error,syncing:Boolean(connection.cursor?.run),approvedBy:connection.approved_by,authorized:allowed};
  if(!allowed)return {connection:{...safe,lastError:'Autorização revogada. Desconecte e autorize novamente no FitFlow.'},counts:[],events:[],memory:[],datasets:[]};
  const [counts,events,memory,health]=await Promise.all([
   db.query('SELECT dataset,count(*)::int AS count,max(observed_at) AS observed_at FROM infra_data_records WHERE connection_id=$1 GROUP BY dataset',[connection.id]),
   db.query("SELECT id,dataset,source_id,kind,observed_at,coalesce(before_data->>'status',before_data->>'service_status') AS previous_status,coalesce(after_data->>'status',after_data->>'service_status') AS current_status FROM infra_data_events WHERE connection_id=$1 ORDER BY id DESC LIMIT 30",[connection.id]),
   db.query('SELECT * FROM infra_business_memory WHERE connection_id=$1 ORDER BY created_at DESC LIMIT 100',[connection.id]),
   db.query('SELECT heartbeat_at FROM infra_data_worker_health WHERE id=1'),
  ]);
  return {connection:{...safe,workerHeartbeatAt:health.rows[0]?.heartbeat_at||null},counts:counts.rows,events:events.rows,memory:memory.rows,datasets:sources[connection.app].datasets.map(d=>({id:d.id,group:d.group,...connection.datasets[d.id]}))};
 };
 const records=async(owner,args)=>{
  const connection=await authorized(owner,args.infrastructure_id);if(!connection)throw new Error('Conecte um CT primeiro.');
  if(!sources[connection.app].datasets.some(d=>d.id===args.dataset))throw new Error('Fonte inválida.');
  if(args.after&&String(args.after).length>100)throw new Error('Página inválida.');
  const rows=(await db.query('SELECT source_id,data,observed_at FROM infra_data_records WHERE connection_id=$1 AND dataset=$2 AND ($3::text IS NULL OR source_id>$3) ORDER BY source_id LIMIT 51',[connection.id,args.dataset,args.after||null])).rows;
  return {records:rows.slice(0,50),next:rows.length>50?rows[49].source_id:null};
 };
 const memory=async(owner,args)=>{
  const connection=await authorized(owner,args.infrastructure_id);if(!connection)throw new Error('Conecte um CT primeiro.');
  for(const [field,max] of [['title',160],['content',4000],['evidence',1000]])if(typeof args[field]!=='string'||!args[field].trim()||args[field].length>max)throw new Error('Informe título, conteúdo e origem da informação.');
  await db.query('INSERT INTO infra_business_memory(connection_id,title,content,evidence,approved_by) VALUES($1,$2,$3,$4,$5)',[connection.id,args.title.trim(),args.content.trim(),args.evidence.trim(),owner]);
  await db.query("INSERT INTO infra_data_audit(connection_id,actor,operation) VALUES($1,$2,'memory_approved')",[connection.id,owner]);return {success:true};
 };
 const sync=async(owner,args)=>{
  const connection=await authorized(owner,args.infrastructure_id);if(!connection)throw new Error('Conecte um CT primeiro.');
  await db.query('UPDATE infra_data_connections SET next_sync_at=now() WHERE id=$1',[connection.id]);return {scheduled:true};
 };
 const fitflowList=async scope=>(await db.query(`SELECT c.id,c.owner_email,c.organization_name,c.approved_by,c.active,c.last_sync_at,i.name AS infrastructure_name
  FROM infra_data_connections c JOIN aln_business_infrastructures i ON i.id=c.infrastructure_id WHERE c.app='fitflow' AND c.organization_id=$1`,[scope.organizationId])).rows;
 const fitflowRevoke=async(scope,args)=>{
  await db.query(`WITH removed AS (DELETE FROM infra_data_connections WHERE id=$1 AND organization_id=$2 AND app='fitflow' RETURNING infrastructure_id,organization_id)
   INSERT INTO infra_data_audit(actor,operation,details) SELECT $3,'revoked_by_ct',jsonb_build_object('infrastructureId',infrastructure_id,'organizationId',organization_id) FROM removed`,[dataId(args.id),scope.organizationId,scope.actor]);return {success:true};
 };
 return {overview,records,memory,sync,fitflowList,fitflowRevoke};
};
