import {randomUUID} from 'node:crypto';
import {fitflowPool as fit} from '../db_fitflow.js';
import {communicationsPool as db} from './database.js';
import {normalizePhone} from './policies.js';
import {whatsappAddressKey,whatsappAddresses} from './whatsapp-addresses.js';
import {audit} from './repository.js';
const adminPhone=value=>{const phone=normalizePhone(value);return phone && /^\d{10,11}$/.test(phone)?`55${phone}`:phone;};

async function account(scope) {
  const user=(await fit.query('SELECT id,phone FROM users WHERE lower(email)=lower($1) AND organization_id=$2',[scope.actor,scope.organizationId])).rows[0];
  if(!user)throw new Error('Conta não encontrada neste CT.');
  return user;
}
export async function listAdminNumbers(scope,channel) {
  const user=await account(scope);
  return {primary:adminPhone(user.phone)||null,numbers:(await db.query('SELECT id,phone,label FROM comm_admin_whatsapp_numbers WHERE channel_id=$1 AND user_id=$2 ORDER BY created_at,id',[channel.id,user.id])).rows};
}
export async function addAdminNumber(scope,channel,args) {
  const user=await account(scope),phone=adminPhone(args.phone);
  if(!phone)throw new Error('Informe um telefone válido com DDD.');
  const jid=`${phone}@s.whatsapp.net`,key=whatsappAddressKey(jid);
  if(user.phone && whatsappAddressKey(`${adminPhone(user.phone)}@s.whatsapp.net`)===key)throw new Error('Esse já é seu número principal.');
  const phones=whatsappAddresses(jid).map(value=>value.split('@')[0]);
  const owners=(await fit.query(`SELECT id FROM users WHERE CASE WHEN length(regexp_replace(coalesce(phone,''),'[^0-9]','','g')) IN (10,11)
    THEN '55'||regexp_replace(phone,'[^0-9]','','g') ELSE regexp_replace(phone,'[^0-9]','','g') END=ANY($1::text[])`,[phones])).rows;
  if(owners.some(owner=>owner.id!==user.id))throw new Error('Esse número já pertence a outra conta.');
  const label=String(args.label||'').trim().slice(0,60),client=await db.connect();
  try {
    await client.query('BEGIN');await client.query('SELECT pg_advisory_xact_lock(hashtextextended($1,0))',[`admin-numbers:${user.id}`]);
    if((await client.query('SELECT count(*)::int AS n FROM comm_admin_whatsapp_numbers WHERE channel_id=$1 AND user_id=$2',[channel.id,user.id])).rows[0].n>=10)throw new Error('Você pode cadastrar até 10 números adicionais.');
    await client.query('INSERT INTO comm_admin_whatsapp_numbers(id,channel_id,user_id,phone,phone_key,label) VALUES($1,$2,$3,$4,$5,$6)',[randomUUID(),channel.id,user.id,phone,key,label]);
    await client.query('COMMIT');
  } catch(error){await client.query('ROLLBACK');if(error.code==='23505')throw new Error('Esse número já está cadastrado como administrador.');throw error;}
  finally{client.release();}
  await audit(channel,scope.actor,'admin_whatsapp_number_added',{phone,label,userId:user.id});
  return listAdminNumbers(scope,channel);
}
export async function removeAdminNumber(scope,channel,args) {
  const user=await account(scope);
  if(!/^[0-9a-f-]{36}$/i.test(args.id||''))throw new Error('Número inválido.');
  const deleted=await db.query('DELETE FROM comm_admin_whatsapp_numbers WHERE id=$1 AND channel_id=$2 AND user_id=$3 RETURNING phone',[args.id,channel.id,user.id]);
  if(!deleted.rowCount)throw new Error('Número não encontrado na sua conta.');
  await audit(channel,scope.actor,'admin_whatsapp_number_removed',{phone:deleted.rows[0].phone,userId:user.id});
  return listAdminNumbers(scope,channel);
}
