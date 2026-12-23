import {randomBytes,createHash} from 'node:crypto';
import {communicationsPool as db} from '../database.js';
import {getBusinessAdapter} from '../adapters.js';
import {ensureChannel,audit} from '../repository.js';
import {requireInstagram,instagramConfig,sealToken,instagramAddress} from './config.js';
import {instagramApi} from './api.js';

const hash=value=>createHash('sha256').update(value).digest('hex');
const currentAdmin=scope=>getBusinessAdapter(scope.app).instagramAdminActive?.(scope.actor,scope.organization_id);
export const instagramConfiguration=async scope=>{
  const config=instagramConfig();
  const channel=(await db.query("SELECT c.*,a.account_id,a.username,a.token_expires_at,a.last_error FROM comm_channels c LEFT JOIN comm_instagram_accounts a ON a.channel_id=c.id WHERE c.app=$1 AND c.organization_id=$2 AND c.provider='instagram'",[scope.app,scope.organizationId])).rows[0];
  const base=config.redirect?new URL(config.redirect).origin:null;
  const history=channel?(await db.query('SELECT 1 FROM comm_conversations WHERE channel_id=$1 LIMIT 1',[channel.id])).rowCount>0:false;
  return {configured:config.ready,missing:config.missing,connected:Boolean(channel?.account_id&&channel.state==='open'&&new Date(channel.token_expires_at)>new Date()),hasHistory:history,state:!config.ready?'unconfigured':channel?.state||'disconnected',enabled:channel?.enabled||false,username:channel?.username||null,expiresAt:channel?.token_expires_at||null,lastError:channel?.last_error||null,callbackUrl:config.redirect||null,webhookUrl:base?`${base}/webhook/instagram`:null};
};
export const startInstagramConnection=async scope=>{
  const config=requireInstagram(),channel=await ensureChannel({...scope,provider:'instagram'}),state=randomBytes(32).toString('base64url');
  await db.query('INSERT INTO comm_instagram_accounts(channel_id) VALUES($1) ON CONFLICT DO NOTHING',[channel.id]);
  const epoch=(await db.query('UPDATE comm_instagram_accounts SET connection_epoch=connection_epoch+1 WHERE channel_id=$1 RETURNING connection_epoch',[channel.id])).rows[0].connection_epoch;
  await db.query('INSERT INTO comm_instagram_oauth(state_hash,channel_id,actor,connection_epoch,expires_at) VALUES($1,$2,$3,$4,now()+interval \'10 minutes\')',[hash(state),channel.id,scope.actor,epoch]);
  const url=new URL('https://www.instagram.com/oauth/authorize');
  // Métricas só no Triforce (Posicionamento › Instagram); o FitFlow segue pedindo apenas mensagens.
  const scopes=['instagram_business_basic','instagram_business_manage_messages',...(scope.app==='triforce'?['instagram_business_manage_insights']:[])].join(',');
  for(const [key,value] of Object.entries({enable_fb_login:'0',force_authentication:'1',client_id:config.clientId,redirect_uri:config.redirect,response_type:'code',scope:scopes,state}))url.searchParams.set(key,value);
  await audit(channel,scope.actor,'instagram_connect_started');
  return {url:url.href,expiresIn:600};
};
export const completeInstagramConnection=async(query,api=instagramApi)=>{
  const config=requireInstagram();
  if(typeof query.state!=='string'||! /^[A-Za-z0-9_-]{43}$/.test(query.state))throw new Error('Conexão expirada. Inicie novamente pelo FitFlow.');
  const state=(await db.query('UPDATE comm_instagram_oauth SET used_at=now() WHERE state_hash=$1 AND used_at IS NULL AND expires_at>now() RETURNING *',[hash(query.state)])).rows[0];
  if(!state)throw new Error('Conexão expirada ou já utilizada.');
  if(query.error||typeof query.code!=='string'||query.code.length>4096)throw new Error('Conexão não autorizada. Inicie novamente pelo FitFlow.');
  const channel=(await db.query("SELECT * FROM comm_channels WHERE id=$1 AND provider='instagram'",[state.channel_id])).rows[0];
  if(!channel||!await currentAdmin({...state,app:channel.app,organization_id:channel.organization_id}))throw new Error('Administrador sem acesso ao CT.');
  const token=await api.exchange(query.code),profile=await api.profile(token.access_token);
  const account=String(profile.user_id||profile.id||'');instagramAddress(account,account);
  if(!profile.username)throw new Error('Perfil profissional indisponível.');
  const subscribed=await api.subscribe(token.access_token,account);
  if(subscribed.success!==true)throw new Error('Não foi possível assinar as mensagens do Instagram.');
  const client=await db.connect();
  try{
    await client.query('BEGIN');
    const previous=(await client.query('SELECT * FROM comm_instagram_accounts WHERE channel_id=$1 FOR UPDATE',[channel.id])).rows[0];
    if(previous.connection_epoch!==state.connection_epoch||!await currentAdmin({...state,app:channel.app,organization_id:channel.organization_id}))throw new Error('Conexão cancelada ou substituída.');
    if((await client.query("SELECT 1 FROM comm_messages WHERE channel_id=$1 AND status='sending' LIMIT 1",[channel.id])).rowCount)throw new Error('Aguarde o envio atual terminar antes de trocar a conta.');
    await client.query('UPDATE comm_instagram_accounts SET account_id=$2,username=$3,token_cipher=$4,token_expires_at=now()+make_interval(secs=>$5),token_refreshed_at=now(),connected_at=now(),last_error=NULL,updated_at=now() WHERE channel_id=$1',[channel.id,account,profile.username,sealToken(token.access_token,config.key),Number(token.expires_in)]);
    await client.query("UPDATE comm_messages SET status='cancelled',processed_at=now() WHERE channel_id=$1 AND status='queued'",[channel.id]);
    await client.query("UPDATE comm_channels SET state='open',enabled=CASE WHEN $2 THEN enabled ELSE false END,billing_enabled=false,ai_enabled=false,updated_at=now() WHERE id=$1",[channel.id,previous.account_id===account]);
    await client.query('COMMIT');
  }catch(error){await client.query('ROLLBACK');if(error.code==='23505')throw new Error('Esta conta Instagram já está vinculada a outro CT.');throw error;}
  finally{client.release();}
  await audit(channel,state.actor,'instagram_connected',{accountId:account});
  return {success:true};
};
export const disconnectInstagram=async(scope)=>{
  const channel=await ensureChannel({...scope,provider:'instagram'});
  const client=await db.connect();
  try{
    await client.query('BEGIN');
    await client.query('UPDATE comm_instagram_accounts SET connection_epoch=connection_epoch+1,account_id=NULL,username=NULL,token_cipher=NULL,token_expires_at=NULL,last_error=NULL,updated_at=now() WHERE channel_id=$1',[channel.id]);
    await client.query("UPDATE comm_channels SET enabled=false,state='disconnected',updated_at=now() WHERE id=$1",[channel.id]);
    await client.query("UPDATE comm_messages SET status='cancelled',processed_at=now() WHERE channel_id=$1 AND status='queued'",[channel.id]);
    await client.query('UPDATE comm_instagram_oauth SET used_at=now() WHERE channel_id=$1 AND used_at IS NULL',[channel.id]);await client.query('COMMIT');
  }catch(error){await client.query('ROLLBACK');throw error;}finally{client.release();}
  await audit(channel,scope.actor,'instagram_disconnected');return {success:true};
};
