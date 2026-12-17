import {mentorId} from './storage.js';
import {researchSettings} from './research.js';
import {estimateCostBrl} from './cost.js';
export const mentorSettings=(env=process.env,owner='')=>({
 // Limite mensal em R$ (custo estimado, soma de todas as contas). 0 = desligado.
 monthlyBudgetBrl:Math.max(0,Number(env.TRIFORCE_MENTOR_MONTHLY_BUDGET_BRL)||0),
 enabled:env.TRIFORCE_MENTOR_ENABLED==='true'&&env.TRIFORCE_MENTOR_DATA_APPROVED==='true'&&Boolean(env.GEMINI_API_KEY)&&String(env.TRIFORCE_MENTOR_ALLOWED_OWNERS||'').split(',').map(value=>value.trim().toLowerCase()).includes(owner.toLowerCase()),
 model:env.TRIFORCE_MENTOR_MODEL||env.GEMINI_MODEL||'gemini-2.5-flash',
 dailyLimit:Math.min(500,Math.max(1,Number(env.TRIFORCE_MENTOR_DAILY_LIMIT)||200)),
 monthlyLimit:Math.min(5000,Math.max(1,Number(env.TRIFORCE_MENTOR_MONTHLY_LIMIT)||3000)),
 ...researchSettings(env),
});
const usageSql=`SELECT count(*) FILTER(WHERE (created_at AT TIME ZONE 'America/Sao_Paulo')::date=(now() AT TIME ZONE 'America/Sao_Paulo')::date)::int AS daily,
 count(*)::int AS monthly,coalesce(sum(input_tokens),0)::int AS input_tokens,coalesce(sum(output_tokens),0)::int AS output_tokens,
 count(*) FILTER(WHERE research_requested AND (created_at AT TIME ZONE 'America/Sao_Paulo')::date=(now() AT TIME ZONE 'America/Sao_Paulo')::date)::int AS research_daily,
 count(*) FILTER(WHERE research_requested)::int AS research_monthly,coalesce(sum(search_queries),0)::int AS search_queries
 FROM tri_mentor_requests WHERE owner_email=$1 AND date_trunc('month',created_at AT TIME ZONE 'America/Sao_Paulo')=date_trunc('month',now() AT TIME ZONE 'America/Sao_Paulo')`;
const monthModelUsageSql=`SELECT model,coalesce(sum(input_tokens),0)::bigint AS input_tokens,coalesce(sum(output_tokens),0)::bigint AS output_tokens,coalesce(sum(search_queries),0)::int AS search_queries
 FROM tri_mentor_requests WHERE date_trunc('month',created_at AT TIME ZONE 'America/Sao_Paulo')=date_trunc('month',now() AT TIME ZONE 'America/Sao_Paulo') GROUP BY model`;
