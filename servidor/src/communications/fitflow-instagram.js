import {fitflowPool} from '../db_fitflow.js';
import {normalizedText,financialPortalUrl} from './fitflow-public.js';
import {scheduleRequest} from './fitflow-schedule.js';
export const fitflowInstagramAdminActive=async(actor,organizationId)=>{
  const rows=(await fitflowPool.query('SELECT organization_id,role FROM users WHERE lower(email)=lower($1)',[actor])).rows;
  return rows.length===1&&rows[0].organization_id===organizationId&&/^(admin|fitflow_admin|owner|dono)$/i.test(rows[0].role);
};

const portal=async channel=>{
  const org=(await fitflowPool.query('SELECT slug FROM organizations WHERE id=$1',[channel.organization_id])).rows[0];
  const url=financialPortalUrl(org?.slug);
  return `Você pode consultar suas mensalidades e pagar pela sua conta no FitFlow.${url?`\n${url}`:''}\nEntre com seu acesso de aluno. Não envie sua senha por DM. Para ajuda com pagamento ou acesso, escreva ATENDENTE.`;
};
export const fitflowInstagramReply=async(channel,chat,message,adapter)=>{
  const text=normalizedText(message.body),state=chat.business_state||{};
  if(message.kind!=='text'||/^(4|atendente|humano|mestre)$/.test(text)||/comprovante|ja paguei|desconto|negoci|reembolso/.test(text))return {text:'Recebi seu pedido. Vou deixar esta conversa para o administrador do CT conferir e responder por aqui.',human:true};
  if(/^(5|mensalidade|mensalidades)$/.test(text)||/fatura|pagamento|pagar|pix|meu acesso|senha/.test(text))return {text:await portal(channel),state:{}};
  if(/^(menu|oi|ola|bom dia|boa tarde|boa noite|inicio)[.!\s]*$/.test(text)){
    const org=(await fitflowPool.query('SELECT name FROM organizations WHERE id=$1',[channel.organization_id])).rows[0];
    return {text:`Olá! Sou a assistente virtual do ${org?.name||'CT'}. 😊\nComo posso ajudar?\n1 · Modalidades e horários\n2 · Planos e valores\n3 · Aplicativo do CT\n4 · Falar com o administrador\n5 · Minhas mensalidades\n6 · Quero começar a treinar`,state:{},menu:true};
  }
  if(text==='2'||/planos?|precos?|valores?|quanto|custa/.test(text))return {text:await adapter.publicReply(channel,'2'),state:{}};
  if(text==='3'||/\b(app|aplicativo|apk)\b/.test(text))return {text:await adapter.appReply(channel),state:{}};
  if(text==='6'||/comecar|experimental|quero treinar/.test(text)||state.kind==='lead'){
    const result=await adapter.leadReply(channel,state.kind==='lead'?state:{},message.body);
    return {text:result.text,state:{...result.state,kind:'lead'},summary:result.summary,status:result.handoff?'new_interest':result.resolved?'resolved':'open'};
  }
  if(scheduleRequest(message.body)||state.kind==='schedule'){
    const result=await adapter.scheduleReply(channel,state.kind==='schedule'?state:{},message.body);
    return {text:result.text,state:{...result.state,kind:'schedule'}};
  }
  if(/obrigad|valeu|perfeito/.test(text))return {text:'Por nada! 😊 Quando precisar, escreva MENU.',state:{}};
  return {text:'Posso ajudar com horários, planos e informações do CT. Escreva HORÁRIOS, PLANOS ou APP. Para outro assunto, escreva ATENDENTE.'};
};
