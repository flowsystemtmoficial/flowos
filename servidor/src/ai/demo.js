import { randomUUID, createHash } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { communicationsPool as db } from '../communications/database.js';
import { withConversationLock } from '../communications/repository.js';
import { demoScenarios, gemini } from './gemini.js';
const defaultAudio = new URL('../../fixtures/ai-demo.wav',import.meta.url);
const defaultAudioHash = '9769fa757a1e4945c5f724d414c1032f64149f2f64db503091525cabb0c8aefa';

export const validateSyntheticWav = bytes => {
  if (bytes.length > 4_000_000 || bytes.toString('ascii',0,4) !== 'RIFF' || bytes.toString('ascii',8,12) !== 'WAVE') throw new Error('Áudio de demonstração inválido.');
  let rate = 0, size = 0;
  for (let offset = 12; offset + 8 <= bytes.length;) {
    const kind = bytes.toString('ascii',offset,offset+4), length = bytes.readUInt32LE(offset+4);
    if (offset+8+length>bytes.length) throw new Error('Áudio truncado.');
    if (kind === 'fmt ' && length >= 16) rate = bytes.readUInt32LE(offset+16);
    if (kind === 'data') size = length;
    offset += 8+length+(length%2);
  }
  if (!rate || !size || size/rate>120) throw new Error('Áudio deve ter até dois minutos.');
};
export const syntheticAudio = async () => {
  const path = process.env.AI_DEMO_AUDIO_PATH || defaultAudio;
  const approvedHash = process.env.AI_DEMO_AUDIO_PATH ? process.env.AI_DEMO_AUDIO_SHA256 : defaultAudioHash;
  if (!approvedHash) throw new Error('Configure o hash do áudio fictício aprovado.');
  const bytes = await readFile(path);
  if (createHash('sha256').update(bytes).digest('hex') !== approvedHash.toLowerCase()) throw new Error('Áudio não corresponde ao fixture aprovado.');
  validateSyntheticWav(bytes);
  return bytes;
};
export const runDemo = async (channel, scenario, provider = gemini) => {
  if (!Object.hasOwn(demoScenarios,scenario) && scenario !== 'audio') throw new Error('Selecione um cenário fictício existente.');
  const audio = scenario === 'audio' ? await syntheticAudio() : null;
  const model = process.env.GEMINI_MODEL || 'gemini-2.5-flash';
  const id = randomUUID();
  await withConversationLock(`ai:${channel.id}`,async () => {
    const used = await db.query("SELECT count(*)::int AS count FROM ai_usage WHERE channel_id=$1 AND mode='demo' AND (created_at AT TIME ZONE $2)::date=(now() AT TIME ZONE $2)::date",[channel.id,channel.timezone]);
    const limit = Math.min(100,Math.max(1,Number(process.env.AI_DEMO_DAILY_LIMIT)||20));
    if (used.rows[0].count >= limit) throw Object.assign(new Error('Limite diário de demonstração atingido.'),{ statusCode:429 });
    await db.query('INSERT INTO ai_usage(id,channel_id,model) VALUES($1,$2,$3)',[id,channel.id,model]);
  });
  try {
    const result = await provider.demonstrate(scenario,audio);
    await db.query("UPDATE ai_usage SET status='success',input_tokens=$2,output_tokens=$3 WHERE id=$1",[id,result.inputTokens,result.outputTokens]);
    return { ...result,mode:'demo',synthetic:true };
  } catch {
    await db.query("UPDATE ai_usage SET status='failed' WHERE id=$1",[id]);
    throw Object.assign(new Error('IA indisponível ou cota esgotada. Nenhuma ação foi executada.'),{ statusCode:503 });
  }
};
