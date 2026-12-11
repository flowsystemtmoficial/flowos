import 'dotenv/config';
import jwt from 'jsonwebtoken';
import {alinhamentoPool} from '../../src/db_alinhamento.js';
import {financeiroPool} from '../../src/db_financeiro.js';
import {cerebroPool} from '../../src/db_cerebro.js';
import {buildMentorContext} from '../../src/mentor/context.js';
const id=process.argv[2];
try{
 if(!/^[a-f0-9-]{36}$/i.test(id||''))throw new Error('Informe o ID da infraestrutura para verificar a conta conectada.');
 const owner=(await alinhamentoPool.query('SELECT owner_email FROM aln_business_infrastructures WHERE id=$1',[id])).rows[0]?.owner_email;
 if(!owner)throw new Error('Infraestrutura não encontrada.');
 const token=jwt.sign({email:owner,app:'alinhamento'},process.env.JWT_SECRET,{expiresIn:'1m'});
 const endpoint=`http://127.0.0.1:${process.env.HTTP_PORT||4000}/api/query`;
 const check=async authenticated=>{
  const response=await fetch(endpoint,{method:'POST',headers:{'content-type':'application/json',...(authenticated?{authorization:`Bearer ${token}`}:{})},body:JSON.stringify({path:'ai:triforceMentorStatus',args:{}}),signal:AbortSignal.timeout(15000)});
  const body=await response.json();return {http:response.status,status:body.status,...(authenticated?{config:body.value}: {})};
 };
 const started=Date.now();
 const context=await buildMentorContext({alinhamento:alinhamentoPool,financeiro:financeiroPool,cerebro:cerebroPool},owner,'Quais são minhas prioridades hoje?');
 const result={anonymous:await check(false),authenticated:await check(true),context:{records:context.records.length,availableSources:context.coverage.filter(r=>r.available).length,unavailableSources:context.coverage.filter(r=>!r.available).length,selectedCharacters:JSON.stringify(context.records).length,elapsedMs:Date.now()-started},providerCalled:false};
 console.log(JSON.stringify(result));
 if(result.anonymous.http!==401||result.authenticated.http!==200||!result.authenticated.config?.enabled)process.exitCode=1;
}finally{await Promise.all([alinhamentoPool.end(),financeiroPool.end(),cerebroPool.end()]);}
