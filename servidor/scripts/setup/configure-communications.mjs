import { readFileSync, writeFileSync, chmodSync, copyFileSync } from 'node:fs';
import { randomBytes } from 'node:crypto';
import dotenv from 'dotenv';
const file = new URL('../../.env', import.meta.url);
const original = readFileSync(file,'utf8');
const env = dotenv.parse(original);
const additions = {};
const secret = () => randomBytes(32).toString('hex');
const set = (key,value) => { if (!env[key]) additions[key]=value; };
set('JWT_SECRET',secret());
set('COMMUNICATIONS_DB_PASSWORD',secret());
const password=env.COMMUNICATIONS_DB_PASSWORD || additions.COMMUNICATIONS_DB_PASSWORD;
set('COMMUNICATIONS_DATABASE_URL',`postgresql://fga_communications:${encodeURIComponent(password)}@127.0.0.1:5434/db_communications`);
set('EVOLUTION_DATABASE_URL',`postgresql://fga_communications:${encodeURIComponent(password)}@communications-postgres:5432/evolution?schema=public&connection_limit=5`);
set('EVOLUTION_API_URL','http://127.0.0.1:8085');
set('EVOLUTION_API_KEY',secret());
set('EVOLUTION_WEBHOOK_SECRET',secret());
set('EVOLUTION_WEBHOOK_URL','https://api.fgaos.com.br/webhook/evolution');
if (Object.keys(additions).length) {
  const backup=new URL('../../logs/mcp-backups/communications-env-'+Date.now(),import.meta.url);
  copyFileSync(file,backup); chmodSync(backup,0o600);
  const retained=original.split(/\r?\n/).filter(line=>!Object.keys(additions).some(key=>new RegExp('^\\s*(?:export\\s+)?'+key+'\\s*=').test(line))).join('\n');
  writeFileSync(file,retained+'\n'+Object.entries(additions).map(([k,v])=>k+'='+v).join('\n')+'\n',{mode:0o600});
}
chmodSync(file,0o600);
console.log(JSON.stringify({configured:Object.keys(additions),secretsPrinted:false}));