// Custo estimado do mês (todas as contas), somando por modelo. `queryable` é o pool ou um client em transação.
export const monthCostBrl=async(queryable,env=process.env)=>{
 const rows=(await queryable.query(monthModelUsageSql)).rows;
 const total=rows.reduce((sum,row)=>sum+estimateCostBrl({model:row.model,inputTokens:Number(row.input_tokens),outputTokens:Number(row.output_tokens),searchQueries:Number(row.search_queries)},env),0);
 return Math.round(total*100)/100;
};
export const createMentorBudget=(db,env=process.env)=>{
 const status=async owner=>({...mentorSettings(env,owner),...(await db.query(usageSql,[owner])).rows[0],costMonthBrl:await monthCostBrl(db,env)});
 const reserve=async(owner,sessionId,requestId,research=false)=>{
  const settings=mentorSettings(env,owner);if(!settings.enabled)throw Object.assign(new Error('O Mentor IA ainda não foi habilitado para esta conta.'),{statusCode:503});
  mentorId(requestId);
  const client=await db.connect();
  try{
   await client.query('BEGIN');await client.query("SELECT pg_advisory_xact_lock(hashtextextended('tri-mentor-project',0))");
   const previous=(await client.query('SELECT status,session_id FROM tri_mentor_requests WHERE id=$1 AND owner_email=$2',[requestId,owner])).rows[0];
   if(previous){if(previous.session_id!==sessionId)throw new Error('Pergunta vinculada a outra conversa.');await client.query('COMMIT');return {existing:previous.status};}
   await client.query("UPDATE tri_mentor_requests SET status='uncertain',completed_at=now() WHERE owner_email=$1 AND status='pending' AND created_at<now()-interval '2 minutes'",[owner]);
   if((await client.query("SELECT 1 FROM tri_mentor_requests WHERE session_id=$1 AND owner_email=$2 AND status='pending' LIMIT 1",[sessionId,owner])).rowCount)throw Object.assign(new Error('Já há uma resposta sendo preparada nesta conversa.'),{statusCode:409});
   const used=(await client.query(usageSql,[owner])).rows[0];
   if(research&&(!settings.researchEnabled||used.research_daily>=settings.researchDailyLimit||used.research_monthly>=settings.researchMonthlyLimit))throw Object.assign(new Error('Limite de pesquisas atingido ou pesquisa desativada. Desative a internet para continuar usando apenas seus dados.'),{statusCode:429});
   const global=(await client.query("SELECT count(*)::int AS n FROM tri_mentor_requests WHERE date_trunc('month',created_at AT TIME ZONE 'America/Sao_Paulo')=date_trunc('month',now() AT TIME ZONE 'America/Sao_Paulo')")).rows[0].n;
   if(used.daily>=settings.dailyLimit||used.monthly>=settings.monthlyLimit||global>=5000)throw Object.assign(new Error('Limite de perguntas atingido. Confira o consumo do Mentor antes de continuar.'),{statusCode:429});
   if(settings.monthlyBudgetBrl>0){
    const spent=await monthCostBrl(client,env);
    if(spent>=settings.monthlyBudgetBrl)throw Object.assign(new Error(`O orçamento mensal estimado do Mentor (R$ ${settings.monthlyBudgetBrl.toFixed(2)}) foi atingido. Gasto estimado: R$ ${spent.toFixed(2)}.`),{statusCode:429});
   }
   await client.query("INSERT INTO tri_mentor_requests(id,owner_email,session_id,status,model,research_requested) VALUES($1,$2,$3,'pending',$4,$5)",[requestId,owner,sessionId,settings.model,research]);
   await client.query('COMMIT');return {existing:null};
  }catch(error){await client.query('ROLLBACK');throw error;}finally{client.release();}
 };
 const analytics=async(owner,rawDays=30)=>{
  const days=Math.min(90,Math.max(1,Number(rawDays)||30));
  const [summary,allTimeRes,byDayRes,byModelRes,recentRes]=await Promise.all([
   status(owner),
   db.query(`SELECT count(*)::int AS total_requests,
     count(*) FILTER(WHERE status='success')::int AS success_count,
     count(*) FILTER(WHERE status IN ('failed','uncertain'))::int AS error_count,
     coalesce(sum(input_tokens),0)::bigint AS input_tokens,
     coalesce(sum(output_tokens),0)::bigint AS output_tokens,
     coalesce(sum(search_queries),0)::int AS search_queries
     FROM tri_mentor_requests WHERE owner_email=$1`,[owner]),
   db.query(`SELECT to_char((created_at AT TIME ZONE 'America/Sao_Paulo')::date,'YYYY-MM-DD') AS day,
     count(*)::int AS requests,
     count(*) FILTER(WHERE status='success')::int AS success_count,
     coalesce(sum(input_tokens),0)::bigint AS input_tokens,
     coalesce(sum(output_tokens),0)::bigint AS output_tokens,
     coalesce(sum(search_queries),0)::int AS search_queries
     FROM tri_mentor_requests
     WHERE owner_email=$1 AND created_at >= now() - ($2::int * interval '1 day')
     GROUP BY 1 ORDER BY 1 DESC`,[owner,days]),
   db.query(`SELECT model,
     count(*)::int AS requests,
     coalesce(sum(input_tokens),0)::bigint AS input_tokens,
     coalesce(sum(output_tokens),0)::bigint AS output_tokens,
     coalesce(sum(search_queries),0)::int AS search_queries
     FROM tri_mentor_requests
     WHERE owner_email=$1 AND created_at >= now() - ($2::int * interval '1 day')
     GROUP BY model ORDER BY requests DESC`,[owner,days]),
   db.query(`SELECT id,status,model,input_tokens,output_tokens,research_requested,search_queries,
     created_at,completed_at,
     CASE WHEN completed_at IS NOT NULL THEN GREATEST(0,EXTRACT(EPOCH FROM (completed_at - created_at))*1000)::int ELSE NULL END AS latency_ms
     FROM tri_mentor_requests WHERE owner_email=$1 ORDER BY created_at DESC LIMIT 25`,[owner]),
  ]);
  const normalizeRow=r=>({...r,input_tokens:Number(r.input_tokens||0),output_tokens:Number(r.output_tokens||0)});
  const withCost=r=>({...normalizeRow(r),cost_brl:estimateCostBrl({model:r.model,inputTokens:r.input_tokens,outputTokens:r.output_tokens,searchQueries:r.search_queries},env)});
  return {
   days,
   summary,
   allTime:normalizeRow(allTimeRes.rows[0]||{}),
   byDay:byDayRes.rows.map(normalizeRow),
   byModel:byModelRes.rows.map(withCost),
   periodCostBrl:Math.round(byModelRes.rows.reduce((sum,r)=>sum+withCost(r).cost_brl,0)*100)/100,
   recentRequests:recentRes.rows,
  };
 };
 return {status,reserve,analytics};
};
