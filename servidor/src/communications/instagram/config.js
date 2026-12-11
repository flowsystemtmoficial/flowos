import {createCipheriv,createDecipheriv,randomBytes,createHmac,timingSafeEqual} from 'node:crypto';

const required=['INSTAGRAM_CLIENT_ID','INSTAGRAM_CLIENT_SECRET','META_APP_SECRET','INSTAGRAM_WEBHOOK_VERIFY_TOKEN','INSTAGRAM_TOKEN_ENCRYPTION_KEY','INSTAGRAM_API_VERSION','INSTAGRAM_REDIRECT_URI'];
export const instagramConfig=(env=process.env)=>{
  const missing=required.filter(key=>!env[key]);
  let redirect;
  try{redirect=new URL(env.INSTAGRAM_REDIRECT_URI);if(redirect.protocol!=='https:'||redirect.username||redirect.password||redirect.search||redirect.hash)missing.push('INSTAGRAM_REDIRECT_URI válida');}catch{if(env.INSTAGRAM_REDIRECT_URI)missing.push('INSTAGRAM_REDIRECT_URI válida');}
  if(env.INSTAGRAM_API_VERSION&&!/^v\d{1,3}\.0$/.test(env.INSTAGRAM_API_VERSION))missing.push('INSTAGRAM_API_VERSION válida');
  if(env.INSTAGRAM_TOKEN_ENCRYPTION_KEY&&Buffer.from(env.INSTAGRAM_TOKEN_ENCRYPTION_KEY,'base64').length!==32)missing.push('INSTAGRAM_TOKEN_ENCRYPTION_KEY de 32 bytes');
  return {ready:missing.length===0,missing,clientId:env.INSTAGRAM_CLIENT_ID,clientSecret:env.INSTAGRAM_CLIENT_SECRET,webhookSecret:env.META_APP_SECRET,verifyToken:env.INSTAGRAM_WEBHOOK_VERIFY_TOKEN,key:env.INSTAGRAM_TOKEN_ENCRYPTION_KEY,version:env.INSTAGRAM_API_VERSION,redirect:redirect?.href};
};
export const requireInstagram=()=>{const config=instagramConfig();if(!config.ready)throw Object.assign(new Error('Configure o aplicativo Instagram no servidor antes de conectar.'),{statusCode:503});return config;};
export const sealToken=(token,key)=>{
  const iv=randomBytes(12),cipher=createCipheriv('aes-256-gcm',Buffer.from(key,'base64'),iv);
  const encrypted=Buffer.concat([cipher.update(token,'utf8'),cipher.final()]);
  return [iv,cipher.getAuthTag(),encrypted].map(value=>value.toString('base64url')).join('.');
};
export const openToken=(value,key)=>{
  const [iv,tag,bytes]=String(value).split('.').map(part=>Buffer.from(part,'base64url'));
  const decipher=createDecipheriv('aes-256-gcm',Buffer.from(key,'base64'),iv);decipher.setAuthTag(tag);
  return Buffer.concat([decipher.update(bytes),decipher.final()]).toString('utf8');
};
export const validSignature=(raw,signature,secret)=>{
  if(!secret||!Buffer.isBuffer(raw)||!/^sha256=[a-f0-9]{64}$/.test(signature||''))return false;
  const supplied=Buffer.from(signature.slice(7),'hex'),expected=createHmac('sha256',secret).update(raw).digest();
  return supplied.length===expected.length&&timingSafeEqual(supplied,expected);
};
export const instagramAddress=(account,user)=>{
  if(!/^\d{1,30}$/.test(String(account))||!/^\d{1,30}$/.test(String(user)))throw new Error('Identificador Instagram inválido.');
  return `instagram:${account}:${user}`;
};
export const instagramRecipient=(address,account)=>{
  const match=/^instagram:(\d{1,30}):(\d{1,30})$/.exec(address||'');
  if(!match||match[1]!==String(account))throw new Error('Esta conversa pertence a outra conta Instagram.');
  return match[2];
};
