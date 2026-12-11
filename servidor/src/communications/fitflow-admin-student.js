import { fitflowPool } from '../db_fitflow.js';
import { normalizedMemberName } from './fitflow-member-name.js';
import { monthlyReference } from './fitflow-billing-copy.js';

const phoneKey=value=>{
  let digits=String(value||'').replace(/\D/g,'');
  if ([10,11].includes(digits.length)) digits=`55${digits}`;
  return /^55\d{11}$/.test(digits) && digits[4]==='9' ? digits.slice(0,4)+digits.slice(5) : digits;
};
const safeName=value=>String(value).replace(/[\r\n*_`]/g,' ').slice(0,100);
const money=value=>(Number(value)/100).toLocaleString('pt-BR',{style:'currency',currency:'BRL'});

export const adminStudentReport=async(channel,input)=>{
  const search=String(input).trim().replace(/^(consultar|consulta|pendências(?: de)?|pendencias(?: de)?)\s+/i,'');
  const phone=/^[+\d\s().-]+$/.test(search);
  if (search.length>150 || (phone ? search.replace(/\D/g,'').length<10 : normalizedMemberName(search).length<3)) return {text:'Envie o nome do aluno ou o telefone completo com DDD para consultar as mensalidades.'};
  const {rows}=await fitflowPool.query('SELECT id,name,phone,whatsapp FROM members WHERE organization_id=$1',[channel.organization_id]);
  const name=normalizedMemberName(search);
  let matches=rows.filter(member=>phone ? [member.phone,member.whatsapp].some(value=>value && phoneKey(value)===phoneKey(search)) : normalizedMemberName(member.name)===name);
  if (!phone && !matches.length) matches=rows.filter(member=>normalizedMemberName(member.name).includes(name));
  if (!matches.length) return {text:'Não encontrei aluno com esse nome ou telefone neste CT. Confira o cadastro e envie novamente.'};
  if (matches.length>1) return {text:`Encontrei mais de um aluno. Envie o nome completo ou um telefone exclusivo para identificar o cadastro:\n\n${matches.slice(0,10).map(member=>`• ${safeName(member.name)}`).join('\n')}${matches.length>10?'\nHá outros resultados; refine a busca.':''}`};
  const member=matches[0];
  const payments=(await fitflowPool.query(`SELECT p.*,
    (p.due_date AT TIME ZONE $3)::date < (now() AT TIME ZONE $3)::date AS overdue,
    count(*) OVER()::int AS invoice_count,sum(p.expected_amount) OVER() AS total
    FROM payments p WHERE p.organization_id=$1 AND p.member_id=$2 AND p.type='monthly'
    AND p.status IN ('pending','late') AND p.expected_amount>0 ORDER BY p.due_date,p.id LIMIT 20`,[channel.organization_id,member.id,channel.timezone])).rows;
  if (!payments.length) return {memberId:member.id,text:`✅ *${safeName(member.name)}*\nNenhuma mensalidade pendente ou atrasada encontrada no sistema.\n\nEnvie outro nome ou telefone para consultar.`};
  const lines=payments.map(payment=>`• ${monthlyReference(payment.reference_month)||'Mês de referência não cadastrado'} — *${money(payment.expected_amount)}*\n  Vencimento: ${payment.due_date?new Date(payment.due_date).toLocaleDateString('pt-BR',{timeZone:channel.timezone}):'não cadastrado'} · ${payment.overdue?'Atrasada':'Pendente'}`);
  return {memberId:member.id,text:`🧾 *Mensalidades — ${safeName(member.name)}*\n${payments[0].invoice_count} cobrança(s) · Total em aberto: *${money(payments[0].total)}*\n\n${lines.join('\n\n')}${payments[0].invoice_count>20?'\n\nMostrando as 20 primeiras cobranças; consulte a lista completa no FitFlow.':''}\n\nConsulta atualizada no sistema. Envie outro nome ou telefone, ou escreva *MENU*.`};
};
