import { randomUUID } from 'node:crypto';
import { communicationsPool as db } from '../communications/database.js';
import { withConversationLock } from '../communications/repository.js';
import { gemini } from './gemini.js';

export const liveAiAvailable = channel => channel.ai_enabled === true && process.env.AI_REAL_DATA_APPROVED === 'true';
export const interpretOpenQuestion = async (channel, message, provider=gemini) => {
  if (!liveAiAvailable(channel)) return null;
  const id=message.id || randomUUID(),model=process.env.GEMINI_MODEL || 'gemini-3.5-flash-lite';
  const reserved=await withConversationLock('ai:gemini-project',async () => {
    const counts=await db.query(`SELECT count(*)::int AS total,count(*) FILTER(WHERE channel_id=$1)::int AS tenant
      FROM ai_usage WHERE (created_at AT TIME ZONE 'America/Los_Angeles')::date=(now() AT TIME ZONE 'America/Los_Angeles')::date`,[channel.id]);
    const limit=Math.min(300,Math.max(1,Number(process.env.AI_LIVE_DAILY_LIMIT)||100));
    if(counts.rows[0].tenant>=limit || counts.rows[0].total>=300) return false;
    return (await db.query("INSERT INTO ai_usage(id,channel_id,model,mode) VALUES($1,$2,$3,'live') ON CONFLICT DO NOTHING RETURNING id",[id,channel.id,model])).rowCount>0;
  });
  if(!reserved) return null;
  try {
    const result=await provider.interpret(String(message.body).slice(0,2000));
    const allowed=['public','billing','app','lead','human'];
    if(!allowed.includes(result.intent)) throw new Error('Intenção inválida.');
    await db.query("UPDATE ai_usage SET status='success',input_tokens=$2,output_tokens=$3 WHERE id=$1",[id,result.inputTokens || 0,result.outputTokens || 0]);
    return result.intent;
  } catch {
    await db.query("UPDATE ai_usage SET status='failed' WHERE id=$1",[id]);
    return null;
  }
};

// Resposta livre só pode usar o contexto público já preparado pelo adaptador.
// Dados individuais, pagamentos e ações seguem nos fluxos determinísticos.
export const answerPublicQuestion = async (channel, message, context, provider=gemini) => {
  if (!liveAiAvailable(channel) || !context) return null;
  const id=`reply:${message.id || randomUUID()}`,model=process.env.GEMINI_MODEL || 'gemini-3.5-flash-lite';
  const reserved=await withConversationLock('ai:gemini-project',async () => {
    const counts=await db.query(`SELECT count(*)::int AS total,count(*) FILTER(WHERE channel_id=$1)::int AS tenant
      FROM ai_usage WHERE (created_at AT TIME ZONE 'America/Los_Angeles')::date=(now() AT TIME ZONE 'America/Los_Angeles')::date`,[channel.id]);
    const limit=Math.min(300,Math.max(1,Number(process.env.AI_LIVE_DAILY_LIMIT)||100));
    if(counts.rows[0].tenant>=limit || counts.rows[0].total>=300)return false;
    return (await db.query("INSERT INTO ai_usage(id,channel_id,model,mode) VALUES($1,$2,$3,'live_reply') ON CONFLICT DO NOTHING RETURNING id",[id,channel.id,model])).rowCount>0;
  });
  if(!reserved)return null;
  try {
    const result=await provider.replyPublic(String(message.body).slice(0,2000),String(context).slice(0,12000));
    const text=String(result.text||'').trim();
    if(!text || text.length>1600)throw new Error('Resposta inválida.');
    await db.query("UPDATE ai_usage SET status='success',input_tokens=$2,output_tokens=$3 WHERE id=$1",[id,result.inputTokens||0,result.outputTokens||0]);
    return text;
  } catch {
    await db.query("UPDATE ai_usage SET status='failed' WHERE id=$1",[id]);
    return null;
  }
};

export const analyzeIndicators = async (channel, context, provider=gemini) => {
  if (!liveAiAvailable(channel) || !context) return null;
  const id=randomUUID(),model=process.env.GEMINI_MODEL || 'gemini-3.5-flash-lite';
  const reserved=await withConversationLock('ai:gemini-project',async () => {
    const counts=await db.query(`SELECT count(*)::int AS total,count(*) FILTER(WHERE channel_id=$1)::int AS tenant
      FROM ai_usage WHERE (created_at AT TIME ZONE 'America/Los_Angeles')::date=(now() AT TIME ZONE 'America/Los_Angeles')::date`,[channel.id]);
    const limit=Math.min(300,Math.max(1,Number(process.env.AI_LIVE_DAILY_LIMIT)||100));
    if(counts.rows[0].tenant>=limit || counts.rows[0].total>=300)return false;
    return (await db.query("INSERT INTO ai_usage(id,channel_id,model,mode) VALUES($1,$2,$3,'indicator_analysis') ON CONFLICT DO NOTHING RETURNING id",[id,channel.id,model])).rowCount>0;
  });
  if(!reserved)return null;
  try {
    const result=await provider.analyzeIndicators(String(context).slice(0,6000));
    const text=String(result.text||'').trim();
    if(!text || text.length>1800)throw new Error('Análise inválida.');
    await db.query("UPDATE ai_usage SET status='success',input_tokens=$2,output_tokens=$3 WHERE id=$1",[id,result.inputTokens||0,result.outputTokens||0]);
    return text;
  } catch {
    await db.query("UPDATE ai_usage SET status='failed' WHERE id=$1",[id]);
    return null;
  }
};
