import 'dotenv/config';
import jwt from 'jsonwebtoken';
import {randomUUID} from 'node:crypto';
import {alinhamentoPool} from '../../src/db_alinhamento.js';
const infrastructureId=process.argv[2];
const title='Teste de pesquisa pública — Mentor';
try{
 if(!/^[a-f0-9-]{36}$/i.test(infrastructureId||''))throw new Error('Informe a infraestrutura da conta autorizada.');
 const owner=(await alinhamentoPool.query('SELECT owner_email FROM aln_business_infrastructures WHERE id=$1',[infrastructureId])).rows[0]?.owner_email;
 if(!owner)throw new Error('Infraestrutura indisponível.');
 const request=async(type,path,args={})=>{
  const token=jwt.sign({email:owner,app:'alinhamento'},process.env.JWT_SECRET,{expiresIn:'2m'});
  const response=await fetch(`http://127.0.0.1:${process.env.HTTP_PORT||4000}/api/${type}`,{method:'POST',headers:{'content-type':'application/json',authorization:`Bearer ${token}`},body:JSON.stringify({path,args}),signal:AbortSignal.timeout(70000)});
  const body=await response.json();if(!response.ok||body.status!=='success')throw new Error(`Falha na verificação: HTTP ${response.status}.`);return body.value;
 };
 const status=await request('query','ai:triforceMentorStatus');
 if(!status.enabled||!status.researchEnabled)throw new Error('Pesquisa não habilitada para a conta.');
 let session=(await alinhamentoPool.query('SELECT id FROM tri_mentor_sessions WHERE owner_email=$1 AND title=$2 ORDER BY created_at DESC LIMIT 1',[owner,title])).rows[0];
 if(!session)session=await request('mutation','ai:triforceMentorCreate',{title,focus:'business'});
 const previous=(await alinhamentoPool.query('SELECT id,status FROM tri_mentor_requests WHERE session_id=$1 AND owner_email=$2 LIMIT 1',[session.id,owner])).rows[0];
 if(previous&&previous.status!=='success')throw new Error('Já há uma tentativa registrada. Confira o histórico antes de repetir; não será reenviada automaticamente.');
 if(!previous)await request('action','ai:triforceMentorAsk',{sessionId:session.id,requestId:randomUUID(),question:'Pesquise o tema público informado e explique brevemente como avaliar a confiabilidade de fontes para analisar um mercado. Cite as fontes da pesquisa; não utilize dados pessoais.',researchTopic:'Como o IBGE define e divulga estatísticas de atividades econômicas no Brasil? Fontes oficiais do IBGE.'});
 const history=await request('query','ai:triforceMentorMessages',{sessionId:session.id});
 const answer=history.messages.findLast(row=>row.role==='assistant');
 console.log(JSON.stringify({sessionId:session.id,reused:Boolean(previous),researchStatus:answer?.research?.status,webSources:answer?.research?.sources?.length||0,searchQueries:answer?.research?.queryCount||0,suggestionsPresent:Boolean(answer?.research?.suggestions),answerPresent:Boolean(answer?.body),providerCalled:!previous}));
 if(answer?.research?.status!=='searched')process.exitCode=1;
}finally{await alinhamentoPool.end();}
