import { fitflowPool } from '../db_fitflow.js';
import { communicationsPool as db } from './database.js';
import { normalizedText } from './fitflow-public.js';
import { audit } from './repository.js';
import { adminStudentReport } from './fitflow-admin-student.js';
import {whatsappAddresses,whatsappAddressKey} from './whatsapp-addresses.js';

const adminRoles=/^(admin|fitflow_admin|owner|dono)$/i;
export const registeredAdmin = async (channel,jid) => {
  if (!jid.endsWith('@s.whatsapp.net')) return null;
  const phones=whatsappAddresses(jid).map(value=>value.split('@')[0]);
  const {rows:primary}=await fitflowPool.query(`SELECT id,email,role,organization_id FROM users WHERE
    CASE WHEN length(regexp_replace(coalesce(phone,''),'[^0-9]','','g')) IN (10,11)
    THEN '55'||regexp_replace(phone,'[^0-9]','','g') ELSE regexp_replace(phone,'[^0-9]','','g') END=ANY($1::text[])`,[phones]);
  const extras=(await db.query('SELECT user_id,channel_id FROM comm_admin_whatsapp_numbers WHERE phone_key=$1',[whatsappAddressKey(jid)])).rows;
  if(extras.some(row=>row.channel_id!==channel.id))return null;
  const users=extras.length?(await fitflowPool.query('SELECT id,email,role,organization_id FROM users WHERE id=ANY($1::uuid[])',[extras.map(row=>row.user_id)])).rows:[];
  const matches=[...new Map([...primary,...users].map(user=>[user.id,user])).values()];
  return matches.length===1 && adminRoles.test(matches[0].role) && matches[0].organization_id===channel.organization_id ? matches[0] : null;
};
export const adminWhatsappRecipients=async channel=>{
  const primary=(await fitflowPool.query("SELECT phone FROM users WHERE organization_id=$1 AND lower(role::text) IN ('admin','fitflow_admin','owner','dono')",[channel.organization_id])).rows;
  const extras=(await db.query('SELECT phone FROM comm_admin_whatsapp_numbers WHERE channel_id=$1',[channel.id])).rows;
  const recipients=new Map();
  for(const row of [...primary,...extras]) {
    let phone=String(row.phone||'').replace(/\D/g,'');if(/^\d{10,11}$/.test(phone))phone=`55${phone}`;
    if(!/^\d{10,15}$/.test(phone))continue;
    const jid=`${phone}@s.whatsapp.net`;
    if(await registeredAdmin(channel,jid))recipients.set(whatsappAddressKey(jid),jid);
  }
  return [...recipients.values()];
};
export const adminAuthorized = async (channel,chat) => Boolean(await registeredAdmin(channel,chat.remote_jid));
export const adminMenu='Sou a Lia, assistente virtual do CT. 😊\n*Menu do administrador*\n\n*1* — Resumo da inadimplência\n*2* — Alunos com mensalidades vencidas\n*3* — Maiores atrasos\n*4* — Cadastrar aluno\n*5* — Inativar aluno\n\n🔎 Para consultar um aluno, envie o *nome* ou *telefone com DDD*.\n*MENU ALUNO* — Consultar opções públicas';
export const overdueReport = async (channel,option) => {
  const {rows}=await fitflowPool.query(`SELECT m.id,m.name,count(*)::int AS invoices,sum(p.expected_amount)::bigint AS amount,min(p.due_date) AS oldest
    FROM payments p JOIN members m ON m.id=p.member_id AND m.organization_id=p.organization_id
    WHERE p.organization_id=$1 AND p.type='monthly' AND p.status IN ('pending','late') AND p.expected_amount>0
    AND m.status='active' AND COALESCE(m.payment_status,'')<>'cancelled_month'
    AND COALESCE(m.partnership_approval_status,'')<>'approved'
    AND NOT EXISTS (
      SELECT 1 FROM payments pc
      WHERE pc.member_id=m.id AND pc.type='monthly' AND pc.status='cancelled' AND pc.due_date>=p.due_date
    )
    AND (p.due_date AT TIME ZONE 'UTC')::date < (now() AT TIME ZONE $2)::date
    GROUP BY m.id,m.name ORDER BY oldest,m.id`,[channel.organization_id,channel.timezone]);
  const money=value=>(Number(value)/100).toLocaleString('pt-BR',{style:'currency',currency:'BRL'});
  const total=rows.reduce((sum,row)=>sum+Number(row.amount),0);
  const heading=`*Mensalidades vencidas do CT*\n${rows.length} aluno(s) · ${rows.reduce((sum,row)=>sum+row.invoices,0)} cobrança(s)\nTotal em aberto: *${money(total)}*`;
  if (option==='1' || !rows.length) return `${heading}\n\n${!rows.length ? 'Nenhuma mensalidade vencida encontrada.\n' : ''}Consulta atualizada no sistema. Escreva *MENU* para ver as opções do admin.`;
  const selected=(option==='2' ? [...rows].sort((a,b)=>a.name.localeCompare(b.name,'pt-BR')) : rows).slice(0,10);
  const items=selected.map(row=>`• *${String(row.name).replace(/[\r\n*_`]/g,' ').slice(0,80)}* — ${money(row.amount)} · ${row.invoices} cobrança(s) · vencimento mais antigo: ${new Date(row.oldest).toLocaleDateString('pt-BR',{timeZone:channel.timezone})}`);
  return `${heading}\n\n${items.join('\n')}\n\n${rows.length>10 ? 'Mostrando 10 alunos. A lista completa está no financeiro do FitFlow.\n' : ''}Pagamento recebido pode precisar de conferência da equipe. Escreva *MENU* para voltar.`;
};
export const adminReply = async (channel,chat,message) => {
  const text=normalizedText(message.body);
  const admin=await registeredAdmin(channel,chat.remote_jid);
  const command=/^(admin(?:\s+\d{6})?|menu admin|inadimplentes?|inadimplencia|maiores atrasos|sair admin)$/.test(text);
  const active=chat.business_state?.kind==='admin';
  if (!admin) return command || active ? {text:'O acesso administrativo exige o telefone exclusivo cadastrado no perfil do administrador deste CT. Entre no FitFlow para conferir seu cadastro.'} : null;
  if (text==='menu aluno' || text==='sair admin') return {publicMenu:true};
  if (chat.business_state?.kind==='admin_public' && !command) return null;
  const option=/^(1|resumo|inadimplencia)$/.test(text) ? '1' : /^(2|inadimplentes?)$/.test(text) ? '2' : /^(3|maiores atrasos)$/.test(text) ? '3' : null;
  if (!option && !command && !/^(menu|oi|ola|bom dia|boa tarde|boa noite|opcoes|obrigad[oa])$/.test(text)) {
    const report=await adminStudentReport(channel,message.body);
    await audit(channel,admin.email,'admin_whatsapp_student_report',{memberId:report.memberId||null});
    return {text:report.text,source:'admin',active:true};
  }
  await audit(channel,admin.email,option ? 'admin_whatsapp_report' : 'admin_whatsapp_menu',{option});
  return {text:option ? await overdueReport(channel,option) : adminMenu,source:'admin',active:true};
};
