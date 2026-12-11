import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID,randomBytes,createHmac} from 'node:crypto';
import express from 'express';
import jwt from 'jsonwebtoken';

const enabled=Boolean(process.env.TEST_COMMUNICATIONS_DATABASE_URL&&process.env.TEST_FITFLOW_DATABASE_URL);
test('Instagram: OAuth, isolamento, webhook, regras, janela, intervenção e falhas',{skip:!enabled},async t=>{
  for(const url of [process.env.TEST_COMMUNICATIONS_DATABASE_URL,process.env.TEST_FITFLOW_DATABASE_URL])if(!new URL(url).pathname.startsWith('/test_'))throw new Error('Use bancos test_ isolados.');
  const env={COMMUNICATIONS_DATABASE_URL:process.env.TEST_COMMUNICATIONS_DATABASE_URL,FITFLOW_DATABASE_URL:process.env.TEST_FITFLOW_DATABASE_URL,JWT_SECRET:'instagram-fixture-jwt',INSTAGRAM_CLIENT_ID:'123456',INSTAGRAM_CLIENT_SECRET:'fixture-instagram-secret',META_APP_SECRET:'fixture-meta-secret',INSTAGRAM_WEBHOOK_VERIFY_TOKEN:'fixture-verify',INSTAGRAM_TOKEN_ENCRYPTION_KEY:randomBytes(32).toString('base64'),INSTAGRAM_API_VERSION:'v25.0',INSTAGRAM_REDIRECT_URI:'https://fixture.example.test/auth/instagram/callback'};
  Object.assign(process.env,env);
  const {communicationsPool:db,communicationsLocks:locks,migrateCommunications}=await import('../src/communications/database.js');
  const {fitflowPool:fit}=await import('../src/db_fitflow.js');
  const repo=await import('../src/communications/repository.js'),connection=await import('../src/communications/instagram/connection.js'),processor=await import('../src/communications/instagram/processor.js');
  const {instagramRouter,persistInstagramEvent}=await import('../src/communications/instagram/webhook.js');
  const {communicationsQueries,communicationsMutations}=await import('../src/routes/communications_routes.js');
  const org=randomUUID(),otherOrg=randomUUID(),email=`ig-${randomUUID()}@example.test`;
  const scope={app:'fitflow',organizationId:org,actor:email};
  const actor={headers:{authorization:'Bearer '+jwt.sign({email},process.env.JWT_SECRET)},body:{}};
  const account='17841400000012345',user='19000000000000001';let server,channel,chat;
  const api={exchange:async()=>({access_token:'fixture-long-token',expires_in:60*86400}),profile:async()=>({user_id:account,username:'fixture_ct'}),subscribe:async()=>({success:true})};
  try{
    await migrateCommunications();await migrateCommunications();
    await fit.query("INSERT INTO organizations(id,name,slug) VALUES($1,'CT Instagram Fictício','ct-fixture')",[org]);
    await fit.query("INSERT INTO users(id,email,role,organization_id) VALUES($1,$2,'Admin',$3)",[randomUUID(),email,org]);
    await fit.query("INSERT INTO fit_plans(id,organization_id,name,price_cents,duration_days,active) VALUES($1,$2,'Mensal fictício',8000,30,true)",[randomUUID(),org]);
    await repo.ensureChannel(scope);channel=await repo.ensureChannel({...scope,provider:'instagram'});
    assert.notEqual(channel.id,(await repo.getChannel(scope)).id);
    const app=express();app.use(instagramRouter);server=await new Promise(resolve=>{const started=app.listen(0,'127.0.0.1',()=>resolve(started));});
    const post=async(event,signature=true)=>{const raw=JSON.stringify({object:'instagram',entry:[{id:account,messaging:[event]}]});return fetch(`http://127.0.0.1:${server.address().port}/webhook/instagram`,{method:'POST',headers:{'Content-Type':'application/json','x-hub-signature-256':signature?'sha256='+createHmac('sha256',process.env.META_APP_SECRET).update(raw).digest('hex'):'sha256=invalid'},body:raw});};
    await t.test('OAuth é único, vinculado ao administrador e não ativa o bot',async()=>{
      const start=await connection.startInstagramConnection(scope),state=new URL(start.url).searchParams.get('state');
      assert.equal((await connection.instagramConfiguration(scope)).connected,false);
      await connection.completeInstagramConnection({state,code:'fixture-code'},api);
      await assert.rejects(connection.completeInstagramConnection({state,code:'fixture-code'},api),/utilizada/);
      const config=await connection.instagramConfiguration(scope);assert.equal(config.connected,true);assert.equal(config.enabled,false);assert.equal(JSON.stringify(config).includes('fixture-long-token'),false);
      const canceled=await connection.startInstagramConnection(scope);await connection.disconnectInstagram(scope);
      await assert.rejects(connection.completeInstagramConnection({state:new URL(canceled.url).searchParams.get('state'),code:'fixture-code'},api),/utilizada/);
      const retry=await connection.startInstagramConnection(scope);await connection.completeInstagramConnection({state:new URL(retry.url).searchParams.get('state'),code:'fixture-code'},api);
      await communicationsMutations['communications:updateInstagramConfig'](actor,{enabled:true});channel=await repo.getChannel({...scope,provider:'instagram'});
    });
    await t.test('webhook persiste antes do sucesso, deduplica e rejeita assinatura inválida',async()=>{
      const event={sender:{id:user},recipient:{id:account},timestamp:Date.now(),message:{mid:'ig-fixture-1',text:'Planos'}};
      assert.equal((await post(event,false)).status,401);assert.equal((await post(event)).status,200);assert.equal((await post(event)).status,200);
      assert.equal((await db.query("SELECT count(*)::int AS n FROM comm_messages WHERE channel_id=$1 AND provider_id='ig-fixture-1'",[channel.id])).rows[0].n,1);
      chat=(await db.query('SELECT * FROM comm_conversations WHERE channel_id=$1',[channel.id])).rows[0];
      const incoming=(await db.query("SELECT * FROM comm_messages WHERE channel_id=$1 AND provider_id='ig-fixture-1'",[channel.id])).rows[0];
      await processor.processInstagramIncoming(channel,incoming);await processor.processInstagramIncoming(channel,incoming);
      const reply=(await db.query("SELECT * FROM comm_messages WHERE conversation_id=$1 AND direction='out'",[chat.id])).rows;
      assert.equal(reply.length,1);assert.match(reply[0].body,/80,00/);
      assert.equal((await communicationsQueries['communications:listConversations'](actor,{provider:'all'})).filter(c=>c.provider==='instagram').length,1);
      const other=await repo.ensureChannel({app:'fitflow',organizationId:otherOrg,provider:'instagram'});
      await assert.rejects(repo.scopedConversation(other,chat.id),/não encontrada/);
      const scoped=await communicationsQueries['communications:listMessages'](actor,{conversationId:chat.id});assert.equal(scoped.length,2);
    });
    await t.test('envio e eco do bot não pausam; resposta nativa do administrador pausa',async()=>{
      const outgoing=(await db.query("SELECT * FROM comm_messages WHERE channel_id=$1 AND status='queued'",[channel.id])).rows[0];
      let sends=0;
      await processor.sendInstagramQueued(channel,outgoing,{send:async()=>{sends++;return {message_id:'ig-fixture-out'};}});assert.equal(sends,1);
      await persistInstagramEvent(account,{sender:{id:account},recipient:{id:user},timestamp:Date.now(),message:{mid:'ig-fixture-out',is_echo:true,text:outgoing.body}});
      assert.equal((await repo.scopedConversation(channel,chat.id)).mode,'automatic');
      await persistInstagramEvent(account,{sender:{id:account},recipient:{id:user},timestamp:Date.now(),message:{mid:'ig-human-out',is_echo:true,text:'Resposta manual fictícia'}});
      assert.equal((await repo.scopedConversation(channel,chat.id)).mode,'human');
      await communicationsMutations['communications:setConversationMode'](actor,{conversationId:chat.id,mode:'automatic'});
    });
    await t.test('janela expirada e eventos históricos não provocam envio',async()=>{
      await db.query("UPDATE comm_messages SET created_at=now()-interval '25 hours' WHERE channel_id=$1 AND direction='in'",[channel.id]);
      await assert.rejects(communicationsMutations['communications:sendReply'](actor,{conversationId:chat.id,text:'Não enviar'}),/janela/);
      await persistInstagramEvent(account,{sender:{id:'19000000000000002'},recipient:{id:account},timestamp:Date.now()-2*86400000,message:{mid:'ig-old',text:'Olá antigo'}});
      const old=(await db.query("SELECT * FROM comm_messages WHERE channel_id=$1 AND provider_id='ig-old'",[channel.id])).rows[0];assert.equal(old.source,'instagram_history');assert.ok(old.processed_at);
    });
    await t.test('timeout não é repetido e desligar cancela a fila',async()=>{
      await db.query("UPDATE comm_messages SET created_at=now() WHERE channel_id=$1 AND direction='in' AND source='instagram'",[channel.id]);
      await communicationsMutations['communications:setConversationMode'](actor,{conversationId:chat.id,mode:'automatic'});
      await db.query("UPDATE comm_messages SET processed_at=now()-interval '10 seconds' WHERE channel_id=$1 AND direction='out'",[channel.id]);
      const queued=await repo.queueMessage(channel,chat,'Resposta fictícia',{source:'instagram_rules'});let sends=0;
      const provider={send:async()=>{sends++;throw new Error('Timeout fictício');}};
      await processor.sendInstagramQueued(channel,queued,provider);await processor.sendInstagramQueued(channel,queued,provider);
      assert.equal(sends,1);assert.equal((await db.query('SELECT status FROM comm_messages WHERE id=$1',[queued.id])).rows[0].status,'uncertain');
      const pending=await repo.queueMessage(channel,chat,'Não enviar',{source:'manual'});
      await communicationsMutations['communications:updateInstagramConfig'](actor,{enabled:false});assert.equal((await db.query('SELECT status FROM comm_messages WHERE id=$1',[pending.id])).rows[0].status,'cancelled');
    });
    await t.test('exclusão confirmada preserva o WhatsApp do CT',async()=>{
      await assert.rejects(communicationsMutations['communications:purgeInstagramData'](actor,{confirmed:false}),/Confirme/);
      const whatsapp=await repo.getChannel(scope);
      await communicationsMutations['communications:purgeInstagramData'](actor,{confirmed:true});
      assert.equal((await db.query('SELECT count(*)::int AS n FROM comm_messages WHERE channel_id=$1',[channel.id])).rows[0].n,0);
      assert.equal((await repo.getChannel(scope)).id,whatsapp.id);
    });
  }finally{
    if(channel)await db.query('UPDATE comm_channels SET enabled=false WHERE id=$1',[channel.id]);
    if(server)await new Promise(resolve=>server.close(resolve));await Promise.all([db.end(),locks.end(),fit.end()]);
  }
});
