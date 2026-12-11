import {communicationsPool as db} from './database.js';
import {evolution} from './evolution.js';
import {audit,withConversationLock} from './repository.js';

export const enqueueDepartureLabel=(channel,conversationId)=>db.query(`INSERT INTO comm_label_jobs(channel_id,conversation_id,desired)
  SELECT channel_id,id,departed FROM comm_conversations WHERE channel_id=$1 AND id=$2
  ON CONFLICT(conversation_id) DO UPDATE SET desired=EXCLUDED.desired,status='pending',attempts=0,next_attempt_at=now(),last_error=NULL`,[channel.id,conversationId]);

export async function syncDepartureLabels(channel,provider=evolution) {
  if (!channel.enabled || channel.state!=='open') return;
  const jobs=(await db.query(`SELECT j.*,c.remote_jid,c.departed FROM comm_label_jobs j
    JOIN comm_conversations c ON c.id=j.conversation_id AND c.channel_id=j.channel_id
    WHERE j.channel_id=$1 AND j.status='pending' AND j.next_attempt_at<=now() ORDER BY j.next_attempt_at,j.conversation_id LIMIT 1`,[channel.id])).rows;
  if (!jobs.length) return;
  const job=jobs[0];
  await withConversationLock(job.conversation_id,async()=>{
    const current=(await db.query(`SELECT j.*,c.remote_jid,c.departed FROM comm_label_jobs j JOIN comm_conversations c ON c.id=j.conversation_id AND c.channel_id=j.channel_id WHERE j.channel_id=$1 AND j.conversation_id=$2 AND j.status='pending'`,[channel.id,job.conversation_id])).rows[0];
    if (!current) return;
    try {
      const labels=await provider.labels(channel.instance);
      if (!Array.isArray(labels)) throw new Error('Resposta inválida ao consultar etiquetas.');
      const matches=labels.filter(label=>String(label.name).trim().toLocaleLowerCase('pt-BR')==='saiu');
      if (matches.length!==1) {
        await db.query("UPDATE comm_label_jobs SET next_attempt_at=now()+interval '5 minutes',last_error=$2 WHERE channel_id=$1 AND status='pending'",[channel.id,matches.length?'Existe mais de uma etiqueta Saiu.':'Crie a etiqueta Saiu no WhatsApp Business.']);
        return;
      }
      const labelId=String(matches[0].id);
      if (!labelId || labelId==='undefined') throw new Error('Etiqueta sem identificador.');
      const result=await provider.setChatLabel(channel.instance,current.remote_jid,labelId,current.departed);
      if (String(result.labelId)!==labelId || result[current.departed?'add':'remove']!==true) throw new Error('Associação não confirmada pela Evolution.');
      await db.query("UPDATE comm_label_jobs SET status='submitted',desired=$3,provider_label_id=$4,submitted_at=now(),last_error=NULL WHERE channel_id=$1 AND conversation_id=$2",[channel.id,current.conversation_id,current.departed,labelId]);
      await audit(channel,'worker','whatsapp_label_submitted',{conversationId:current.conversation_id,labelId,add:current.departed});
    } catch(error) {
      const attempts=current.attempts+1;
      await db.query("UPDATE comm_label_jobs SET attempts=$3,status=$4,next_attempt_at=now()+make_interval(secs=>$5),last_error=$6 WHERE channel_id=$1 AND conversation_id=$2",[channel.id,current.conversation_id,attempts,attempts>=5?'failed':'pending',Math.min(1800,30*2**(attempts-1)),error.httpStatus?`Evolution HTTP ${error.httpStatus}`:'Falha na sincronização da etiqueta.']);
      await audit(channel,'worker','whatsapp_label_failed',{conversationId:current.conversation_id,attempts,httpStatus:error.httpStatus||null});
    }
  });
}
