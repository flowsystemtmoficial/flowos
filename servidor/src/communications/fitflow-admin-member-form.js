import {normalizedText} from './fitflow-public.js';
import {isValidEmail} from '../lib/email_validator.js';
import {activePlans,duplicateMember} from './fitflow-admin-member-service.js';
import {prepareMemberConfirmation} from './fitflow-admin-member-confirm.js';

const fields={nome:'name','nome completo':'name','data de nascimento':'birthDate',nascimento:'birthDate',email:'email','e-mail':'email',telefone:'phone',celular:'phone',whatsapp:'phone',instagram:'instagram',plano:'planName',observacao:'notes',observacoes:'notes'};
export function parseMemberForm(body,partial=false) {
  const data={};let recognized=0;
  for(const line of String(body).split(/\r?\n/)) {
    const match=/^\s*([^:]+):\s*(.*?)\s*$/.exec(line),key=match && fields[normalizedText(match[1])];
    if(key){data[key]=match[2];recognized++;}
    if(/^(?:data de pagamento|dia de pagamento|vencimento)/.test(normalizedText(line))) {data.dueDay=line.match(/\d{1,2}/)?.[0];recognized++;}
  }
  return recognized && (partial || recognized>=2 && data.name)?data:null;
}
const birthDate=value=>{
  const match=/^(\d{1,2})\/(\d{1,2})\/(\d{4})$/.exec(value||'');if(!match)return null;
  const [,d,m,y]=match,date=new Date(Date.UTC(Number(y),Number(m)-1,Number(d)));
  return date.getUTCFullYear()===Number(y) && date.getUTCMonth()===Number(m)-1 && date.getUTCDate()===Number(d) && date<=new Date() && Number(y)>=1900?`${y}-${m.padStart(2,'0')}-${d.padStart(2,'0')}`:null;
};
export async function advanceMemberForm(channel,chat,message,state,save,reply,lockClient,services) {
  const parsed=parseMemberForm(message.body,true),data={...state.data,...parsed};
  if(!parsed && state.step && state.step!=='plan')data[state.step]=message.body.trim();
  const next={...state,data,batch:true,automatic:true};
  const ask=async(step,body,interactive)=>{await save({...next,step});await reply(body,interactive);};
  if(!data.name || data.name.length>150 || !/^[\p{L} '\-]+ [\p{L} '\-]+$/u.test(data.name))return ask('name','Qual é o nome completo do aluno?');
  const phone=String(data.phone||'').replace(/\D/g,'').replace(/^55(?=\d{10,11}$)/,'');
  if(!/^\d{10,11}$/.test(phone))return ask('phone','Qual é o telefone do aluno com DDD?');
  if(data.birthDate && !birthDate(data.birthDate))return ask('birthDate','Confira a data de nascimento e envie no formato DD/MM/AAAA.');
  if(data.email && !isValidEmail(data.email))return ask('email','Confira o e-mail e envie um endereço válido.');
  if(await duplicateMember(channel,{name:data.name,phone})){await reply('Já existe um aluno com esse nome ou telefone no CT. Não criei outro cadastro. Escreva CANCELAR ou envie a ficha correta.');return;}
  const plans=await activePlans(channel),selection=normalizedText(parsed?.planName || (state.step==='plan'?message.body:data.planName)||'');
  const id=/^adminmember:plan:([0-9a-f-]{36})$/.exec(selection)?.[1],matches=plans.filter(p=>id?p.id===id:normalizedText(p.name)===selection),plan=matches.length===1?matches[0]:null;
  if(selection!=='sem plano' && !plan)return ask('plan','Recebi a ficha. Qual plano devemos usar? Escolha abaixo; o cadastro será concluído automaticamente depois dos dados que faltarem.',{choices:[...plans.map(p=>({label:p.name.slice(0,20),value:`adminmember:plan:${p.id}`})),{label:'Sem plano',value:'SEM PLANO'}],page:0});
  data.planName=plan?.name||'SEM PLANO';
  if(plan && (!/^\d{1,2}$/.test(String(data.dueDay||'')) || Number(data.dueDay)<1 || Number(data.dueDay)>28))return ask('dueDay','Qual dia de vencimento? Envie um número de 1 a 28.');
  const instagram=/^(to sem|sem|nao tenho|nenhum|nao)$/.test(normalizedText(data.instagram||''))?'':String(data.instagram||'').trim().slice(0,100);
  await prepareMemberConfirmation(channel,chat,message,next,{name:data.name,phone,email:data.email?.trim().toLowerCase()||null,birthDate:birthDate(data.birthDate),instagram,planId:plan?.id||null,planName:plan?.name,priceCents:plan?.price_cents||0,dueDay:Number(data.dueDay)||10,notes:String(data.notes||'').slice(0,500),photoMediaId:data.photoMediaId},lockClient,services);
}
