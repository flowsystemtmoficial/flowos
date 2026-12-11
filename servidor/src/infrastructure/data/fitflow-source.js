import {fitflowDatasets} from './fitflow-datasets.js';
export const createFitflowDataSource=(fitflow,communications)=>({
 datasets:fitflowDatasets,
 authorized:async connection=>{
   const rows=(await fitflow.query('SELECT organization_id,role FROM users WHERE lower(email)=lower($1)',[connection.approved_by])).rows;
   return rows.length===1&&rows[0].organization_id===connection.organization_id&&/^(admin|fitflow_admin|owner|dono)$/i.test(rows[0].role);
 },
 organization:async id=>(await fitflow.query('SELECT id,name FROM organizations WHERE id=$1',[id])).rows[0],
 read:async(connection,dataset,after,limit=250)=>{
   const spec=fitflowDatasets.find(item=>item.id===dataset);
   if(!spec)throw new Error('Fonte não suportada.');
   const pool=spec.db==='communications'?communications:fitflow;
   if(!pool)return {available:false,rows:[]};
   const metadata=(await pool.query("SELECT column_name,data_type FROM information_schema.columns WHERE table_schema='public' AND table_name=$1",[spec.table])).rows;
   const columns=metadata.map(row=>row.column_name);
   if(!columns.length)return {available:false,rows:[]};
   const fields=spec.fields.split(' ').filter(field=>columns.includes(field));
   if(!fields.includes('id'))throw new Error('Fonte sem identificador.');
   let scope=spec.scope==='organization'?'t.id=$1':'t.organization_id=$1';
   if(spec.scope==='channel')scope="t.channel_id IN (SELECT id FROM comm_channels WHERE app='fitflow' AND organization_id=$1)";
   if(spec.leads)scope+=" AND (t.service_status='new_interest' OR t.business_state->>'kind'='lead' OR EXISTS(SELECT 1 FROM comm_audit a WHERE a.channel_id=t.channel_id AND a.action='lead_ready' AND a.details->>'conversationId'=t.id::text))";
   if(spec.id==='channels')scope="t.app='fitflow' AND t.organization_id=$1";
   if(spec.scope==='members')scope='t.member_id IN (SELECT id FROM members WHERE organization_id=$1)';
   if(spec.scope==='orders')scope='t.order_id IN (SELECT id FROM store_orders WHERE organization_id=$1)';
   if(spec.scope==='events')scope='t.event_id IN (SELECT id FROM fit_events WHERE organization_id=$1)';
   if(!spec.scope&&!columns.includes('organization_id'))throw new Error('Fonte sem organização.');
   const type=metadata.find(row=>row.column_name==='id').data_type;
   const native=['uuid','bigint','integer'].includes(type);
   const id=native?'t.id':'t.id::text',cursor=native?`$2::${type}`:'$2::text';
   const member=columns.includes('member_id')?'member_id':columns.includes('student_id')?'student_id':null;
   let context=spec.db!=='communications'&&member?`,(SELECT name FROM members WHERE id=t.${member} AND organization_id=$1) AS member_name`:'';
   if(spec.leads)context+=",(SELECT min(created_at) FROM comm_audit a WHERE a.channel_id=t.channel_id AND a.action='lead_ready' AND a.details->>'conversationId'=t.id::text) AS lead_qualified_at";
   const rows=(await pool.query(`SELECT ${fields.map(field=>`t."${field}"`).join(',')}${context} FROM "${spec.table}" t WHERE ${scope} AND ($2::text IS NULL OR ${id}>${cursor}) ORDER BY ${id} LIMIT $3`,[connection.organization_id,after||null,limit])).rows;
   return {available:true,rows};
 },
});
