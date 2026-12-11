import {fitflowPool as fit} from '../db_fitflow.js';
import {audit} from './repository.js';

export async function cancelTrainingMembership(channel,member,actor='contact',reason='Não vai treinar mais') {
  const note=`Encerramento dos treinos registrado pelo WhatsApp: ${String(reason).trim().slice(0,500)}. Faturas e histórico financeiro preservados.`;
  const result=await fit.query(`UPDATE members SET status='inactive',payment_status='cancelled_month',final_amount=0,
    notes=concat_ws(E'\n',nullif(notes,''),$3::text),updated_at=now()
    WHERE id=$1 AND organization_id=$2 AND (status<>'inactive' OR payment_status IS DISTINCT FROM 'cancelled_month') RETURNING id,name`,[member.id,channel.organization_id,note]);
  if(result.rowCount)await audit(channel,actor,'membership_cancelled_whatsapp',{memberId:member.id,name:result.rows[0].name,reason:String(reason).slice(0,500),invoicesPreserved:true});
  return result.rows[0]||null;
}
