import { autonomousReply } from './fitflow-autonomous.js';
import {handleAdminMembers} from './fitflow-admin-members.js';
import {sameWhatsappAddress} from './whatsapp-addresses.js';
import {handleConversationContext,clarifyConversation} from './fitflow-conversation-context.js';
import {handlePaymentPromise,runPaymentPromises,paymentPromiseSendAllowed} from './fitflow-payment-promises.js';
import { handlePaymentReview,paymentReviewSendAllowed } from './fitflow-payment-review.js';
import { handleAppAccess } from './fitflow-app-access.js';
import { billingReminderCopy } from './fitflow-billing-copy.js';
import { handleDeparture } from './fitflow-departure.js';
import { fitflowPool } from '../db_fitflow.js';
import {dailyReport,notifyDailyReport} from './fitflow-daily-report.js';
import {fitflowInstagramReply,fitflowInstagramAdminActive} from './fitflow-instagram.js';
import { normalizePhone } from './policies.js';
import { formatClass, formatPlan, publishedApk, publicMenu, financialPortalUrl, requestedPeriod, matchesPeriod } from './fitflow-public.js';
import { leadTransition, leadSummary } from './fitflow-lead.js';
import { scheduleTransition, scheduleCatalog } from './fitflow-schedule.js';
import { adminReply, adminAuthorized } from './fitflow-admin-whatsapp.js';
import { handlePaymentMessage,paymentSendAllowed } from './fitflow-whatsapp-payments.js';
const fitflowPhone = value => {
  const digits=String(value || '').replace(/\D/g,'');
  return normalizePhone(/^\d{10,11}$/.test(digits) ? `55${digits}` : digits);
};

