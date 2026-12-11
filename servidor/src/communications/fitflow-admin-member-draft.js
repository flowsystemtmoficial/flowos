import {normalizedMemberName} from './fitflow-member-name.js';
import {normalizedText} from './fitflow-public.js';
import {activePlans,duplicateMember,memberMatches} from './fitflow-admin-member-service.js';
import {prepareMemberConfirmation} from './fitflow-admin-member-confirm.js';
import {fitflowPool} from '../db_fitflow.js';

export async function advanceAdminMember(channel,chat,message,state,save,reply) {
  const text=normalizedText(message.body);
  if(state.action==='inactivate') {
    if(state.step==='search') {
      const matches=await memberMatches(channel,message.body);
      if(!matches.length){await reply('Não encontrei aluno neste CT. Envie o nome completo ou telefone com DDD.');return;}
      if(matches.length>10){await reply('Encontrei muitos cadastros. Envie um nome mais completo ou telefone exclusivo.');return;}
      await save({...state,step:'select',memberIds:matches.map(m=>m.id)});
      await reply(`Qual cadastro deseja inativar?\n${matches.map((m,i)=>`${i+1}. ${m.name} · ${m.status==='inactive'?'inativo':'ativo'}`).join('\n')}`,{choices:matches.map((m,i)=>({label:`${i+1}. ${m.name}`.slice(0,20),value:`adminmember:select:${m.id}`})),page:0});return;
    }
    if(state.step==='select') {
      const id=/^adminmember:select:([0-9a-f-]{36})$/.exec(text)?.[1] || state.memberIds?.[Number(text)-1];
      if(!state.memberIds?.includes(id)){await reply('Escolha um dos cadastros apresentados ou escreva CANCELAR.');return;}
      const member=(await fitflowPool.query('SELECT id,name FROM members WHERE id=$1 AND organization_id=$2',[id,channel.organization_id])).rows[0];
      if(!member){await reply('Cadastro indisponível. Escreva CANCELAR e faça uma nova busca.');return;}
      await save({...state,step:'reason',memberId:id,name:member.name});
      await reply(`Qual o motivo para inativar ${member.name}? Escreva a observação ou toque em Pular.`,{choices:[{label:'Pular',value:'PULAR'},{label:'Cancelar',value:'CANCELAR'}],page:0});return;
    }
    if(state.step==='reason') {
      if(message.body.length>500){await reply('A observação deve ter até 500 caracteres.');return;}
      await prepareMemberConfirmation(channel,chat,message,state,{memberId:state.memberId,name:state.name,reason:text==='pular'?'Inativação solicitada pelo administrador':message.body.trim()});return;
    }
  } else {
    if(state.step==='name') {
      const name=message.body.trim();
      if(name.length>150 || normalizedMemberName(name).split(' ').length<2 || !/^[\p{L} '\-]+$/u.test(name)){await reply('Envie o nome completo do aluno, com nome e sobrenome.');return;}
      await save({...state,step:'phone',name});await reply('Qual é o telefone do aluno com DDD?');return;
    }
    if(state.step==='phone') {
      let phone=message.body.replace(/\D/g,'');if(/^55\d{10,11}$/.test(phone))phone=phone.slice(2);
      if(!/^\d{10,11}$/.test(phone)){await reply('Envie um telefone válido com DDD, por exemplo 88999999999.');return;}
      if(await duplicateMember(channel,{name:state.name,phone})){await reply('Já existe cadastro com esse nome ou telefone. Confira no app para evitar duplicidade, ou escreva CANCELAR.');return;}
      const plans=await activePlans(channel);
      await save({...state,step:'plan',phone,plans});
      await reply(`Escolha um plano mensal cadastrado no CT, ou Sem plano:\n${plans.map((p,i)=>`${i+1}. ${p.name} · ${(Number(p.price_cents)/100).toLocaleString('pt-BR',{style:'currency',currency:'BRL'})}`).join('\n')}`,{choices:[...plans.map((p,i)=>({label:`${i+1}. ${p.name}`.slice(0,20),value:`adminmember:plan:${p.id}`})),{label:'Sem plano',value:'SEM PLANO'}],page:0});return;
    }
    if(state.step==='plan') {
      const id=/^adminmember:plan:([0-9a-f-]{36})$/.exec(text)?.[1] || state.plans?.[Number(text)-1]?.id;
      const plan=state.plans?.find(p=>p.id===id);
      if(text!=='sem plano' && !plan){await reply('Escolha um plano apresentado ou escreva SEM PLANO.');return;}
      const next={...state,step:plan?'due':'notes',planId:plan?.id||null,planName:plan?.name||null,priceCents:plan?.price_cents||0};delete next.plans;
      await save(next);
      await reply(plan?'Qual dia de vencimento da mensalidade? Envie um número de 1 a 28.':'Quer registrar alguma observação? Escreva o texto ou toque em Pular.',plan?undefined:{choices:[{label:'Pular',value:'PULAR'},{label:'Cancelar',value:'CANCELAR'}],page:0});return;
    }
    if(state.step==='due') {
      const dueDay=Number(text);if(!/^\d{1,2}$/.test(text) || dueDay<1 || dueDay>28){await reply('O vencimento deve ser um dia de 1 a 28.');return;}
      await save({...state,step:'notes',dueDay});await reply('Quer registrar alguma observação? Escreva o texto ou toque em Pular.',{choices:[{label:'Pular',value:'PULAR'},{label:'Cancelar',value:'CANCELAR'}],page:0});return;
    }
    if(state.step==='notes') {
      if(message.body.length>500){await reply('A observação deve ter até 500 caracteres.');return;}
      await prepareMemberConfirmation(channel,chat,message,state,{name:state.name,phone:state.phone,planId:state.planId,planName:state.planName,priceCents:state.priceCents,dueDay:state.dueDay,notes:text==='pular'?'':message.body.trim(),photoMediaId:state.data?.photoMediaId});return;
    }
  }
  await reply('Confira os dados e use o botão de confirmação, ou escreva CANCELAR.');
}
