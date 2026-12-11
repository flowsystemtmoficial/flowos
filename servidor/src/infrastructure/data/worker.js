import {alinhamentoPool as db} from '../../db_alinhamento.js';
import {fitflowPool} from '../../db_fitflow.js';
import {communicationsPool,communicationsLocks} from '../../communications/database.js';
import {dataSchemaReady,syncDataPage} from './runtime.js';
await dataSchemaReady();
let running=false;
const tick=async()=>{
 if(running)return;running=true;
 try{
  const next=(await db.query('SELECT id FROM infra_data_connections WHERE active=true AND next_sync_at<=now() ORDER BY next_sync_at,id LIMIT 1')).rows[0];
  if(next)await syncDataPage(next.id);
 }catch(error){console.error('[Infra dados] Sincronização pendente.',error.code||'source_failure');}
 finally{await db.query('INSERT INTO infra_data_worker_health(id,heartbeat_at) VALUES(1,now()) ON CONFLICT(id) DO UPDATE SET heartbeat_at=excluded.heartbeat_at').catch(()=>{});running=false;}
};
await tick();
const timer=setInterval(tick,2000);
const stop=async()=>{
 clearInterval(timer);
 while(running)await new Promise(resolve=>setTimeout(resolve,100));
 await Promise.all([db.end(),fitflowPool.end(),communicationsPool.end(),communicationsLocks.end()]);process.exit(0);
};
process.on('SIGTERM',stop);process.on('SIGINT',stop);
