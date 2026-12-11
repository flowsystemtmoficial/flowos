import {communicationsPool as db} from '../database.js';
import {ensureChannel} from '../repository.js';
export const purgeInstagramData=async(scope,confirmed)=>{
  if(confirmed!==true)throw new Error('Confirme a exclusão do histórico Instagram deste CT.');
  const channel=await ensureChannel({...scope,provider:'instagram'}),client=await db.connect();
  try{
    await client.query('BEGIN');
    await client.query('SELECT id FROM comm_channels WHERE id=$1 FOR UPDATE',[channel.id]);
    if((await client.query("SELECT 1 FROM comm_messages WHERE channel_id=$1 AND status='sending' LIMIT 1",[channel.id])).rowCount)throw new Error('Aguarde o envio atual terminar antes de excluir os dados.');
    await client.query("UPDATE comm_channels SET enabled=false,state='disconnected',billing_enabled=false,ai_enabled=false WHERE id=$1",[channel.id]);
    const tables=['comm_instagram_events','comm_instagram_oauth','comm_payment_receipts','comm_payment_reviews','comm_messages','comm_payment_promises','comm_admin_member_operations','comm_admin_whatsapp_numbers','comm_admin_access','comm_media','comm_label_jobs','comm_contacts','comm_conversations','comm_digests','comm_scheduler_runs','ai_usage','comm_audit','comm_instagram_accounts'];
    for(const table of tables)await client.query(`DELETE FROM ${table} WHERE channel_id=$1`,[channel.id]);
    await client.query('COMMIT');return {success:true};
  }catch(error){await client.query('ROLLBACK');throw error;}finally{client.release();}
};
