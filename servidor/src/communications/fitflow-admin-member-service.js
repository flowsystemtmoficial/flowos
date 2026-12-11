import {fitflowPool as fit} from '../db_fitflow.js';
import {communicationsPool as db} from './database.js';
import {normalizedMemberName} from './fitflow-member-name.js';
import {cancelTrainingMembership} from './fitflow-membership-cancellation.js';
import {enqueueDepartureLabel} from './business-labels.js';
import {uploadMemberPhoto} from './fitflow-admin-member-photo.js';
import {fitflowInternalMutation} from './fitflow-internal-api.js';

export const phoneKey=value=>{
  let digits=String(value||'').replace(/\D/g,'');if(/^\d{10,11}$/.test(digits))digits=`55${digits}`;
  return /^55\d{11}$/.test(digits) && digits[4]==='9'?digits.slice(0,4)+digits.slice(5):digits;
};
export const memberMatches=async(channel,input)=>{
  const search=String(input).trim(),phone=/^[+\d\s().-]+$/.test(search);
  if(search.length>150 || (phone?search.replace(/\D/g,'').length<10:normalizedMemberName(search).length<3))return [];
  const rows=(await fit.query('SELECT id,name,status,phone,whatsapp,roles FROM members WHERE organization_id=$1',[channel.organization_id])).rows;
  const exact=rows.filter(m=>phone?[m.phone,m.whatsapp].some(p=>p && phoneKey(p)===phoneKey(search)):normalizedMemberName(m.name)===normalizedMemberName(search));
  return exact.length||phone?exact:rows.filter(m=>normalizedMemberName(m.name).includes(normalizedMemberName(search)));
};
export const duplicateMember=async(channel,draft)=>{
  const rows=(await fit.query('SELECT id,name,phone,whatsapp FROM members WHERE organization_id=$1',[channel.organization_id])).rows;
  return rows.find(m=>normalizedMemberName(m.name)===normalizedMemberName(draft.name) || [m.phone,m.whatsapp].some(p=>p && phoneKey(p)===phoneKey(draft.phone)));
};
export const activePlans=async channel=>(await fit.query('SELECT id,name,price_cents FROM fit_plans WHERE organization_id=$1 AND active=true AND duration_days>=28 ORDER BY name,id LIMIT 99',[channel.organization_id])).rows;

export async function createStudent(channel,admin,draft) {
  const users=(await fit.query('SELECT id,organization_id FROM users WHERE lower(email)=lower($1)',[admin.email])).rows;
  if(users.length!==1 || users[0].id!==admin.id || users[0].organization_id!==channel.organization_id)throw new Error('Cadastro administrativo ambíguo. Verifique seu acesso no app.');
  if(!process.env.JWT_SECRET)throw new Error('Autenticação interna não configurada.');
  const imageStorageId=draft.photoMediaId?await uploadMemberPhoto(channel,admin,draft.photoMediaId):undefined;
  const response=await fitflowInternalMutation(admin,'members:createStudent',{name:draft.name,email:draft.email||null,birthDate:draft.birthDate||null,instagram:draft.instagram||null,imageStorageId,phone:draft.phone,whatsapp:draft.phone,planId:draft.planId||null,dueDay:draft.dueDay||10,notes:draft.notes||null,roles:['student'],createAppAccess:false});
  const result=response.result;
  if(!response.ok || result.status!=='success' || !result.value?.success || !result.value.memberId)throw new Error('Não foi possível confirmar o resultado do cadastro. Confira no aplicativo antes de repetir.');
  const member=(await fit.query('SELECT id,name FROM members WHERE id=$1 AND organization_id=$2',[result.value.memberId,channel.organization_id])).rows[0];
  if(!member || normalizedMemberName(member.name)!==normalizedMemberName(draft.name))throw new Error('Resultado do cadastro precisa ser conferido no app.');
  return member;
}

export async function inactivateStudent(channel,admin,member,reason) {
  if((member.roles||[]).some(role=>/^(admin|fitflow_admin|owner|dono|instructor|instrutor|professor)$/i.test(role)))throw new Error('Cadastros de administradores e professores devem ser gerenciados pelo app.');
  await cancelTrainingMembership(channel,member,admin.email,reason);
  const phone=phoneKey(member.whatsapp||member.phone),match=/^55(\d{2})(\d{8})$/.exec(phone);
  const aliases=match?[`${phone}@s.whatsapp.net`,`55${match[1]}9${match[2]}@s.whatsapp.net`]:[];
  const chats=(await db.query('SELECT id FROM comm_conversations WHERE channel_id=$1 AND (remote_jid=ANY($2::text[]) OR app_identity->>\'memberId\'=$3)',[channel.id,aliases,member.id])).rows;
  for(const chat of chats) {
    await db.query('UPDATE comm_contacts SET billing_paused=true WHERE channel_id=$1 AND remote_jid=(SELECT remote_jid FROM comm_conversations WHERE id=$2)',[channel.id,chat.id]);
    await db.query('UPDATE comm_conversations SET departed=true,followup_due_at=NULL WHERE id=$1 AND channel_id=$2',[chat.id,channel.id]);
    await db.query("UPDATE comm_messages SET status='cancelled',processed_at=now() WHERE channel_id=$1 AND conversation_id=$2 AND source IN ('billing','promise_followup') AND status='queued'",[channel.id,chat.id]);
    await enqueueDepartureLabel(channel,chat.id);
  }
  return {id:member.id,name:member.name};
}