export const fitflowAdapter = {
  instagramReply:(channel,chat,message)=>fitflowInstagramReply(channel,chat,message,fitflowAdapter),
  instagramAdminActive:fitflowInstagramAdminActive,
  autonomous:true,supportReply:autonomousReply,
  handleAdminMembers,
  handleConversationContext,clarifyConversation,
  handleDeparture,
  handlePaymentPromise,runPaymentPromises,paymentPromiseSendAllowed,
  handlePaymentReview,
  paymentReviewSendAllowed,
  handleAppAccess,
  async billingReminder(channel,payment) {
    const {rows}=await fitflowPool.query('SELECT name FROM organizations WHERE id=$1',[channel.organization_id]);
    return billingReminderCopy(rows[0]?.name || 'CT',payment);
  },
  adminReply,adminAuthorized,
  handlePaymentMessage,paymentSendAllowed,
  introduction:'Oi! Sou a Lia, assistente virtual do CT. 😊',
  async scheduleReply(channel,state,question) {
    const {rows}=await fitflowPool.query('SELECT modalities FROM organizations WHERE id=$1',[channel.organization_id]);
    const result=scheduleTransition(state,question,rows[0]?.modalities || []);
    if (result.catalog) {
      const classes=await fitflowPool.query('SELECT name,time,start_time,end_time,days FROM categories WHERE organization_id=$1 AND active=true ORDER BY name LIMIT 100',[channel.organization_id]);
      result.text=scheduleCatalog(result.state,classes.rows);
    }
    return result;
  },
  async leadReply(channel, state, question) {
    const {rows}=await fitflowPool.query('SELECT modalities FROM organizations WHERE id=$1',[channel.organization_id]);
    const result=leadTransition(state,question,rows[0]?.modalities || [],{autonomous:true});
    if (result.catalog) result.text=`${await this.publicReply(channel,`${result.state.modality} ${result.state.period}`,result.state.audience,true)}\n\n${result.text}`;
    return {...result,summary:leadSummary(result.state)};
  },
  async members(channel, search = '') {
    const { rows } = await fitflowPool.query(`SELECT id,name,whatsapp,phone FROM members
      WHERE organization_id=$1 AND status='active' AND (name ILIKE $2 OR phone ILIKE $2 OR whatsapp ILIKE $2)
      ORDER BY name LIMIT 50`,[channel.organization_id,`%${String(search).slice(0,80)}%`]);
    return rows.map(member => ({ id:member.id,name:member.name,phone:fitflowPhone(member.whatsapp || member.phone) }));
  },
  async aiPublicContext(channel) {
    const [organization,classes,plans]=await Promise.all([
      fitflowPool.query('SELECT name,address,modalities FROM organizations WHERE id=$1',[channel.organization_id]),
      fitflowPool.query('SELECT name,schedule,time,start_time,end_time,days FROM categories WHERE organization_id=$1 AND active=true ORDER BY name LIMIT 100',[channel.organization_id]),
      fitflowPool.query('SELECT name,price_cents,duration_days FROM fit_plans WHERE organization_id=$1 AND active=true ORDER BY name LIMIT 10',[channel.organization_id]),
    ]);
    const ct=organization.rows[0];if(!ct)return '';
    return [`CT: ${ct.name}`,`Endereço: ${ct.address||'não cadastrado'}`,`Modalidades: ${(ct.modalities||[]).join(', ')||'não cadastradas'}`,'Horários:',...classes.rows.map(formatClass),'Planos:',...plans.rows.map(formatPlan),'Para baixar o app, a pessoa pode escrever APP.'].join('\n');
  },
  async publicReply(channel, question = '', audience = '', guided = false) {
    const { rows } = await fitflowPool.query('SELECT name,address,modalities,slug FROM organizations WHERE id=$1',[channel.organization_id]);
    const ct = rows[0];
    if (!ct) throw new Error('CT não encontrado.');
    const text = String(question).normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase().trim();
    audience = audience || (/infantil|crianca|juvenil/.test(text) ? 'criança/juvenil' : /adulto/.test(text) ? 'adulto' : '');
    const pricing = /plano|preco|valor|quanto|custa/.test(text) || text === '2';
    const timetable = /horario|aula|turma|modalidade|jiu|muay|boxe/.test(text) || text === '1';
    if (/endereco|localiza|onde fica/.test(text)) return `📍 *${ct.name}*\n${ct.address || 'O endereço ainda não foi cadastrado no sistema.'}\n\nPara outras opções, escreva *menu*.`;
    if (!pricing && !timetable) return publicMenu(ct.name);
    const [classes,plans] = await Promise.all([
      fitflowPool.query('SELECT name,schedule,time,start_time,end_time,days FROM categories WHERE organization_id=$1 AND active=true ORDER BY name LIMIT 100',[channel.organization_id]),
      fitflowPool.query('SELECT name,price_cents,duration_days FROM fit_plans WHERE organization_id=$1 AND active=true ORDER BY name LIMIT 10',[channel.organization_id]),
    ]);
    const lines = [];
    if (timetable) {
      const modality = /jiu/.test(text) ? /jiu/i : /muay/.test(text) ? /muay/i : /boxe/.test(text) ? /boxe/i : null;
      const day=['domingo','segunda','terca','quarta','quinta','sexta','sabado'].findIndex(value=>text.includes(value));
      const selected = classes.rows.filter(row => (!modality || modality.test(row.name)) && matchesPeriod(row,requestedPeriod(question)) && (day<0 || Array.isArray(row.days) && row.days.map(Number).includes(day))
        && (!audience || (audience === 'adulto' ? !/infantil|juvenil/i.test(row.name) || /adulto|misto/i.test(row.name) : /infantil|juvenil/i.test(row.name))));
      const confirmed = selected.filter(row => (row.days?.length || row.schedule) && (row.start_time || row.time));
      lines.push(`🥊 *Modalidades e horários — ${ct.name}*`, ct.modalities?.length ? ct.modalities.join(' · ') : '', '', ...confirmed.map(row => `• ${formatClass(row)}`));
      if (!confirmed.length) lines.push(guided ? 'Não encontrei horário cadastrado compatível com essas preferências. Tente outra modalidade ou outro dia.' : 'Não encontrei horários cadastrados para essa modalidade. Tente outra modalidade ou outro dia.');
      else if (confirmed.length < selected.length) lines.push('\nOutras turmas ainda estão com horários incompletos no cadastro.');
      if (!guided) lines.push('\nQuer ver uma modalidade específica? Escreva *Jiu-Jitsu*, *Muay Thai* ou *Boxe*.');
    }
    if (pricing) lines.push(`💰 *Planos e valores — ${ct.name}*`, '', ...(plans.rows.length ? plans.rows.map(formatPlan) : ['Não há planos ativos cadastrados para consultar agora.']));
    if (!guided) lines.push('\nEscreva *menu* para voltar às opções e continuar comigo.');
    return lines.filter(line => line !== null && line !== undefined).join('\n');
  },
  async appReply(channel) {
    const { rows } = await fitflowPool.query('SELECT name,slug FROM organizations WHERE id=$1',[channel.organization_id]);
    if (!rows[0]) throw new Error('CT não encontrado.');
    const apk = await publishedApk(rows[0].slug);
    return `${apk ? `Aqui está o aplicativo Android do *${rows[0].name}* 😊\n${apk}\nNo iPhone, use o acesso web do FitFlow.` : 'O APK deste CT ainda não está publicado. Você pode usar o acesso web do FitFlow.'}\n\nJá tem cadastro no CT e ainda não sabe como entrar? Toque em *Preciso de acesso* que eu te ajudo, sem criar outra conta.\n\nConseguiu abrir o aplicativo? Responda *SIM* ou *NÃO*.`;
  },
  async billingReply(channel) {
    const { rows } = await fitflowPool.query('SELECT name,slug FROM organizations WHERE id=$1',[channel.organization_id]);
    if (!rows[0]) throw new Error('CT não encontrado.');
    const url = financialPortalUrl(rows[0].slug);
    return `🧾 *Minhas mensalidades — ${rows[0].name}*\n\nConsulte suas mensalidades pagas, em aberto e vencidas na sua conta do FitFlow.${url ? `\n\n${url}` : ''}\n\nEntre com seu acesso de aluno. Se aparecer o painel inicial, vá em *Perfil → Meus Planos → Faturas*. Lá você encontra valores, vencimentos e as opções de pagamento disponíveis.\n\nPara proteger seus dados, a consulta financeira exige entrar na sua conta. Não envie sua senha por aqui.\nPara consultar pelo atendente, escreva *5* e informe seu nome completo.`;
  },
  async billingCandidates(channel, day) {
    const { rows } = await fitflowPool.query(`SELECT DISTINCT ON (p.member_id) p.id,p.member_id,p.expected_amount,p.due_date,
      (p.due_date AT TIME ZONE 'UTC')::date - $2::date AS days_until,m.whatsapp,m.phone
      FROM payments p JOIN members m ON m.id=p.member_id AND m.organization_id=p.organization_id
      WHERE p.organization_id=$1 AND p.type='monthly' AND p.status IN ('pending','late')
      AND m.status='active' AND COALESCE(m.payment_status,'')<>'cancelled_month'
      AND COALESCE(m.partnership_approval_status,'')<>'approved' AND p.expected_amount>0
      AND NOT EXISTS (
        SELECT 1 FROM payments pc
        WHERE pc.member_id=m.id AND pc.type='monthly' AND pc.status='cancelled' AND pc.due_date>=p.due_date
      )
      AND (p.due_date AT TIME ZONE 'UTC')::date <= $2::date
      ORDER BY p.member_id, p.due_date DESC`,
    [channel.organization_id,day]);
    return rows.map(row => ({...row,phone:fitflowPhone(row.whatsapp || row.phone),whatsapp:null}));
  },
  async validBilling(channel, message, jid, day) {
    const { rows } = await fitflowPool.query(`SELECT p.*,m.whatsapp,m.phone, (p.due_date AT TIME ZONE 'UTC')::date - $3::date AS days_until FROM payments p
      JOIN members m ON m.id=p.member_id AND m.organization_id=p.organization_id
      WHERE p.id=$1 AND p.organization_id=$2 AND p.type='monthly' AND p.status IN ('pending','late')
      AND m.status='active' AND COALESCE(m.payment_status,'')<>'cancelled_month'
      AND COALESCE(m.partnership_approval_status,'')<>'approved' AND p.expected_amount>0
      AND NOT EXISTS (
        SELECT 1 FROM payments pc
        WHERE pc.member_id=m.id AND pc.type='monthly' AND pc.status='cancelled' AND pc.due_date>=p.due_date
      )
      AND (p.due_date AT TIME ZONE 'UTC')::date <= $3::date
      `,
    [message.payment_id,channel.organization_id,day]);
    const payment = rows[0];
    if (!payment || Number(payment.days_until)>0 || Number(payment.days_until)!==Number(message.stage)) return null;
    if (!sameWhatsappAddress(`${fitflowPhone(payment.whatsapp || payment.phone)}@s.whatsapp.net`,jid)) return null;
    const members = await fitflowPool.query(`SELECT id,whatsapp,phone FROM members WHERE organization_id=$1 AND status='active' AND COALESCE(payment_status,'')<>'cancelled_month'`,[channel.organization_id]);
    const matches = members.rows.filter(member => sameWhatsappAddress(`${fitflowPhone(member.whatsapp || member.phone)}@s.whatsapp.net`,jid));
    return matches.length === 1 && matches[0].id === payment.member_id ? payment : null;
  },
  async verifyMember(channel, memberId, phone) {
    const { rows } = await fitflowPool.query('SELECT id,whatsapp,phone FROM members WHERE organization_id=$1 AND status=\'active\'',[channel.organization_id]);
    const matches = rows.filter(member => sameWhatsappAddress(`${fitflowPhone(member.whatsapp || member.phone)}@s.whatsapp.net`,`${phone}@s.whatsapp.net`));
    if (matches.length !== 1 || matches[0].id !== memberId) throw new Error('Telefone ausente ou compartilhado por mais de um aluno.');
  },
  async paidToday(channel, day) {
    const { rows } = await fitflowPool.query(`SELECT count(*)::int AS count FROM payments WHERE organization_id=$1
      AND status='paid' AND (paid_at AT TIME ZONE $3)::date=$2::date`,[channel.organization_id,day,channel.timezone]);
    return rows[0].count;
  },
  dailyReport,
  notify:notifyDailyReport,
};
