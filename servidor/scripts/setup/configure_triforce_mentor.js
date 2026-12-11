import 'dotenv/config';
import {readFile,writeFile,mkdir,copyFile} from 'node:fs/promises';
import {resolve} from 'node:path';
import {alinhamentoPool} from '../../src/db_alinhamento.js';
import {createMentorStorage} from '../../src/mentor/storage.js';
const enable=process.argv.includes('--enable-for-infrastructure'),disable=process.argv.includes('--disable');
try{
 if(enable===disable)throw new Error('Informe --enable-for-infrastructure <id> ou --disable.');
 if(enable&&!process.env.GEMINI_API_KEY)throw new Error('Configure GEMINI_API_KEY no servidor primeiro.');
 let allowedOwner;
 if(enable){
  const id=process.argv[process.argv.indexOf('--enable-for-infrastructure')+1];
  if(!/^[0-9a-f-]{36}$/i.test(id||''))throw new Error('Informe uma infraestrutura existente da conta autorizada.');
  allowedOwner=(await alinhamentoPool.query('SELECT owner_email FROM aln_business_infrastructures WHERE id=$1',[id])).rows[0]?.owner_email;
  if(!allowedOwner)throw new Error('Infraestrutura não encontrada.');
  await createMentorStorage(alinhamentoPool).ready();
 }
 const path=resolve('.env');let content=await readFile(path,'utf8');
 const values=enable?{TRIFORCE_MENTOR_ENABLED:'true',TRIFORCE_MENTOR_DATA_APPROVED:'true',TRIFORCE_MENTOR_ALLOWED_OWNERS:allowedOwner.toLowerCase(),TRIFORCE_MENTOR_MODEL:process.env.TRIFORCE_MENTOR_MODEL||process.env.GEMINI_MODEL||'gemini-3.5-flash-lite',TRIFORCE_MENTOR_DAILY_LIMIT:process.env.TRIFORCE_MENTOR_DAILY_LIMIT||'20',TRIFORCE_MENTOR_MONTHLY_LIMIT:process.env.TRIFORCE_MENTOR_MONTHLY_LIMIT||'150'}:{TRIFORCE_MENTOR_ENABLED:'false'};
 await mkdir('logs/mcp-backups',{recursive:true});
 await copyFile(path,resolve('logs/mcp-backups',`mentor-env-${Date.now()}.bak`));
 for(const [key,value] of Object.entries(values)){
  if(!/^[\w.@+\-/]+$/.test(value))throw new Error('Valor de configuração inválido.');
  const pattern=new RegExp(`^${key}=.*$`,'gm');
  content=pattern.test(content)?content.replace(pattern,`${key}=${value}`):`${content.trimEnd()}\n${key}=${value}\n`;
 }
 await writeFile(path,content,{mode:0o600});
 console.log(JSON.stringify({mentorEnabled:enable,allowedAccounts:enable?1:0,model:values.TRIFORCE_MENTOR_MODEL||null,whatsappSettingsUnchanged:true,restartApiRequired:true}));
}finally{await alinhamentoPool.end();}
