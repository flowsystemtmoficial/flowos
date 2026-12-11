import { fitflowPool } from '../db_fitflow.js';
import { communicationsPool as db } from './database.js';

export const normalizedMemberName = value => String(value || '').normalize('NFD').replace(/[\u0300-\u036f]/g,'').replace(/\s+/g,' ').trim().toLowerCase();
export const findMemberByName = async (channel,name,includeInactive=false) => {
  const normalized=normalizedMemberName(name);
  if (normalized.length>150 || normalized.split(' ').length<2 || !/^[a-z '\-]+$/.test(normalized)) return {member:null,reason:'invalid'};
  const {rows}=await fitflowPool.query("SELECT id,name FROM members WHERE organization_id=$1 AND (status='active' OR $2::boolean)",[channel.organization_id,includeInactive]);
  const matches=rows.filter(row=>normalizedMemberName(row.name)===normalized);
  return {member:matches.length===1 ? matches[0] : null,reason:matches.length>1 ? 'ambiguous' : 'missing'};
};
export const identifiedMember = async (channel,chat,includeInactive=false) => {
  const identity=chat.app_identity;
  if (identity?.method!=='full_name' || !identity.memberId) return null;
  const {member}=await findMemberByName(channel,identity.name,includeInactive);
  return member?.id===identity.memberId ? member : null;
};
export const rememberMemberName = async (chat,member) => {
  const identity={method:'full_name',memberId:member.id,name:member.name};
  await db.query('UPDATE comm_conversations SET app_identity=$2 WHERE id=$1',[chat.id,identity]);
  chat.app_identity=identity;
};
