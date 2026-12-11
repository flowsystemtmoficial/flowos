import test from 'node:test';
import assert from 'node:assert/strict';
import pg from 'pg';
import {randomUUID} from 'node:crypto';
import {readFile} from 'node:fs/promises';
import {createDataSchema} from '../src/infrastructure/data/schema.js';
import {createDataConnections} from '../src/infrastructure/data/connections.js';
import {createDataService} from '../src/infrastructure/data/service.js';
import {createDataSync} from '../src/infrastructure/data/sync.js';
import {createFitflowDataSource} from '../src/infrastructure/data/fitflow-source.js';
import {createBusinessDataProjection} from '../src/infrastructure/data/business-projection.js';

const urls=[process.env.TEST_COMMUNICATIONS_DATABASE_URL,process.env.TEST_FITFLOW_DATABASE_URL];
test('dados de infraestrutura: autorização, histórico, contexto, isolamento e revogação',{skip:urls.some(url=>!url)},async t=>{
 for(const url of urls)if(!new URL(url).pathname.startsWith('/test_'))throw new Error('Use bancos test_ isolados.');
 const db=new pg.Pool({connectionString:urls[0],max:4}),fit=new pg.Pool({connectionString:urls[1],max:2});
 const owner=`data-${randomUUID()}@example.test`,admin=`admin-${randomUUID()}@example.test`,org=randomUUID(),foreignOrg=randomUUID(),infra=randomUUID(),member=randomUUID(),payment=randomUUID(),channel=randomUUID();
 const source=createFitflowDataSource(fit,db),sources={fitflow:source};
 const links=createDataConnections(db,sources),service=createDataService(db,links,sources),sync=createDataSync(db,sources);
 let connection;
 const cycle=async()=>{for(let i=0;i<100;i++){const result=await sync(connection.id);if(result.finished)return;}throw new Error('Ciclo não concluiu.');};
 try{
  for(const name of ['communications','instagram'])await db.query(await readFile(new URL(`../scripts/migrations/${name}.sql`,import.meta.url),'utf8'));
  await fit.query(`CREATE TABLE IF NOT EXISTS organizations(id uuid PRIMARY KEY,name text,slug text);
   CREATE TABLE IF NOT EXISTS users(id uuid PRIMARY KEY,email text,organization_id uuid,role text);
   CREATE TABLE IF NOT EXISTS members(id uuid PRIMARY KEY,organization_id uuid,name text,status text);
   CREATE TABLE IF NOT EXISTS payments(id uuid PRIMARY KEY,organization_id uuid,member_id uuid,type text,status text,expected_amount integer,paid_amount integer,due_date timestamptz,paid_at timestamptz);`);
  await createDataSchema(db)();await createDataSchema(db)();
  await db.query('INSERT INTO aln_business_infrastructures(id,owner_email,name) VALUES($1,$2,$3)',[infra,owner,'Infra dados fictícia']);
  await fit.query("ALTER TABLE members ADD COLUMN IF NOT EXISTS cpf text;ALTER TABLE organizations ADD COLUMN IF NOT EXISTS mercadopago_access_token text");
  await fit.query("INSERT INTO organizations(id,name,slug,mercadopago_access_token) VALUES($1,'CT dados fictício','dados-ficticio','NUNCA_COPIAR')",[org]);
  await fit.query("INSERT INTO users(id,email,organization_id,role) VALUES($1,$2,$3,'Admin')",[randomUUID(),admin,org]);
  await fit.query("INSERT INTO members(id,organization_id,name,status,cpf) VALUES($1,$2,'Aluno dados fictício','active','NUNCA_COPIAR')",[member,org]);
  await fit.query("INSERT INTO members(id,organization_id,name,status) VALUES($1,$2,'FORA_DO_CT','active')",[randomUUID(),foreignOrg]);
  await fit.query("INSERT INTO payments(id,organization_id,member_id,type,status,expected_amount,due_date) VALUES($1,$2,$3,'monthly','pending',8000,now())",[payment,org,member]);
  await db.query("INSERT INTO comm_channels(id,app,organization_id,instance) VALUES($1,'fitflow',$2,$3)",[channel,org,`data-${org}`]);
  const chat=randomUUID();await db.query("INSERT INTO comm_conversations(id,channel_id,remote_jid,service_status,business_state) VALUES($1,$2,'5588999999999@s.whatsapp.net','new_interest','{\"kind\":\"lead\"}')",[chat,channel]);
  await t.test('código único expira, exige dono e administrador atual',async()=>{
   await assert.rejects(links.request('other@example.test',infra),/indisponível/);
   await assert.rejects(links.preview('inválido'),/inválido/);
   const expired=await links.request(owner,infra);await db.query('UPDATE infra_data_requests SET expires_at=now()-interval \'1 second\' WHERE infrastructure_id=$1',[infra]);await assert.rejects(links.preview(expired.code),/expirado/);
   const request=await links.request(owner,infra);
   await assert.rejects(links.approve({actor:admin,organizationId:foreignOrg},request.code),/sem acesso/);
   const attempts=await Promise.allSettled([links.approve({actor:admin,organizationId:org},request.code),links.approve({actor:admin,organizationId:org},request.code)]);
   assert.equal(attempts.filter(result=>result.status==='fulfilled').length,1);
   connection=await links.connection(owner,infra);assert.equal(connection.organization_id,org);
  });
  await t.test('importa dados reais permitidos sem misturar CT nem copiar credenciais',async()=>{
   await cycle();
   const records=await service.records(owner,{infrastructure_id:infra,dataset:'members'});
   assert.equal(records.records.length,1);assert.equal(records.records[0].data.name,'Aluno dados fictício');
   const all=(await db.query('SELECT data FROM infra_data_records WHERE connection_id=$1',[connection.id])).rows;
   assert.ok(!JSON.stringify(all).includes('NUNCA_COPIAR'));assert.ok(!JSON.stringify(all).includes('FORA_DO_CT'));
   const overview=await service.overview(owner,{infrastructure_id:infra});assert.ok(overview.connection.lastSyncAt);assert.equal(overview.counts.find(row=>row.dataset==='leads').count,1);
   await assert.rejects(service.overview('other@example.test',{infrastructure_id:infra}),/indisponível/);
   await assert.rejects(service.records(owner,{infrastructure_id:infra,dataset:'users'}),/inválida/);
  });
  await t.test('paginação nativa não perde registros e falha retoma sem publicar lote parcial',async()=>{
   await db.query("INSERT INTO comm_audit(channel_id,actor,action,details) VALUES($1,'contact','lead_ready',$2)",[channel,{conversationId:chat}]);
   await db.query("UPDATE comm_conversations SET service_status='resolved',business_state='{}' WHERE id=$1",[chat]);
   assert.equal((await source.read(connection,'leads',null,100)).rows.length,1);
   assert.ok((await source.read(connection,'leads',null,100)).rows[0].lead_qualified_at);
   await fit.query("INSERT INTO members(id,organization_id,name,status) SELECT gen_random_uuid(),$1,'Aluno lote '||n,'active' FROM generate_series(1,105) n",[org]);
   const first=await source.read(connection,'members',null,100),second=await source.read(connection,'members',String(first.rows.at(-1).id),100);
   assert.equal(first.rows.length,100);assert.equal(second.rows.length,6);assert.equal(new Set([...first.rows,...second.rows].map(row=>row.id)).size,106);
   const before=(await db.query('SELECT count(*)::int AS n FROM infra_data_records WHERE connection_id=$1',[connection.id])).rows[0].n;
   const fault=createDataSync(db,{fitflow:{...source,read:async()=>{throw new Error('Falha fictícia de origem');}}});
   await assert.rejects(fault(connection.id),/fictícia/);
   assert.equal((await db.query('SELECT count(*)::int AS n FROM infra_data_records WHERE connection_id=$1',[connection.id])).rows[0].n,before);
   await cycle();
   assert.equal((await db.query("SELECT count(*)::int AS n FROM infra_data_records WHERE connection_id=$1 AND dataset='members'",[connection.id])).rows[0].n,106);
  });
  await t.test('repetição não duplica eventos; pagamento e exclusão têm histórico observado',async()=>{
   const before=(await db.query('SELECT count(*)::int AS n FROM infra_data_events WHERE connection_id=$1',[connection.id])).rows[0].n;
   await cycle();assert.equal((await db.query('SELECT count(*)::int AS n FROM infra_data_events WHERE connection_id=$1',[connection.id])).rows[0].n,before);
   await fit.query("UPDATE payments SET status='paid',paid_amount=8000,paid_at=now() WHERE id=$1",[payment]);await cycle();
   const event=(await db.query("SELECT * FROM infra_data_events WHERE connection_id=$1 AND dataset='payments' AND kind='changed'",[connection.id])).rows[0];
   assert.equal(event.before_data.status,'pending');assert.equal(event.after_data.status,'paid');
   await db.query('DELETE FROM comm_conversations WHERE id=$1',[chat]);await cycle();
   assert.ok((await db.query("SELECT 1 FROM infra_data_events WHERE connection_id=$1 AND dataset='leads' AND kind='removed'",[connection.id])).rowCount);
  });
  await t.test('memória exige evidência e fica separada das mensagens',async()=>{
   await assert.rejects(service.memory(owner,{infrastructure_id:infra,title:'Política',content:'Regra'}),/origem/);
   await service.memory(owner,{infrastructure_id:infra,title:'Política fictícia',content:'Conferir pagamento na origem',evidence:'Administrador no teste'});
   assert.equal((await service.overview(owner,{infrastructure_id:infra})).memory.length,1);
  });
  await t.test('revogação de cargo bloqueia consultas e sincronização imediatamente',async()=>{
   await db.query('INSERT INTO infra_data_worker_health(id,heartbeat_at) VALUES(1,now()) ON CONFLICT(id) DO UPDATE SET heartbeat_at=now()');
   const projection=createBusinessDataProjection(db,sources,async()=>{});
   const modules=await projection(owner);assert.equal(modules.length,1);assert.equal(modules[0].state,'ready');assert.ok(modules[0].record_count>0);
   assert.equal((await projection('other@example.test')).length,0);
   await fit.query("UPDATE users SET role='Employee' WHERE email=$1",[admin]);
   assert.equal((await projection(owner))[0].state,'revoked');assert.equal((await projection(owner))[0].record_count,0);
   await assert.rejects(service.records(owner,{infrastructure_id:infra,dataset:'payments'}),/revogada/);
   assert.equal((await sync(connection.id)).disabled,true);
   await links.revoke(owner,infra);
   assert.equal((await projection(owner)).length,0);
   assert.equal((await db.query('SELECT count(*)::int AS n FROM infra_data_records WHERE connection_id=$1',[connection.id])).rows[0].n,0);
   assert.equal((await fit.query('SELECT status FROM payments WHERE id=$1',[payment])).rows[0].status,'paid');
  });
 }finally{await Promise.all([db.end(),fit.end()]);}
});
