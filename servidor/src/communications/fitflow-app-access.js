import {fitflowPool} from '../db_fitflow.js';
import {communicationsPool as db} from './database.js';
import {identifiedMember,findMemberByName,rememberMemberName} from './fitflow-member-name.js';
import {normalizedText} from './fitflow-public.js';
import {queueMessage} from './repository.js';
import {registeredAdmin} from './fitflow-admin-whatsapp.js';
import {notifyOrgAdmins} from '../fitflow_notifications.js';

export async function handleAppAccess(channel,chat,message) {
  if (message.kind!=='text') return false;
  const text=normalizedText(message.body);
  const identifying=chat.business_state?.kind==='app_access_name';
  const request=/acesso|login|senha|usuario|nao (tenho|criei).*conta|criar.*conta|entrar.*(app|aplicativo)/.test(text);
  if ((!request && !identifying) || /^(menu|parar|pare|stop)$/.test(text)) return false;
  if (await registeredAdmin(channel,chat.remote_jid) && chat.business_state?.kind!=='admin_public') return false;
  const recent=await db.query("SELECT count(*)::int AS n FROM comm_messages WHERE conversation_id=$1 AND direction='out' AND created_at>now()-interval '1 minute'",[chat.id]);
  if (recent.rows[0].n>=6) return true;
  let member=await identifiedMember(channel,chat);
  if (identifying) member=(await findMemberByName(channel,message.body)).member;
  if (!member) {
    await db.query('UPDATE comm_conversations SET business_state=$2 WHERE id=$1',[chat.id,{kind:'app_access_name'}]);
    await queueMessage(channel,chat,identifying ? 'Não encontrei um cadastro único. Envie seu *nome completo*, como está no cadastro do CT, ou escreva MENU.' : 'Claro! 😊 Se você já está cadastrado no CT, vamos conferir seu acesso para evitar criar outra conta. Qual é seu *nome completo*, como está no cadastro?',{key:`reply:${message.id}`});
    return true;
  }
  await rememberMemberName(chat,member);
  const accounts=(await fitflowPool.query(`SELECT to_jsonb(u)->>'username' AS username FROM users u JOIN members m ON lower(u.email)=lower(m.email) AND u.organization_id=m.organization_id
    WHERE m.id=$1 AND m.organization_id=$2 AND (SELECT count(*) FROM members other WHERE other.organization_id=m.organization_id AND lower(other.email)=lower(m.email))=1`,[member.id,channel.organization_id])).rows;
  const username=accounts.length===1 ? accounts[0].username : null;
  let body;
  if (username) body=`${member.name}, seu acesso já está cadastrado. 😊\n\n*Usuário:* ${String(username).replace(/[\r\n*_`]/g,' ').slice(0,100)}\nNo aplicativo do CT, escolha *Entrar* e use esse usuário com sua senha. Se ainda não definiu ou esqueceu a senha, toque em *Esqueci minha senha* e siga a recuperação pelo e-mail cadastrado.\n\nNão precisa criar outra conta. A senha não é enviada pelo WhatsApp. Se não tiver acesso ao e-mail, peça ao administrador do CT para ajustar o cadastro.\n\nConseguiu acessar? Responda *SIM* ou *NÃO*.`;
  else {
    await notifyOrgAdmins({organizationId:channel.organization_id,type:'admin_app_access',title:'Aluno precisa de acesso ao aplicativo',message:`${member.name} está cadastrado, mas não foi encontrado um usuário exclusivo para seu acesso. Conferir/criar o acesso no cadastro do aluno, evitando conta duplicada.`,referenceId:message.id});
    body=`${member.name}, encontrei seu cadastro no CT, mas não consegui localizar um usuário exclusivo de acesso. Registrei essa pendência para o administrador conferir seu cadastro e liberar o acesso pelo sistema. Não crie outra conta por enquanto. 😊\n\nEscreva MENU para outras opções.`;
  }
  await db.query('UPDATE comm_conversations SET business_state=$2 WHERE id=$1',[chat.id,username?{kind:'app_check'}:{}]);
  await queueMessage(channel,chat,body,{key:`reply:${message.id}`});
  return true;
}
