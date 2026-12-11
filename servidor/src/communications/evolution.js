import { choicePage } from './choices.js';

export const plainText=value=>String(value||'').replace(/\*/g,'').replace(/^\s*\n/,'');

export class EvolutionProvider {
  async request(path, body, method = 'POST') {
    if (!process.env.EVOLUTION_API_URL || !process.env.EVOLUTION_API_KEY) throw new Error('Evolution não configurada.');
    const response = await fetch(new URL(path, process.env.EVOLUTION_API_URL), {
      method, headers: { apikey: process.env.EVOLUTION_API_KEY, 'Content-Type': 'application/json' },
      ...(body ? { body: JSON.stringify(body) } : {}), signal: AbortSignal.timeout(20000),
    });
    if (!response.ok) throw Object.assign(new Error(`Evolution HTTP ${response.status}`), { httpStatus: response.status });
    return response.json();
  }
  async connect(instance) {
    if (!process.env.EVOLUTION_WEBHOOK_URL || !process.env.EVOLUTION_WEBHOOK_SECRET) throw new Error('Webhook Evolution não configurado.');
    try {
      await this.request('/instance/create', { instanceName: instance, integration: 'WHATSAPP-BAILEYS', qrcode: true });
    } catch (err) {
      if (err.httpStatus !== 403 && err.httpStatus !== 409) throw err;
      await this.request(`/instance/connectionState/${encodeURIComponent(instance)}`, null, 'GET');
    }
    await this.configureWebhook(instance);
    await this.request(`/settings/set/${encodeURIComponent(instance)}`, {
      rejectCall:false,groupsIgnore:true,alwaysOnline:false,readMessages:false,readStatus:false,syncFullHistory:false,
    });
    return this.request(`/instance/connect/${encodeURIComponent(instance)}`, null, 'GET');
  }
  configureWebhook(instance) {
    return this.request(`/webhook/set/${encodeURIComponent(instance)}`, {
      webhook: { enabled: true, url: process.env.EVOLUTION_WEBHOOK_URL, byEvents: false,
        base64: false, headers: { 'x-evolution-secret': process.env.EVOLUTION_WEBHOOK_SECRET },
        events: ['MESSAGES_UPSERT', 'MESSAGES_UPDATE', 'CONNECTION_UPDATE'] },
    });
  }
  connectionState(instance) { return this.request(`/instance/connectionState/${encodeURIComponent(instance)}`,null,'GET'); }
  contacts(instance) { return this.request(`/chat/findContacts/${encodeURIComponent(instance)}`,{}); }
  messages(instance,jid) { return this.request(`/chat/findMessages/${encodeURIComponent(instance)}`,{where:{key:{remoteJid:jid}},page:1,offset:100}); }
  async logout(instance) {
    try { return await this.request(`/instance/logout/${encodeURIComponent(instance)}`,null,'DELETE'); }
    catch (err) {
      if (err.httpStatus!==500) throw err;
      const result=await this.connectionState(instance);
      const state=result.instance?.state || result.state;
      if (!['close','closed','disconnected'].includes(state)) throw err;
      return {state};
    }
  }
  webhookState(instance) { return this.request(`/webhook/find/${encodeURIComponent(instance)}`,null,'GET'); }
  labels(instance) { return this.request(`/label/findLabels/${encodeURIComponent(instance)}`,null,'GET'); }
  setChatLabel(instance,jid,labelId,add) {
    return this.request(`/label/handleLabel/${encodeURIComponent(instance)}`,{number:jid.split('@')[0],labelId:String(labelId),action:add?'add':'remove'});
  }
  markRead(instance,jid,id) {
    return this.request(`/chat/markMessageAsRead/${encodeURIComponent(instance)}`,{readMessages:[{remoteJid:jid,id,fromMe:false}]});
  }
  async profilePictureUrl(instance,jid) {
    try {
      const number = String(jid).replace(/\D/g, '');
      const res = await this.request(`/chat/fetchProfilePictureUrl/${encodeURIComponent(instance)}`, { number });
      return (typeof res?.profilePictureUrl === 'string' && res.profilePictureUrl.startsWith('http')) ? res.profilePictureUrl : null;
    } catch {
      return null;
    }
  }
  media(instance,message) { return this.request(`/chat/getBase64FromMediaMessage/${encodeURIComponent(instance)}`,{message,convertToMp4:false}); }
  async validateRecipient(instance,jid) {
    const result=await this.request(`/chat/whatsappNumbers/${encodeURIComponent(instance)}`,{numbers:[jid.split('@')[0]]});
    if (!Array.isArray(result) || typeof result[0]?.exists!=='boolean') throw new Error('Resposta inválida ao verificar WhatsApp.');
    return result[0].exists;
  }
  sendMedia(instance,jid,media,caption,delay=5000) {
    return this.request(`/message/sendMedia/${encodeURIComponent(instance)}`,{number:jid.split('@')[0],mediatype:media.mime==='application/pdf' ? 'document' : 'image',mimetype:media.mime,fileName:media.filename,caption:plainText(caption),delay,presence:'composing',media:media.bytes.toString('base64')});
  }
  send(instance, jid, text, source, message) {
    const delay=message?.adminImmediate?0:5000;
    const pix=source==='payment' && text.startsWith('*Pix copia e cola*\n') ? text.split('\n')[1] : null;
    if (pix?.startsWith('000201') && process.env.EVOLUTION_INTERACTIVE_MENU_ENABLED!=='false') return this.request(`/message/sendButtons/${encodeURIComponent(instance)}`,{
      number:jid.split('@')[0],title:'Pix copia e cola',description:plainText(text),footer:'Confira o beneficiário no aplicativo do banco.',
      buttons:[{type:'copy',displayText:'Copiar Pix',copyCode:pix}],delay,presence:'composing',
    });
    const buttons=choicePage(message?.interactive,message?.id);
    if (process.env.EVOLUTION_INTERACTIVE_MENU_ENABLED!=='false' && ['rules','admin','admin_notice','billing','promise_followup'].includes(source) && buttons) {
      return this.request(`/message/sendButtons/${encodeURIComponent(instance)}`,{
        number:jid.split('@')[0],title:'',description:plainText(text.replace(/^\*\d+\*\s*[·—]\s*.+\n?/gm,'').replace('Responda com o número da opção ou escreva MENU.','Escolha uma opção abaixo ou escreva MENU.')),
        footer:'Toque em uma opção ou escreva sua resposta.',buttons,delay,presence:'composing',
      });
    }
    if ((process.env.EVOLUTION_INTERACTIVE_MENU_ENABLED==='true' || text.endsWith('\nTeste de botões')) && source==='rules' && text.includes('assistente virtual') && text.includes('*6* ·')) {
      const options=[...text.matchAll(/^\*(\d)\* · (.+)$/gm)];
      if (options.length===6) return this.request(`/message/sendButtons/${encodeURIComponent(instance)}`,{
        number:jid.split('@')[0],title:'Como posso ajudar?',
        description:plainText(text.split('\n\n')[0]),footer:'Aplicativo: APP. Outras opções: MENU. Parar: PARAR.',
        buttons:[{type:'reply',displayText:'Horários',id:'fga:menu:1'},{type:'reply',displayText:'Planos',id:'fga:menu:2'},{type:'reply',displayText:'Mensalidades',id:'fga:menu:5'}],
        delay,presence:'composing',
      });
    }
    return this.request(`/message/sendText/${encodeURIComponent(instance)}`, { number: jid.split('@')[0], text:plainText(text), delay,presence:'composing' });
  }
}
export const evolution = new EvolutionProvider();
