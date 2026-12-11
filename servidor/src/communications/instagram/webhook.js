import express from 'express';
import {randomUUID,timingSafeEqual} from 'node:crypto';
import {communicationsPool as db} from '../database.js';
import {conversation} from '../repository.js';
import {instagramAddress,instagramConfig,validSignature} from './config.js';
import {completeInstagramConnection} from './connection.js';
import {syncInstagramProfile} from './delivery.js';

export const instagramRouter=express.Router();
instagramRouter.get('/integrations/instagram/data-deletion',(_req,res)=>res.type('html').send('<!doctype html><html lang="pt-BR"><meta charset="utf-8"><title>Dados do Instagram</title><body><h1>Remover dados do Instagram no FitFlow</h1><p>O administrador do CT pode abrir Configuração da Operação → Instagram → Excluir dados do Instagram para remover a autorização e o histórico desse canal no sistema. Para solicitar remoção de uma conversa como participante, procure o administrador do CT com o qual conversou.</p><p>A exclusão local não apaga mensagens no próprio Instagram. Para revogar também as permissões do aplicativo, use as configurações de aplicativos e sites do Instagram.</p></body></html>'));
instagramRouter.get('/webhook/instagram',(req,res)=>{
  const token=instagramConfig().verifyToken,supplied=req.query['hub.verify_token'];
  if(!token||typeof supplied!=='string'||supplied.length>512)return res.sendStatus(403);
  const a=Buffer.from(token),b=Buffer.from(supplied);
  if(req.query['hub.mode']!=='subscribe'||a.length!==b.length||!timingSafeEqual(a,b)||typeof req.query['hub.challenge']!=='string')return res.sendStatus(403);
  return res.type('text/plain').send(req.query['hub.challenge']);
});
export const persistInstagramEvent=async(entryId,event)=>{
  if(!/^\d{1,30}$/.test(String(entryId)))return;
  const channel=(await db.query("SELECT c.*,a.account_id,a.connected_at FROM comm_channels c JOIN comm_instagram_accounts a ON a.channel_id=c.id WHERE c.provider='instagram' AND a.account_id=$1",[String(entryId)])).rows[0];
  if(!channel)return;
  const echo=event.message?.is_echo===true;
  if(String(echo?event.sender?.id:event.recipient?.id)!==channel.account_id)return;
  const user=String(echo?event.recipient?.id:event.sender?.id||'');
  if(user===channel.account_id||!/^\d{1,30}$/.test(user))return;
  const timestamp=Number(event.timestamp);
  if(!Number.isFinite(timestamp)||timestamp<=0||timestamp>Date.now()+300000)return;
  const at=new Date(Math.min(timestamp,Date.now())),chat=await conversation(channel,instagramAddress(channel.account_id,user));
  const history=Boolean(channel.connected_at&&at<new Date(channel.connected_at)||Date.now()-timestamp>86400000);
  const mid=event.message?.mid||event.postback?.mid;
  const eventKey=event.read?`read:${user}:${event.read.mid||timestamp}`:typeof mid==='string'&&mid.length<=512?`${echo?'echo':'message'}:${mid}`:null;
  if(!eventKey)return;
  const client=await db.connect();let manual=false;
  try{
    await client.query('BEGIN');
    const inserted=await client.query('INSERT INTO comm_instagram_events(id,channel_id,event_key,payload) VALUES($1,$2,$3,$4) ON CONFLICT DO NOTHING RETURNING id',[randomUUID(),channel.id,eventKey,event]);
    if(!inserted.rowCount){await client.query('COMMIT');return;}
    if(event.read){await client.query("UPDATE comm_messages SET status='read' WHERE channel_id=$1 AND conversation_id=$2 AND direction='out' AND status IN ('sent','delivered') AND provider_id=$3",[channel.id,chat.id,event.read.mid||null]);}
    else if(echo){
      const matched=await client.query('SELECT id FROM comm_messages WHERE channel_id=$1 AND provider_id=$2',[channel.id,mid]);
      if(!matched.rowCount){
        const sending=await client.query("SELECT id FROM comm_messages WHERE channel_id=$1 AND conversation_id=$2 AND status IN ('sending','uncertain') AND body=$3 AND created_at>now()-interval '10 minutes' ORDER BY created_at LIMIT 1 FOR UPDATE",[channel.id,chat.id,event.message?.text||'']);
        if(sending.rowCount)await client.query("UPDATE comm_messages SET provider_id=$2,status='sent',processed_at=now() WHERE id=$1",[sending.rows[0].id,mid]);
        else{await client.query("INSERT INTO comm_messages(id,channel_id,conversation_id,provider_id,direction,kind,body,status,source,created_at,processed_at) VALUES($1,$2,$3,$4,'out','text',$5,'sent',$6,$7,now()) ON CONFLICT DO NOTHING",[randomUUID(),channel.id,chat.id,mid,String(event.message?.text||'Anexo enviado pelo Instagram').slice(0,4000),history?'instagram_history':'instagram_manual',at]);manual=!history;}
      }
    }else{
      const payload=event.message?.quick_reply?.payload||event.postback?.payload;
      const choices={'ig:menu:schedule':'1','ig:menu:plans':'2','ig:menu:app':'3','ig:menu:human':'4','ig:menu:billing':'5','ig:menu:lead':'6'};
      const body=choices[payload]||event.message?.text||(event.message?.attachments?'Anexo recebido no Instagram':'');
      if(body){
        await client.query("INSERT INTO comm_messages(id,channel_id,conversation_id,provider_id,direction,kind,body,status,source,created_at,provider_timestamp,processed_at) VALUES($1,$2,$3,$4,'in',$5,$6,'received',$7,$8,$8,$9) ON CONFLICT DO NOTHING",[randomUUID(),channel.id,chat.id,mid,event.message?.attachments?'attachment':'text',String(body).slice(0,4000),history?'instagram_history':'instagram',at,history?new Date():null]);
      }
    }
    if(manual)await client.query("UPDATE comm_conversations SET mode='human',pending_reason='Administrador respondeu pelo Instagram',service_status='waiting_team',updated_at=now() WHERE id=$1",[chat.id]);
    await client.query('COMMIT');
    if(!chat.contact_name || !chat.profile_picture_url){
      syncInstagramProfile(channel,chat,user).catch(()=>{});
    }
  }catch(error){await client.query('ROLLBACK');throw error;}finally{client.release();}
};
instagramRouter.post('/webhook/instagram',express.raw({type:'application/json',limit:'1mb'}),async(req,res)=>{
  const cfg=instagramConfig();
  const sig=req.headers['x-hub-signature-256'];
  const ok=validSignature(req.body,sig,cfg.webhookSecret)||validSignature(req.body,sig,cfg.clientSecret);
  if(!ok){
    console.warn('[Instagram webhook] Assinatura inválida no webhook.');
    return res.sendStatus(401);
  }
  let payload;try{payload=JSON.parse(req.body.toString('utf8'));}catch{return res.sendStatus(400);}
  if(payload.object!=='instagram')return res.sendStatus(200);
  if(!Array.isArray(payload.entry)||payload.entry.length>100||payload.entry.some(entry=>!Array.isArray(entry.messaging)||entry.messaging.length>100))return res.sendStatus(400);
  try{for(const entry of payload.entry||[])for(const event of entry.messaging||[])await persistInstagramEvent(entry.id,event);return res.sendStatus(200);}
  catch(error){console.error('[Instagram webhook] Falha ao persistir evento.',error.code||'storage',error.message);return res.sendStatus(503);}
});
instagramRouter.get('/auth/instagram/callback',async(req,res)=>{
  res.set('Cache-Control','no-store');res.set('Referrer-Policy','no-referrer');
  try{await completeInstagramConnection(req.query);return res.type('html').send('<!doctype html><html lang="pt-BR"><meta charset="utf-8"><title>Instagram conectado</title><body><h1>Instagram conectado</h1><p>Volte ao sistema e ative o atendimento nas configurações.</p></body></html>');}
  catch(error){console.error('[Instagram conexão] Autorização não concluída.',error.providerCode||error.code||'oauth');return res.status(400).type('html').send('<!doctype html><html lang="pt-BR"><meta charset="utf-8"><title>Conexão não concluída</title><body><h1>Conexão não concluída</h1><p>Volte ao sistema e inicie novamente. Confira as permissões e o perfil profissional na Meta.</p></body></html>');}
});
