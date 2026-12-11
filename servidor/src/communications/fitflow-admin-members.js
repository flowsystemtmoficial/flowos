import {communicationsPool as db} from './database.js';
import {registeredAdmin,adminMenu} from './fitflow-admin-whatsapp.js';
import {normalizedText} from './fitflow-public.js';
import {queueMessage} from './repository.js';
import {advanceAdminMember} from './fitflow-admin-member-draft.js';
import {confirmAdminMember} from './fitflow-admin-member-confirm.js';
import {parseMemberForm,advanceMemberForm} from './fitflow-admin-member-form.js';
import {handleMemberPhoto} from './fitflow-admin-member-photo.js';

export async function handleAdminMembers(channel,chat,message,lockClient,services) {
  if(message.kind!=='text')return handleMemberPhoto(channel,chat,message);
  const text=normalizedText(message.body),state=chat.business_state;
  if(/^(?:(?:confirmar|conferir) pagamento|nao pagou) [0-9a-f-]{36}(?: [0-9a-f-]{36})?$/.test(text))return false;
  const active=state?.kind==='admin_member';
  const create=/^(?:(?:eu )?(?:quero|preciso|gostaria de) )?(?:cadastrar|cadastre|cadastra)(?: (?:um |uma )?alun[oa])?[.!\s]*$/.test(text);
  const form=parseMemberForm(message.body);
  const explicit=create || /^(inativar(?: aluno)?)$/.test(text);
  const menuOption=state?.kind!=='admin_public' && /^[45]$/.test(text);
  const confirm=/^adminmember:(create|inactivate):([0-9a-f-]{36})$/.exec(text);
  if(!active && !explicit && !menuOption && !confirm && !form)return false;
  const admin=await registeredAdmin(channel,chat.remote_jid);
  const reply=(body,interactive,source='admin')=>queueMessage(channel,chat,body,{source,key:`reply:${message.id}`,interactive});
  const save=next=>db.query('UPDATE comm_conversations SET business_state=$2 WHERE id=$1 AND channel_id=$3',[chat.id,next,channel.id]);
  if(!admin || active && state.actorId!==admin.id) {
    if(active)await save({});
    if(explicit || active || confirm || form){await reply('Essa operação exige o número exclusivo do administrador cadastrado neste CT.',undefined,'rules');return true;}
    return false;
  }
  if(active && /^(cancelar|menu|menu admin|menu aluno)$/.test(text)) {
    if(state.operationId)await db.query("UPDATE comm_admin_member_operations SET status='cancelled',updated_at=now() WHERE id=$1 AND channel_id=$2 AND conversation_id=$3 AND actor_id=$4 AND status='draft'",[state.operationId,channel.id,chat.id,admin.id]);
    await save({kind:'admin'});
    if(text==='menu aluno')return false;
    await reply(`Operação interrompida.\n\n${adminMenu}`);return true;
  }
  if(confirm)return confirmAdminMember(channel,chat,message,admin,confirm,lockClient,services);
  if(form || active && state.batch && !explicit) {
    const draft=active && state.action==='create'?state:{kind:'admin_member',action:'create',actorId:admin.id,requestId:message.id};
    await advanceMemberForm(channel,chat,message,draft,save,reply,lockClient,services);return true;
  }
  if(explicit || menuOption && !active) {
    const action=create || text==='4'?'create':'inactivate';
    await save({kind:'admin_member',action,step:action==='create'?'name':'search',actorId:admin.id,requestId:message.id});
    await reply(action==='create'?'Vamos cadastrar um aluno. Qual é o nome completo?\nEscreva CANCELAR para interromper.':'Qual aluno deseja inativar? Envie o nome ou telefone com DDD.\nAs faturas serão preservadas. Escreva CANCELAR para interromper.');return true;
  }
  if(active){await advanceAdminMember(channel,chat,message,state,save,reply);return true;}
  return false;
}
