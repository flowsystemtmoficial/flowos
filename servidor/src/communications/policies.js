import { timingSafeEqual } from 'node:crypto';

export const normalizePhone = value => {
  const digits = String(value || '').replace(/\D/g, '');
  return /^\d{10,15}$/.test(digits) ? digits : null;
};
export const validSecret = (actual, expected) => {
  if (!actual || !expected) return false;
  const a = Buffer.from(String(actual)), b = Buffer.from(String(expected));
  return a.length === b.length && timingSafeEqual(a, b);
};
export const classifyText = text => {
  const value = String(text).normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().trim();
  if (value === '4') return 'human';
  if (value === '3') return 'app';
  if (/^[12]$/.test(value) || /^(menu|opcoes)[.!\s]*$/.test(value)) return 'public';
  if (/^(parar|pare|sair|stop|cancelar mensagens|nao quero mensagens)[.!\s]*$/.test(value)
    || /nao (quero|desejo) (mais )?(receber )?(mensagens|cobrancas)|pare de (me )?(enviar|mandar)|remova meu (numero|contato)/.test(value)) return 'optout';
  if (/^(quem e voce|voce e (uma? )?(robo|humano|pessoa)( de verdade)?|qual (e )?(o )?seu nome)[?!.\s]*$/.test(value)) return 'public';
  if (/comprovante|ja paguei|desconto|negoci|contesta|reembolso|cancelar plano|atendente|humano|recepcao/.test(value)) return 'human';
  if (value === '5' || /pagamento|mensalidade|pix|boleto|divida|cobranca|fatura|estou em dia|to em dia|tenho.*(aberto|atrasad|penden)|devendo|minha situacao financeira/.test(value)) return 'billing';
  if (/\b(apk|app|aplicativo)\b|baixar.*(sistema|programa)/.test(value)) return 'app';
  if (value === '6' || /quero.*(treinar|comecar|matricul|experiment|agendar|inscrever)|aula (experimental|teste)|comecar a treinar|marcar.*(aula|treino)/.test(value)) return 'lead';
  const closing=value.replace(/[^\p{L}\p{N}\s.,!?;]/gu,'').trim();
  if (/^(?:(?:obrigad[oa](?: (?:por|pelo|pela) (?:avisar|ajuda|atencao|retorno|confirmacao))?|valeu|beleza|otimo|tudo (?:certo|bem)|deu certo|tchau|ok|certo|ta bom|entendi)[.!;,\s]*)+$/.test(closing)) return 'thanks';
  if (/trocar dia|horario|modalidade|endereco|localiza|onde fica|plano|preco|valor|quanto|custa|aula|turma|jiu|muay|boxe|aplicativo|app|\b(?:oi|ola)\b|bom dia|boa tarde|boa noite|quem e voce|voce e (robo|humano|pessoa)|seu nome/.test(value)) return 'public';
  return 'human';
};
export const normalizeEvent = payload => {
  const event = String(payload.event || '').toUpperCase().replace(/[.-]/g, '_');
  const data = payload.data || {};
  const key = data.key || {};
  const rawJid = key.remoteJid || '';
  const jid = rawJid.endsWith('@lid') ? (key.remoteJidAlt || rawJid) : rawJid;
  if (event !== 'MESSAGES_UPSERT' || !key.id || !/^\d{10,15}@s\.whatsapp\.net$/.test(jid)) return { event, data, ignored: true };
  if (data.type === 'append' || payload.type === 'append') return { event, data, ignored: true };
  const rawContent = data.message || {};
  let content=rawContent;
  for(let depth=0;depth<5;depth++) {
    const wrapped=content.documentWithCaptionMessage?.message || content.ephemeralMessage?.message || content.viewOnceMessage?.message || content.viewOnceMessageV2?.message;
    if(!wrapped)break;content=wrapped;
  }
  const kind = content.audioMessage ? 'audio' : (content.imageMessage || content.documentMessage) ? 'attachment' : 'text';
  const timestamp = Number(data.messageTimestamp);
  const historical = Number.isFinite(timestamp) && timestamp > 0 && timestamp < Date.now()/1000 - 900;
  let selected=content.listResponseMessage?.singleSelectReply?.selectedRowId || content.buttonsResponseMessage?.selectedButtonId || content.templateButtonReplyMessage?.selectedId;
  const params=content.interactiveResponseMessage?.nativeFlowResponseMessage?.paramsJson;
  if (!selected && typeof params==='string' && params.length<=4000) {
    try { selected=JSON.parse(params).id; } catch {}
  }
  const choice=typeof selected==='string' && /^fga:menu:[1-6]$/.test(selected) ? selected.slice(-1) : typeof selected==='string' && /^fga:(pick|page):[0-9a-f-]{36}:\d{1,3}$/.test(selected) ? selected : '';
  const body = choice || content.conversation || content.extendedTextMessage?.text || content.imageMessage?.caption || content.documentMessage?.caption || content.interactiveMessage?.body?.text || '';
  const mediaMessage=content.imageMessage || content.documentMessage;
  // Referência para baixar depois (foto do aluno no FitFlow, áudio do lead no ImobGrowth).
  const reference=(type,source)=>({key:{id:key.id,remoteJid:jid,fromMe:key.fromMe===true},message:{[type]:Object.fromEntries(['url','directPath','mediaKey','fileSha256','fileEncSha256','mimetype','fileLength','fileName'].filter(field=>source[field]!==undefined).map(field=>[field,source[field]]))}});
  const media=mediaMessage ? reference(content.imageMessage ? 'imageMessage' : 'documentMessage',mediaMessage)
    : content.audioMessage ? reference('audioMessage',content.audioMessage) : null;
  return { event, data, jid, historical, providerId: key.id, fromMe: key.fromMe === true, kind, media,body: String(body).slice(0,4000) };
};
export const localClock = (timezone, now = new Date()) => {
  const parts = Object.fromEntries(new Intl.DateTimeFormat('en-CA', {
    timeZone: timezone, year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', hourCycle: 'h23',
  }).formatToParts(now).map(part => [part.type, part.value]));
  return { day: `${parts.year}-${parts.month}-${parts.day}`, hour: Number(parts.hour) };
};
