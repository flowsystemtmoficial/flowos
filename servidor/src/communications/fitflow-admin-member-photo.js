import jwt from 'jsonwebtoken';
import {communicationsPool as db} from './database.js';
import {registeredAdmin} from './fitflow-admin-whatsapp.js';
import {evolution} from './evolution.js';
import {saveMedia,loadMedia} from './media.js';
import {queueMessage,audit} from './repository.js';
import {fitflowInternalMutation} from './fitflow-internal-api.js';

export async function uploadMemberPhoto(channel,admin,id) {
  const media=await loadMedia(channel,id);
  if(!media || !['image/jpeg','image/png'].includes(media.mime))throw new Error('Foto indisponível.');
  const token=jwt.sign({email:admin.email},process.env.JWT_SECRET,{expiresIn:'60s'});
  const response=await fetch(`http://127.0.0.1:${Number(process.env.HTTP_PORT||4000)}/api/convex_upload`,{method:'POST',headers:{'Content-Type':media.mime,Authorization:`Bearer ${token}`,'X-App-Flavor':'fitflow'},body:media.bytes,signal:AbortSignal.timeout(20000)});
  const result=await response.json();if(!response.ok || !result.storageId)throw new Error('Não foi possível salvar a foto.');
  return result.storageId;
}
export async function handleMemberPhoto(channel,chat,message,provider=evolution) {
  const state=chat.business_state,target=state?.photoTarget;
  const drafting=state?.kind==='admin_member' && state.action==='create';
  if(!drafting && !target)return false;
  const admin=await registeredAdmin(channel,chat.remote_jid);if(!admin || drafting && state.actorId!==admin.id)return false;
  const reply=body=>queueMessage(channel,chat,body,{source:'admin',key:`reply:${message.id}`});
  if(target && Number(target.until)<Date.now()){await reply('O prazo para vincular essa foto terminou. Abra o cadastro no app para adicionar a foto correta.');return true;}
  if(target && !(await db.query("SELECT 1 FROM comm_admin_member_operations WHERE id=$1 AND channel_id=$2 AND actor_id=$3 AND member_id=$4 AND status='completed'",[target.operationId,channel.id,admin.id,target.memberId])).rowCount)return false;
  try {
    const metadata=message.media_reference?.message?.imageMessage;
    if(!metadata || Number(metadata.fileLength)>5*1024*1024)throw new Error('Envie a foto como JPG/PNG de até 5 MB.');
    const media=await provider.media(channel.instance,message.media_reference);
    const id=await saveMedia(channel,media.base64,media.mimetype||metadata.mimetype,'foto-aluno');
    await db.query('UPDATE comm_messages SET media_id=$2 WHERE id=$1 AND channel_id=$3',[message.id,id,channel.id]);
    if(drafting) {
      await db.query('UPDATE comm_conversations SET business_state=$2 WHERE id=$1 AND channel_id=$3',[chat.id,{...state,data:{...state.data,photoMediaId:id}},channel.id]);
      await reply('Recebi a foto e vou incluí-la no cadastro. Continue com o dado solicitado anteriormente.');return true;
    }
    const storageId=await uploadMemberPhoto(channel,admin,id);
    const response=await fitflowInternalMutation(admin,'members:updateStudentAvatarByStudentId',{studentId:target.memberId,imageStorageId:storageId});
    if(!response.ok || !response.result.value?.success)throw new Error('Não pude confirmar a foto. Confira o cadastro no app antes de repetir.');
    await db.query('UPDATE comm_conversations SET business_state=$2 WHERE id=$1 AND channel_id=$3',[chat.id,{kind:'admin'},channel.id]);
    await audit(channel,admin.email,'admin_whatsapp_member_photo',{memberId:target.memberId,messageId:message.id});
    await reply('Foto adicionada ao cadastro do aluno. ✅');
  }catch(error){await reply(error.message);}
  return true;
}
