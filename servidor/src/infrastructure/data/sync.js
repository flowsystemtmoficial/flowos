import {randomUUID,createHash} from 'node:crypto';
export const recordDigest=value=>createHash('sha256').update(JSON.stringify(value)).digest('hex');
export const createDataSync=(db,sources)=>async connectionId=>{
 const client=await db.connect();
 try{
  const locked=(await client.query('SELECT pg_try_advisory_lock(hashtextextended($1,0)) AS ok',[`infra-data:${connectionId}`])).rows[0].ok;
  if(!locked)return {busy:true};
  try{
   const connection=(await client.query('SELECT * FROM infra_data_connections WHERE id=$1 AND active=true',[connectionId])).rows[0];
   if(!connection)return {disabled:true};
   const source=sources[connection.app];
   if(!source||!await source.authorized(connection)){
    await client.query("UPDATE infra_data_connections SET active=false,last_error='Autorização do administrador precisa ser renovada.' WHERE id=$1",[connectionId]);return {disabled:true};
   }
   const cursor=connection.cursor?.run?connection.cursor:{index:0,after:null,run:randomUUID()};
   const dataset=source.datasets[cursor.index];
   const page=await source.read(connection,dataset.id,cursor.after,100);
   await client.query('BEGIN');
   // Serializa revogação e publicação da página: uma revogação nunca repovoa dados excluídos.
   const active=(await client.query('SELECT active FROM infra_data_connections WHERE id=$1 FOR UPDATE',[connectionId])).rows[0]?.active;
   if(!active){await client.query('ROLLBACK');return {disabled:true};}
   for(const row of page.rows){
    const id=String(row.id),data=JSON.parse(JSON.stringify(row)),digest=recordDigest(data);
    const previous=(await client.query('SELECT data,digest FROM infra_data_records WHERE connection_id=$1 AND dataset=$2 AND source_id=$3',[connectionId,dataset.id,id])).rows[0];
    if(previous?.digest!==digest)await client.query('INSERT INTO infra_data_events(connection_id,dataset,source_id,kind,before_data,after_data) VALUES($1,$2,$3,$4,$5,$6)',[connectionId,dataset.id,id,previous?'changed':'imported',previous?.data||null,data]);
    await client.query(`INSERT INTO infra_data_records(connection_id,dataset,source_id,data,digest,seen_run) VALUES($1,$2,$3,$4,$5,$6)
      ON CONFLICT(connection_id,dataset,source_id) DO UPDATE SET data=excluded.data,digest=excluded.digest,seen_run=excluded.seen_run,observed_at=now()`,[connectionId,dataset.id,id,data,digest,cursor.run]);
   }
   const complete=page.rows.length<100;
   if(complete&&page.available){
    await client.query(`INSERT INTO infra_data_events(connection_id,dataset,source_id,kind,before_data)
      SELECT connection_id,dataset,source_id,'removed',data FROM infra_data_records WHERE connection_id=$1 AND dataset=$2 AND seen_run<>$3`,[connectionId,dataset.id,cursor.run]);
    await client.query('DELETE FROM infra_data_records WHERE connection_id=$1 AND dataset=$2 AND seen_run<>$3',[connectionId,dataset.id,cursor.run]);
   }
   const next=complete?{index:cursor.index+1,after:null,run:cursor.run}:{...cursor,after:String(page.rows.at(-1).id)};
   const finished=next.index>=source.datasets.length;
   const datasets={...connection.datasets,[dataset.id]:{group:dataset.group,available:page.available,checkedAt:new Date().toISOString()}};
   await client.query(`UPDATE infra_data_connections SET cursor=$2,datasets=$3,last_error=NULL,
     last_sync_at=CASE WHEN $4 THEN now() ELSE last_sync_at END,next_sync_at=CASE WHEN $4 THEN now()+interval '5 minutes' ELSE now() END WHERE id=$1`,[connectionId,finished?{}:next,datasets,finished]);
   await client.query('COMMIT');return {dataset:dataset.id,records:page.rows.length,finished};
  }catch(error){await client.query('ROLLBACK');await client.query("UPDATE infra_data_connections SET last_error='Sincronização interrompida; nova tentativa agendada.',next_sync_at=now()+interval '5 minutes' WHERE id=$1",[connectionId]);throw error;}
  finally{await client.query('SELECT pg_advisory_unlock(hashtextextended($1,0))',[`infra-data:${connectionId}`]);}
 }finally{client.release();}
};
