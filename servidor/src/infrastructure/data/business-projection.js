export const dataSourceState=(row,authorized,heartbeat,now=Date.now())=>{
 if(!authorized||!row.active)return 'revoked';
 if(row.last_error)return 'error';
 if(!heartbeat||now-new Date(heartbeat).getTime()>90000)return 'unavailable';
 if(row.cursor?.run)return 'syncing';
 if(!row.last_sync_at)return 'pending';
 if(now-new Date(row.last_sync_at).getTime()>900000)return 'stale';
 return 'ready';
};
export const createBusinessDataProjection=(db,sources,ready)=>async owner=>{
 await ready();
 const rows=(await db.query(`SELECT c.*,h.heartbeat_at,
   (SELECT count(*)::int FROM infra_data_records r WHERE r.connection_id=c.id) AS record_count
   FROM infra_data_connections c LEFT JOIN infra_data_worker_health h ON h.id=1 WHERE c.owner_email=$1`,[owner])).rows;
 return Promise.all(rows.map(async row=>{
  let authorized=false,available=true;
  try{authorized=await sources[row.app]?.authorized(row);}catch{available=false;}
  const state=available?dataSourceState(row,authorized,row.heartbeat_at):'unavailable';
  const allowed=available&&authorized&&row.active;
  return {id:row.id,infrastructure_id:row.infrastructure_id,app:row.app,organization_name:row.organization_name,
   state,last_sync_at:allowed?row.last_sync_at:null,record_count:allowed?row.record_count:0,
   available_sources:allowed?Object.values(row.datasets||{}).filter(d=>d.available).length:0,
   unavailable_sources:allowed?Object.values(row.datasets||{}).filter(d=>!d.available).length:0};
 }));
};
