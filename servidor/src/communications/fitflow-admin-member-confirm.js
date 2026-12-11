import {randomUUID} from 'node:crypto';
import {communicationsPool as db} from './database.js';
import {fitflowPool as fit} from '../db_fitflow.js';
import {audit,queueMessage} from './repository.js';
import {activePlans,duplicateMember,createStudent,inactivateStudent} from './fitflow-admin-member-service.js';
import {registeredAdmin} from './fitflow-admin-whatsapp.js';

export async function prepareMemberConfirmation(channel,chat,message,state,payload,lockClient,services) {
  const op=(await db.query(`INSERT INTO comm_admin_member_operations(id,channel_id,conversation_id,actor_id,action,request_key,payload)
    VALUES($1,$2,$3,$4,$5,$6,$7) ON CONFLICT(channel_id,request_key) DO UPDATE SET updated_at=comm_admin_member_operations.updated_at RETURNING *`,[randomUUID(),channel.id,chat.id,state.actorId,state.action,state.requestId,payload])).rows[0];
  await db.query('UPDATE comm_conversations SET business_state=$2 WHERE id=$1 AND channel_id=$3',[chat.id,{...state,step:'confirm',operationId:op.id},channel.id]);
  if(state.automatic) {
    const admin=await registeredAdmin(channel,chat.remote_jid);
    if(!admin)return;
    return confirmAdminMember(channel,{...chat,business_state:{...state,operationId:op.id}},message,admin,['',state.action,op.id],lockClient,services);
  }
  const body=state.action==='create'
    ? `Confira o cadastro:\n\nAluno: ${payload.name}\nTelefone: +55${payload.phone}\nPlano: ${payload.planName||'Sem plano'}${payload.planId?` · ${(Number(payload.priceCents)/100).toLocaleString('pt-BR',{style:'currency',currency:'BRL'})}\nVencimento: dia ${payload.dueDay}`:' · sem gerar mensalidade'}\nObservação: ${payload.notes||'Nenhuma'}\n\nO cadastro seguirá as regras e limites do FitFlow. O acesso ao aplicativo pode ser configurado depois no app; nenhuma senha será enviada pelo WhatsApp.`
    : `Confirma inativar ${payload.name}?\n\nMotivo: ${payload.reason}\nO cadastro ficará inativo, com situação Cancelou. Lembretes serão pausados. As faturas, valores e pagamentos serão preservados. Nenhuma mensagem será enviada ao aluno.`;
  await queueMessage(channel,chat,body,{source:'admin',key:`reply:${message.id}`,interactive:{choices:[{label:state.action==='create'?'Confirmar cadastro':'Confirmar inativação',value:`adminmember:${state.action}:${op.id}`},{label:'Cancelar',value:'CANCELAR'}],page:0}});
}

export async function confirmAdminMember(channel,chat,message,admin,match,lockClient,services={create:createStudent,inactivate:inactivateStudent}) {
  const reply=body=>queueMessage(channel,chat,body,{source:'admin',key:`reply:${message.id}`});
  const op=(await db.query('SELECT * FROM comm_admin_member_operations WHERE id=$1 AND channel_id=$2 AND conversation_id=$3 AND actor_id=$4 AND action=$5',[match[2],channel.id,chat.id,admin.id,match[1]])).rows[0];
  if(!op){await reply('Confirmação não encontrada neste atendimento. Escreva MENU para começar.');return true;}
  if(op.status!=='draft'){await reply(op.status==='completed'?'Essa operação já foi concluída. Não fiz outra alteração.':'Essa operação não pode ser repetida. Confira o resultado no aplicativo antes de iniciar outra.');return true;}
  if(chat.business_state?.operationId!==op.id){await reply('Essa confirmação não está mais ativa. Escreva MENU para iniciar novamente.');return true;}
  const lock=`admin-member:${channel.organization_id}`;
  await lockClient.query('SELECT pg_advisory_lock(hashtextextended($1,0))',[lock]);
  try {
    if((await registeredAdmin(channel,chat.remote_jid))?.id!==admin.id){await reply('Seu acesso administrativo mudou. Confira seu perfil no aplicativo.');return true;}
    let member;
    if(op.action==='create') {
      const duplicate=await duplicateMember(channel,op.payload);
      if(duplicate){await reply('Já existe cadastro com esse nome ou telefone no CT. Confira no aplicativo; não criei outro aluno.');return true;}
      if(op.payload.planId && !(await activePlans(channel)).some(p=>p.id===op.payload.planId && Number(p.price_cents)===Number(op.payload.priceCents))){await reply('O plano ou valor mudou desde a seleção. Cancele e comece novamente para conferir os dados atuais.');return true;}
    } else {
      member=(await fit.query('SELECT id,name,status,phone,whatsapp,roles FROM members WHERE id=$1 AND organization_id=$2',[op.payload.memberId,channel.organization_id])).rows[0];
      if(!member || member.name!==op.payload.name){await reply('O cadastro mudou. Confira o aluno novamente antes de inativar.');return true;}
      if((member.roles||[]).some(role=>/^(admin|fitflow_admin|owner|dono|instructor|instrutor|professor)$/i.test(role))){await reply('Administradores e professores devem ser gerenciados pelo app. Nenhum cadastro foi alterado.');return true;}
    }
    const claimed=await db.query("UPDATE comm_admin_member_operations SET status='processing',updated_at=now() WHERE id=$1 AND status='draft' RETURNING id",[op.id]);
    if(!claimed.rowCount){await reply('Essa operação já está em processamento. Não vou repeti-la.');return true;}
    try {
      const result=op.action==='create'?await services.create(channel,admin,op.payload):await services.inactivate(channel,admin,member,op.payload.reason);
      await db.query("UPDATE comm_admin_member_operations SET status='completed',member_id=$2,updated_at=now() WHERE id=$1",[op.id,result.id]);
      await db.query("UPDATE comm_conversations SET business_state=$2 WHERE id=$1 AND channel_id=$3",[chat.id,{kind:'admin',...(op.action==='create'?{photoTarget:{memberId:result.id,operationId:op.id,until:Date.now()+600000}}:{})},channel.id]);
      await audit(channel,admin.email,`admin_whatsapp_member_${op.action}`,{operationId:op.id,memberId:result.id});
      await reply(op.action==='create'?`${result.name} foi cadastrado no FitFlow. ✅\nNenhuma mensagem ou senha foi enviada ao aluno. Se quiser, envie uma foto JPG/PNG de até 5 MB nos próximos 10 minutos. Escreva MENU para continuar.`:`${result.name} foi inativado, com situação Cancelou. ✅\nFaturas e histórico preservados; lembretes pausados. Nenhuma mensagem foi enviada ao aluno. Escreva MENU para continuar.`);
    } catch(error) {
      await db.query("UPDATE comm_admin_member_operations SET status='uncertain',updated_at=now() WHERE id=$1",[op.id]);
      await audit(channel,admin.email,'admin_whatsapp_member_uncertain',{operationId:op.id,action:op.action});
      await reply('Não pude confirmar o resultado da operação. Confira o cadastro no aplicativo antes de repetir. Não vou tentar novamente automaticamente.');
    }
  } finally {await lockClient.query('SELECT pg_advisory_unlock(hashtextextended($1,0))',[lock]);}
  return true;
}
