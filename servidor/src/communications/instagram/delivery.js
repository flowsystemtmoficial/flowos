import {communicationsPool as db} from '../database.js';
import {openToken,requireInstagram,instagramRecipient} from './config.js';
import {instagramApi} from './api.js';
export const instagramChunks=text=>{
  const chunks=[];let current='';
  for(const character of String(text).replace(/\*/g,'')){
    if(Buffer.byteLength(current+character,'utf8')>900){chunks.push(current);current='';}
    current+=character;
  }
  if(current)chunks.push(current);return chunks;
};
export const instagramAccount=async channel=>{
  const account=(await db.query('SELECT * FROM comm_instagram_accounts WHERE channel_id=$1',[channel.id])).rows[0];
  if(!account?.account_id||!account.token_cipher||new Date(account.token_expires_at)<=new Date())return null;
  return account;
};
export const instagramWindow=async(channel,chat,now=new Date())=>{
  const last=(await db.query("SELECT max(created_at) AS at FROM comm_messages WHERE channel_id=$1 AND conversation_id=$2 AND direction='in' AND source='instagram'",[channel.id,chat.id])).rows[0]?.at;
  return Boolean(last&&now-new Date(last)>=0&&now-new Date(last)<86400000);
};
export const requireInstagramReply=async(channel,chat)=>{
  if(channel.provider!=='instagram'||channel.state!=='open')throw new Error('Conecte o Instagram antes de responder.');
  const account=await instagramAccount(channel);if(!account)throw new Error('Reconecte o Instagram: autorização expirada.');
  instagramRecipient(chat.remote_jid,account.account_id);
  if(!await instagramWindow(channel,chat))throw new Error('A janela de resposta do Instagram expirou. Aguarde uma nova DM do contato.');
  return account;
};
export const refreshInstagram=async(channel,api=instagramApi)=>{
  const account=(await db.query('SELECT * FROM comm_instagram_accounts WHERE channel_id=$1',[channel.id])).rows[0];
  if(!account?.token_cipher||!account.token_expires_at)return;
  const remaining=new Date(account.token_expires_at)-Date.now();
  if(remaining>7*86400000||Date.now()-new Date(account.updated_at)<6*3600000)return;
  await db.query('UPDATE comm_instagram_accounts SET updated_at=now() WHERE channel_id=$1',[channel.id]);
  try{
    if(remaining<=0)throw Object.assign(new Error('Autorização expirada.'),{providerCode:190});
    const config=requireInstagram(),renewed=await api.refresh(openToken(account.token_cipher,config.key));
    if(!renewed.access_token||!(Number(renewed.expires_in)>0))throw new Error('Renovação indisponível.');
    const {sealToken}=await import('./config.js');
    await db.query('UPDATE comm_instagram_accounts SET token_cipher=$2,token_expires_at=now()+make_interval(secs=>$3),token_refreshed_at=now(),last_error=NULL,updated_at=now() WHERE channel_id=$1 AND token_cipher=$4',[channel.id,sealToken(renewed.access_token,config.key),Number(renewed.expires_in),account.token_cipher]);
  }catch(error){
    await db.query('UPDATE comm_instagram_accounts SET last_error=$2 WHERE channel_id=$1',[channel.id,error.providerCode===190?'Reconecte sua conta Instagram.':'Renovação temporariamente indisponível.']);
    if(error.providerCode===190)await db.query("UPDATE comm_channels SET enabled=false,state='expired' WHERE id=$1",[channel.id]);
  }
};

export const syncInstagramProfile = async (channel, chat, userId, api = instagramApi) => {
  try {
    const account = await instagramAccount(channel);
    if (!account) return null;
    const config = requireInstagram();
    const token = openToken(account.token_cipher, config.key);
    const profile = await api.contact(token, userId);
    if (profile) {
      const name = profile.name || (profile.username ? `@${profile.username}` : null);
      const pic = (typeof profile.profile_pic === 'string' && profile.profile_pic.startsWith('http')) ? profile.profile_pic : null;
      if (name || pic) {
        await db.query('UPDATE comm_conversations SET contact_name=coalesce($2, contact_name), profile_picture_url=coalesce($3, profile_picture_url), updated_at=now() WHERE id=$1', [chat.id, name, pic]);
      }
      return { name, pic };
    }
  } catch (err) {
    console.warn('[Instagram sync profile error]:', err.message);
  }
  return null;
};
